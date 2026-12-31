#!/usr/bin/env python3
"""The host image's smoke check. Starts the image with an empty configuration store, asks it over MSP
on UART1 (TCP port 5761) for its API version, firmware variant and status, enters the command line and
reads the status and the task list, sets a setting, turns the OSD on with the MAX7456 as its display and
saves, which restarts the image, then feeds CRSF frames on UART3's port and NMEA sentences on UART4's,
reads the OSD flags, writes a font character, reads the setting back from the stored configuration,
finds the channels in the RC reply, the fix in the raw GPS reply, the link and the GPS in the status,
finds the craft name on the OSD's screen, then opens the menu with the stick gesture and finds it on
the screen with its arming hold.

The checks run in five parts, each on stores of its own, so five hosts can run a part each.

Usage: host-smoke.py <host image> [part]
       part  1 to 5, every part in turn when left out
"""
import binascii
import calendar
import concurrent.futures
import math
import os
import pty
import re
import select
import signal
import socket
import struct
import subprocess
import sys
import tempfile
import threading
import time
import tty

PORT = 5761
VCP_PORT = 5780
DISK_PORT = 5781
RX_PORT = 5763
GPS_PORT = 5764
LOG_PORT = 5766


def crc8(data):
    crc = 0
    for byte in data:
        crc ^= byte
        for _ in range(8):
            crc = ((crc << 1) ^ 0xD5) & 0xFF if crc & 0x80 else (crc << 1) & 0xFF
    return crc


def crsf_frame(channels):
    """An RC channels frame: sixteen 11-bit values, 172 to 1811, low bits first."""
    bits = 0
    for n, value in enumerate(channels):
        bits |= (value & 0x7FF) << (11 * n)
    payload = bits.to_bytes(22, "little")
    return bytes([0xC8, 24, 0x16]) + payload + bytes([crc8(bytes([0x16]) + payload)])


def msp_pushes(data, command):
    """The payloads of the MSP version 1 replies with the command in a byte stream, each frame's checksum
    checked."""
    found = []
    i = data.find(b"$M>")
    while i != -1 and i + 6 <= len(data):
        size, cmd = data[i + 3], data[i + 4]
        end = i + 5 + size
        if end < len(data):
            check = size ^ cmd
            for b in data[i + 5:end]:
                check ^= b
            if cmd == command and check == data[end]:
                found.append(data[i + 5:end])
        i = data.find(b"$M>", i + 1)
    return found


def crsf_msp_request(payload):
    """An MSP request frame from the radio: the address, the length, the type, the flight controller as the
    destination and the radio as the origin, the MSP tunnel's payload and the CRC8."""
    body = bytes([0x7A, 0xC8, 0xEA]) + payload
    return bytes([0xC8, len(body) + 1]) + body + bytes([crc8(body)])


def crsf_speed_proposal(port, baud):
    """A speed proposal command frame from the receiver, with a port number and a baud rate. Its command has a CRC8
    of polynomial 0xBA, and its frame ends in the frame CRC8."""
    body = bytes([0x32, 0xC8, 0xEC, 0x0A, 0x70, port]) + baud.to_bytes(4, "big")
    crc = 0
    for byte in body:
        crc ^= byte
        for _ in range(8):
            crc = ((crc << 1) ^ 0xBA) & 0xFF if crc & 0x80 else (crc << 1) & 0xFF
    body += bytes([crc])
    return bytes([0xC8, len(body) + 1]) + body + bytes([crc8(body)])


def crsf_display_command(subcommand, rows=0, cols=0):
    """A display port command frame from the radio: the address, the length, the type, the flight controller as
    the destination and the radio as the origin, the subcommand with the screen's rows and columns for an open,
    and the CRC8."""
    body = bytes([0x7D, 0xC8, 0xEA, subcommand]) + (bytes([rows, cols]) if subcommand == 3 else b"")
    return bytes([0xC8, len(body) + 1]) + body + bytes([crc8(body)])


def crsf_display_screens(frames):
    """The screens that the display port update frames draw, in order: the chunks of one batch from the one with
    the first flag to the one with the last flag, run-length decoded with a count of zero standing for 256."""
    screens, chunks = [], []
    for frame in frames:
        body = frame[2:-1]
        if len(body) < 6 or body[3] != 0x01:
            continue
        if body[4] & 0x80:
            chunks = []
        chunks.append(body[6:])
        if body[4] & 0x40:
            stream, text, k = b"".join(chunks), b"", 0
            while k < len(stream):
                if stream[k] & 0x80 and k + 1 < len(stream):
                    text += bytes([stream[k] & 0x7F]) * (stream[k + 1] or 256)
                    k += 2
                else:
                    text += stream[k:k + 1]
                    k += 1
            screens.append(text.decode("ascii", "replace"))
    return screens


def msp_tunnel_reply(chunks):
    """The MSP reply in a run of MSP tunnel chunks: the command, the declared size, a jumbo size included, the
    data and whether the chunks' sequence numbers follow on from the first, which has the start flag."""
    if not chunks or not chunks[0] or not chunks[0][0] & 0x10:
        return None
    size, command, start = chunks[0][1], chunks[0][2], 3
    if size == 0xFF:
        size, start = chunks[0][3] | chunks[0][4] << 8, 5
    data = chunks[0][start:] + b"".join(c[1:] for c in chunks[1:])
    ordered = all((c[0] & 0x0F) == ((chunks[0][0] + n) & 0x0F) for n, c in enumerate(chunks))
    return command, size, data[:size], ordered


def nmea(body):
    check = 0
    for byte in body.encode():
        check ^= byte
    return f"${body}*{check:02X}\r\n".encode()


class GPS(threading.Thread):
    """Sends a fix on UART4's port, or the port it is given, at 5 Hz: ten satellites at 48.1173 north,
    11.5167 east, 545.4 m or the altitude the check sets."""

    def __init__(self, port=GPS_PORT):
        super().__init__(daemon=True)
        self.stop = threading.Event()
        self.altitude = 545.4
        self.port = port

    def frames(self, tick):
        """The fix at a time that advances a fifth of a second per frame, so each solution is new."""
        clock = f"{12 + tick // 18000:02d}{(tick // 300) % 60:02d}{(tick // 5) % 60:02d}.{(tick % 5) * 20:02d}"
        return nmea(f"GPGGA,{clock},4807.03800,N,01131.00000,E,1,10,0.9,{self.altitude:.1f},M,46.9,M,,") + nmea(
            f"GPRMC,{clock},A,4807.03800,N,01131.00000,E,022.4,084.4,230394,003.1,W")

    def run(self):
        sock = None
        deadline = time.time() + 10
        while sock is None and time.time() < deadline and not self.stop.is_set():
            try:
                sock = socket.create_connection(("127.0.0.1", self.port), timeout=1)
            except OSError:
                time.sleep(0.1)
        tick = 0
        while sock is not None and not self.stop.is_set():
            try:
                sock.sendall(self.frames(tick))
            except OSError:
                break
            tick += 1
            time.sleep(0.2)
        if sock is not None:
            sock.close()


class LapGPS(GPS):
    """The fix of GPS at the gate for three frames, then 185 m north of it for seven, in turn: a lap every two
    seconds."""

    def frames(self, tick):
        clock = f"{12 + tick // 18000:02d}{(tick // 300) % 60:02d}{(tick // 5) % 60:02d}.{(tick % 5) * 20:02d}"
        lat = "4807.03800" if tick % 10 < 3 else "4807.13800"
        return nmea(f"GPGGA,{clock},{lat},N,01131.00000,E,1,10,0.9,{self.altitude:.1f},M,46.9,M,,") + nmea(
            f"GPRMC,{clock},A,{lat},N,01131.00000,E,022.4,084.4,230394,003.1,W")


def ubx_frame(kind, payload):
    """A u-blox frame: the two sync bytes, the class and the id, the length, the payload and both checksums."""
    body = bytes(kind) + len(payload).to_bytes(2, "little") + payload
    first = second = 0
    for byte in body:
        first = (first + byte) & 0xFF
        second = (second + first) & 0xFF
    return b"\xb5\x62" + body + bytes([first, second])


class UbloxGPS(GPS):
    """A u-blox module that sends its version, a solution a second after the last one, a report of four
    satellites with signals of 10, 25, 40 and 54 dBHz and a frame whose second checksum is wrong, in turn. It
    falls silent from four seconds after its start for 3.6 seconds. Its speeds down and over ground are in mm/s."""
    speed_down = ground_speed = 0

    def frames(self, tick):
        if 20 <= tick < 38:
            return b""
        version = b"ROM CORE 3.01 (107888)".ljust(30, b"\0") + b"00080000".ljust(10, b"\0") \
            + b"PROTVER=18.00".ljust(30, b"\0")
        solution = bytearray(92)
        struct.pack_into("<I", solution, 0, 100000 + 1000 * tick)
        struct.pack_into("<HBBBBBB", solution, 4, 2026, 11, 12, 12, (tick // 60) % 60, tick % 60, 7)
        solution[20], solution[21], solution[23] = 3, 1, 10
        struct.pack_into("<iiii", solution, 24, 115166666, 481173000, 545400, 545400)
        struct.pack_into("<ii", solution, 56, self.speed_down, self.ground_speed)
        struct.pack_into("<H", solution, 76, 150)
        satellites = bytearray(8 + 12 * 4)
        satellites[4], satellites[5] = 1, 4
        for i, signal in enumerate((10, 25, 40, 54)):
            satellites[8 + 12 * i:11 + 12 * i] = bytes([0, i + 1, signal])
        bad = bytearray(ubx_frame((0x01, 0x04), bytes(18)))
        bad[-1] ^= 0x55
        return ubx_frame((0x0A, 0x04), version) + ubx_frame((0x01, 0x07), bytes(solution)) \
            + ubx_frame((0x01, 0x35), bytes(satellites)) + bytes(bad)


def ilap_toggles(code):
    """The toggles of an ILAP transmission as the host's transponder log writes them: for each of the code's six
    bytes a start bit of pulses, its eight bits low first and a silent stop bit, each bit eleven toggles and a
    gap."""
    text = ""
    for byte in code[:6]:
        for bit in range(10):
            pulsed = bit == 0 or (1 <= bit <= 8 and byte >> (bit - 1) & 1)
            text += ("1" if pulsed else "0") * 11 + "0"
    return text


def erlt_toggles(code):
    """The toggles of an ERLT transmission: a header of ten pulses and ten silent cycles, the inverted code's low
    six bits high first, a one as 25 cycles and a zero as 10, pulsed for the odd bit places, a pulsed parity
    bit and a silent end."""
    value = ~code & 0xFF
    text = "1" * 10 + "0" * 10
    ones = 0
    for place in range(5, -1, -1):
        bit = value >> place & 1
        ones += bit
        text += ("1" if place % 2 else "0") * (25 if bit else 10)
    return text + "1" * (25 if ones % 2 else 10) + "0"


def sbus_frame(channels):
    """An SBUS frame: the begin byte, sixteen eleven-bit channels packed from the low bit, no flags, the end
    byte."""
    bits = 0
    for i, value in enumerate(channels[:16]):
        bits |= (value & 0x7FF) << (11 * i)
    return bytes([0x0F]) + bits.to_bytes(22, "little") + bytes([0x00, 0x00])


def ibus_frame(channels_us):
    """An IBUS frame of the IA6B: length and command, fourteen channels in microseconds little-endian, and the
    checksum from 0xFFFF down."""
    body = bytes([0x20, 0x40]) + b"".join(v.to_bytes(2, "little") for v in channels_us[:14])
    return body + ((0xFFFF - sum(body)) & 0xFFFF).to_bytes(2, "little")


def fport_frame(sbus_channels, rssi=100):
    """An FPORT control frame: between the markers, the length, the control type, the SBUS channel block
    with its flags, the RSSI and the FrSky checksum, with the markers and the escape byte stuffed."""
    body = bytes([0x19, 0x00]) + sbus_frame(sbus_channels)[1:24] + bytes([rssi])
    total = sum(body)
    while total > 0xFF:
        total = (total & 0xFF) + (total >> 8)
    body += bytes([0xFF - total])
    stuffed = b"".join(bytes([0x7D, b ^ 0x20]) if b in (0x7D, 0x7E) else bytes([b]) for b in body)
    return bytes([0x7E]) + stuffed + bytes([0x7E])


def fport_telemetry_request(frame_id=0x10, payload=bytes(6)):
    """An FPORT telemetry request between the markers: the length, the request type, the frame id, the six
    payload bytes of its value id and data, zero unless given, and the FrSky checksum, stuffed like a control
    frame."""
    body = bytes([0x08, 0x01, frame_id]) + payload
    total = sum(body)
    while total > 0xFF:
        total = (total & 0xFF) + (total >> 8)
    body += bytes([0xFF - total])
    stuffed = b"".join(bytes([0x7D, b ^ 0x20]) if b in (0x7D, 0x7E) else bytes([b]) for b in body)
    return bytes([0x7E]) + stuffed + bytes([0x7E])


def fport_replies(data):
    """The FPORT telemetry replies in the bytes the board sent: the length eight and the reply type, then
    the frame id, the value id and the value unstuffed, with the FrSky checksum over all of it reading full."""
    raw = data.replace(bytes([0x7D, 0x5E]), bytes([0x7E])).replace(bytes([0x7D, 0x5D]), bytes([0x7D]))
    replies = []
    i = raw.find(bytes([0x08, 0x81]))
    while i != -1 and i + 10 <= len(raw):
        frame = raw[i:i + 10]
        total = sum(frame)
        while total > 0xFF:
            total = (total & 0xFF) + (total >> 8)
        if total == 0xFF:
            replies.append((frame[2], frame[3] | frame[4] << 8, int.from_bytes(frame[5:9], "little")))
        i = raw.find(bytes([0x08, 0x81]), i + 1)
    return replies


def srxl_frames(data):
    """The SRXL telemetry frames in the bytes the board sent: the sixteen payload bytes behind the two address
    bytes and the length of each frame whose CRC16 over its payload reads back little-endian."""
    frames = []
    i = data.find(bytes([0xA5, 0x80, 0x15]))
    while i != -1 and i + 21 <= len(data):
        frame = data[i:i + 21]
        if crc16_xmodem(frame[3:19]) == int.from_bytes(frame[19:21], "little"):
            frames.append(frame[3:19])
            i = data.find(bytes([0xA5, 0x80, 0x15]), i + 21)
        else:
            i = data.find(bytes([0xA5, 0x80, 0x15]), i + 1)
    return frames


def hub_frames(data):
    """The FrSky hub frames in the bytes the board sent: the id and the unstuffed sixteen-bit value of each
    three-byte run between the header and tail bytes."""
    frames = []
    for part in data.split(bytes([0x5E])):
        raw = part.replace(bytes([0x5D, 0x3E]), bytes([0x5E])).replace(bytes([0x5D, 0x3D]), bytes([0x5D]))
        if len(raw) == 3:
            frames.append((raw[0], raw[1] | raw[2] << 8))
    return frames


def ibus_request(command, address):
    """An iBus telemetry request: the length four, the command over the sensor address, and the checksum
    from 0xFFFF down."""
    body = bytes([0x04, command | address])
    return body + ((0xFFFF - sum(body)) & 0xFFFF).to_bytes(2, "little")


def sport_unescape(data):
    """The bytes the board sent on a SmartPort line with their escapes undone."""
    raw = bytearray()
    escaped = False
    for b in data:
        if escaped:
            raw.append(b ^ 0x20)
            escaped = False
        elif b == 0x7D:
            escaped = True
        else:
            raw.append(b)
    return raw


def sport_checked_frames(data, frame_id):
    """The eight-byte SmartPort frames of one frame id in the bytes the board sent, unescaped, whose FrSky
    checksum agrees."""
    raw = sport_unescape(data)
    frames = []
    i = 0
    while i + 8 <= len(raw):
        frame = raw[i:i + 8]
        total = sum(frame[:7])
        while total > 0xFF:
            total = (total & 0xFF) + (total >> 8)
        if frame[0] == frame_id and frame[7] == 0xFF - total:
            frames.append(bytes(frame))
            i += 8
        else:
            i += 1
    return frames


def sport_frames(data):
    """The SmartPort data frames in the bytes the board sent: the value id and the value of each checked frame
    of the data frame id."""
    return [(f[1] | f[2] << 8, int.from_bytes(f[3:7], "little")) for f in sport_checked_frames(data, 0x10)]


def sport_msp_frames(data):
    """The MSP reply chunks in the bytes the board sent: the six bytes behind the server frame id of each
    checked frame."""
    return [f[1:7] for f in sport_checked_frames(data, 0x32)]


def sport_request(payload):
    """An MSP request from a SmartPort receiver: the start byte, the request sensor id, the client frame id,
    the six payload bytes and the FrSky checksum, escaped past the sensor id."""
    body = bytes([0x30]) + payload
    total = sum(body)
    while total > 0xFF:
        total = (total & 0xFF) + (total >> 8)
    body += bytes([0xFF - total])
    stuffed = b"".join(bytes([0x7D, b ^ 0x20]) if b in (0x7D, 0x7E) else bytes([b]) for b in body)
    return bytes([0x7E, 0x0D]) + stuffed


def crc8_dvb_s2(data):
    """The CRC8 of polynomial 0xD5 from zero."""
    crc = 0
    for b in data:
        crc ^= b
        for _ in range(8):
            crc = ((crc << 1) ^ 0xD5) & 0xFF if crc & 0x80 else (crc << 1) & 0xFF
    return crc


def ghst_frames(channels_us):
    """Two Ghost frames for the flight controller, each the address, the length, the type, the four
    twelve-bit primary channels in quarter microseconds from 988 us, four more bytes and the CRC8 of the type
    and payload: one with the link quality, the RSSI and the normal RF protocol, one with aux channels 5 to 8."""
    bits = 0
    for i, v in enumerate(channels_us[:4]):
        bits |= ((v - 988) * 4 & 0xFFF) << (12 * i)

    def frame(kind, tail):
        body = bytes([kind]) + bits.to_bytes(6, "little") + bytes(tail)
        return bytes([0x82, 12]) + body + bytes([crc8_dvb_s2(body)])
    return [frame(0x33, [100, 60, 0x05, 20]), frame(0x30, [128, 128, 128, 128])]


def ghst_msp_request(payload):
    """A Ghost MSP request frame for the flight controller: the address, the length, the type, the MSP
    tunnel's payload zero-filled to ten bytes and the CRC8 of the type and payload."""
    body = bytes([0x21]) + payload.ljust(10, b"\0")
    return bytes([0x82, 12]) + body + bytes([crc8_dvb_s2(body)])


def ghst_replies(data):
    """The Ghost telemetry frames in the bytes from the flight controller: the receiver's address, the length
    twelve, the type, ten payload bytes and the CRC8 of the type and payload, which must check."""
    frames = []
    i = 0
    while i + 14 <= len(data):
        if data[i] == 0x89 and data[i + 1] == 12 and crc8_dvb_s2(data[i + 2:i + 13]) == data[i + 13]:
            frames.append((data[i + 2], data[i + 3:i + 13]))
            i += 14
        else:
            i += 1
    return frames


def ghst_msp_exchange(sender, payload, count, wait):
    """The six-byte chunks of the Ghost MSP reply to a request, read until count of them are in or the wait
    runs out. The request goes out again, and the count starts over, when no chunk comes within a second,
    since the receiver keeps only the later of two frames that reach the image together."""
    deadline = time.time() + wait
    while True:
        mark = len(sender.received)
        sender.outbox.append(ghst_msp_request(payload))
        resend = time.time() + 1.0
        while True:
            chunks = [p[:6] for k, p in ghst_replies(sender.received[mark:]) if k == 0x28]
            if len(chunks) >= count or time.time() >= deadline or (not chunks and time.time() >= resend):
                break
            time.sleep(0.05)
        if chunks or time.time() >= deadline:
            break
    time.sleep(0.3)
    return [p[:6] for k, p in ghst_replies(sender.received[mark:]) if k == 0x28]


def jeti_frame(channels_us):
    """A Jeti EX Bus channel frame: the channel header with the frame length, a packet id, the channel data
    id and the data length, the channels in eighths of a microsecond little-endian, and the reflected CRC16
    little-endian, so the CRC over the whole frame reads zero."""
    data = b"".join((v * 8).to_bytes(2, "little") for v in channels_us[:16])
    body = bytes([0x3E, 0x03, 6 + len(data) + 2, 0x01, 0x31, len(data)]) + data
    return body + jeti_crc16(body).to_bytes(2, "little")


def jeti_crc16(data):
    """The EX Bus CRC16 from zero over the reflected CCITT polynomial."""
    crc = 0
    for b in data:
        d = b ^ (crc & 0xFF)
        d ^= (d << 4) & 0xFF
        crc = (((d << 8) | ((crc & 0xFF00) >> 8)) ^ (d >> 4) ^ (d << 3)) & 0xFFFF
    return crc


def jeti_request(packet):
    """An EX Bus telemetry request that lets the flight controller answer: the request header, the frame
    length, the packet id, the telemetry request id with no data, and the CRC16 little-endian."""
    body = bytes([0x3D, 0x01, 8, packet, 0x3A, 0])
    return body + jeti_crc16(body).to_bytes(2, "little")


def jeti_answers(data):
    """The EX Bus telemetry answers in the bytes from the flight controller: the answer header and length, with
    the CRC16 over the whole frame reading zero."""
    frames = []
    i = 0
    while i + 8 <= len(data):
        n = data[i + 2]
        if data[i] == 0x3B and data[i + 1] == 0x01 and 8 <= n <= len(data) - i and jeti_crc16(data[i:i + n]) == 0:
            frames.append(data[i:i + n])
            i += n
        else:
            i += 1
    return frames


def crc16_xmodem(data):
    """The CRC16 of polynomial 0x1021 from zero, most significant bit first."""
    crc = 0
    for b in data:
        crc ^= b << 8
        for _ in range(8):
            crc = ((crc << 1) ^ 0x1021) & 0xFFFF if crc & 0x8000 else (crc << 1) & 0xFFFF
    return crc


def sumd_frame(channels_us):
    """A SUMD frame: the sync byte, the valid state, the channel count, the channels in eighths of a
    microsecond big-endian, and the CRC16 over all of it."""
    body = bytes([0xA8, 0x01, len(channels_us)]) + b"".join((v * 8).to_bytes(2, "big") for v in channels_us)
    return body + crc16_xmodem(body).to_bytes(2, "big")


def sumh_frame(channels_us):
    """A SUMH frame: the sync byte, two bytes the receiver skips, eight channels big-endian as
    (us + 375) * 6.4, the zero before the last byte, and a last byte it skips."""
    words = b"".join(round((v + 375) * 6.4).to_bytes(2, "big") for v in channels_us[:8])
    return bytes([0xA8, 0x00, 0x00]) + words + bytes([0x00, 0x00])


def srxl2_frame(channels_us, reply=0):
    """An SRXL2 control data packet of channel data: the device asked to reply, full RSSI, no frame losses, a
    mask over the first channels and a word per channel little-endian in 1/64 us from 988 us, then the CRC-16
    high byte first."""
    ch = channels_us[:16]
    body = bytes([0xA6, 0xCD, 12 + 2 * len(ch) + 2, 0x00, reply, 100, 0, 0]) + ((1 << len(ch)) - 1).to_bytes(4, "little") \
        + b"".join(((v - 988) * 64).to_bytes(2, "little") for v in ch)
    return body + crc16_xmodem(body).to_bytes(2, "big")


def spektrum_frame(channels_us):
    """A Spektrum 2048 frame: the fade count and the DSMX 11 ms system byte, then seven channel words
    big-endian, each the channel number above an eleven-bit value in half microseconds from 988 us."""
    words = b"".join(((ch << 11) | ((v - 988) * 2 & 0x7FF)).to_bytes(2, "big") for ch, v in enumerate(channels_us[:7]))
    return bytes([0x00, 0xB2]) + words


def xbus_frame(channels_us):
    """An XBUS mode B frame of twelve channels: the start byte, the channels big-endian in steps of
    1400/4096 us from 800 us, and the CRC16 over the rest."""
    body = bytes([0xA1]) + b"".join((round((v - 800) * 4096 / 1400)).to_bytes(2, "big") for v in channels_us[:12])
    return body + crc16_xmodem(body).to_bytes(2, "big")


class SerialReceiver(threading.Thread):
    """Sends a receiver protocol's frames on UART3's port about every 14 ms: roll and yaw at mid, pitch at
    1599 us, throttle low, in the protocol's frame."""

    def __init__(self, frame):
        super().__init__(daemon=True)
        self.frames = frame if isinstance(frame, list) else [frame]
        self.stop = threading.Event()
        self.received = b""
        self.outbox = []

    def run(self):
        sock = None
        deadline = time.time() + 10
        while sock is None and time.time() < deadline and not self.stop.is_set():
            try:
                sock = socket.create_connection(("127.0.0.1", RX_PORT), timeout=1)
                sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            except OSError:
                time.sleep(0.1)
        turn = 0
        while sock is not None and not self.stop.is_set():
            try:
                sock.sendall(self.outbox.pop(0) if self.outbox else self.frames[turn % len(self.frames)])
            except OSError:
                break
            turn += 1
            time.sleep(0.014)
            if select.select([sock], [], [], 0)[0]:
                try:
                    self.received += sock.recv(4096)
                except OSError:
                    break
        if sock is not None:
            sock.close()


def tofsense_frame(distance_mm):
    """A Nooploop TOFSense frame: the two sync bytes, the id, the system time, the distance in millimetres in
    three bytes, a valid status, the signal strength, a reserved byte and the sum of the first fifteen bytes."""
    body = (bytes([0x57, 0x00, 0xFF, 0x00]) + (1000).to_bytes(4, "little") + distance_mm.to_bytes(3, "little")
            + bytes([0x00]) + (300).to_bytes(2, "little") + bytes([0x00]))
    return body + bytes([sum(body) & 0xFF])


def upt1_frame(distance_mm, flow_x=100, flow_y=-50, span_us=10000, confidence=90):
    """A UP-T1 frame: header, length, flow integrals in radians times ten thousand, integration span, distance
    in millimetres, laser status available, confidence, exclusive-or of the ten data bytes and footer."""
    data = (flow_x.to_bytes(2, "little", signed=True) + flow_y.to_bytes(2, "little", signed=True)
            + span_us.to_bytes(2, "little") + distance_mm.to_bytes(2, "little") + bytes([0xF5, confidence]))
    x = 0
    for b in data:
        x ^= b
    return bytes([0xFE, 0x0A]) + data + bytes([x, 0x55])


def gimbal_frame(roll, pitch, yaw, mode=0, sens=15):
    """A head tracker command frame: the opcode 0x5AA5, the mode and sensitivity, four padding bits, the
    12-bit roll, pitch and yaw, and the CRC16 of the first eight bytes, high byte first."""
    bits = (roll & 0xFFF) << 4 | (pitch & 0xFFF) << 16 | (yaw & 0xFFF) << 28
    body = bytes([0xA5, 0x5A, (mode & 7) | (sens & 0x1F) << 3]) + bits.to_bytes(5, "little")
    crc = crc16_xmodem(body)
    return body + bytes([crc >> 8, crc & 0xFF])


def gimbal_frames(data):
    """The command frames in data whose CRC checks, as mode, sensitivity, roll, pitch and yaw."""
    def signed(value, width):
        return value - (1 << width) if value >> (width - 1) & 1 else value
    frames = []
    i = 0
    while i + 10 <= len(data):
        f = data[i:i + 10]
        crc = crc16_xmodem(f[:8])
        if f[:2] == b"\xa5\x5a" and f[8] == crc >> 8 and f[9] == crc & 0xFF:
            bits = int.from_bytes(f[3:8], "little")
            frames.append((f[2] & 7, signed(f[2] >> 3, 5), signed(bits >> 4 & 0xFFF, 12),
                           signed(bits >> 16 & 0xFFF, 12), signed(bits >> 28 & 0xFFF, 12)))
            i += 10
        else:
            i += 1
    return frames


class Lidar(threading.Thread):
    """A rangefinder on UART4's port sending a frame every 10 ms: by default a TFmini's two sync bytes, 150 cm,
    a strength of 500, the short integral time, a reserved byte and the checksum of the first eight bytes."""

    def __init__(self, frame=None, prefix=b""):
        super().__init__(daemon=True)
        self.stop = threading.Event()
        self.frame = frame
        self.prefix = prefix

    def run(self):
        sock = None
        deadline = time.time() + 10
        while sock is None and time.time() < deadline and not self.stop.is_set():
            try:
                sock = socket.create_connection(("127.0.0.1", GPS_PORT), timeout=1)
            except OSError:
                time.sleep(0.1)
        body = bytes([0x59, 0x59]) + (150).to_bytes(2, "little") + (500).to_bytes(2, "little") + bytes([0x02, 0x00])
        frame = self.frame if self.frame is not None else body + bytes([sum(body) & 0xFF])
        if sock is not None and self.prefix:
            try:
                sock.sendall(self.prefix)
            except OSError:
                sock = None
        while sock is not None and not self.stop.is_set():
            try:
                sock.sendall(self.frame if self.frame is not None else frame)
            except OSError:
                break
            time.sleep(0.01)
        if sock is not None:
            sock.close()


def tfmini_frame(distance_cm):
    """A TFmini frame at a distance with a strength of 500 and the short integral time."""
    body = bytes([0x59, 0x59]) + distance_cm.to_bytes(2, "little") + (500).to_bytes(2, "little") + bytes([0x02, 0x00])
    return body + bytes([sum(body) & 0xFF])


class Camera(threading.Thread):
    """A RunCam camera on UART4's port: answers each device information request with protocol 1.0 and the
    power, WiFi and mode buttons, and keeps every packet the flight controller sends."""

    def __init__(self):
        super().__init__(daemon=True)
        self.stop = threading.Event()
        self.received = b""

    def run(self):
        sock = None
        deadline = time.time() + 10
        while sock is None and time.time() < deadline and not self.stop.is_set():
            try:
                sock = socket.create_connection(("127.0.0.1", GPS_PORT), timeout=1)
            except OSError:
                time.sleep(0.1)
        if sock is not None:
            sock.settimeout(0.02)
        info = bytes([0xCC, 0x00, crc8_dvb_s2(bytes([0xCC, 0x00]))])
        answered = 0
        while sock is not None and not self.stop.is_set():
            try:
                self.received += sock.recv(4096)
            except socket.timeout:
                pass
            except OSError:
                break
            if self.received.count(info) > answered:
                answered += 1
                reply = bytes([0xCC, 0x01, 0x07, 0x00])
                sock.sendall(reply + bytes([crc8_dvb_s2(reply)]))
        if sock is not None:
            sock.close()


class Receiver(threading.Thread):
    """Sends CRSF frames on UART3's port at 50 Hz: roll, pitch and yaw at mid, throttle low. A number in left limits how
    many more frames it sends, None sets no limit, and sent is the last frame's time."""

    def __init__(self):
        super().__init__(daemon=True)
        self.channels = [992, 992, 172, 992] + [992] * 12
        self.left = None
        self.sent = 0.0
        self.stop = threading.Event()
        self.frames = {}
        self.last = {}
        self.pending = b""
        self.outbox = []
        self.msp_replies = []
        self.display_frames = []

    def count_frames(self, data):
        """Counts telemetry frames in the bytes read back from the port, and keeps the last payload, by frame type."""
        self.pending += data
        while len(self.pending) >= 2:
            length = self.pending[1]
            if length < 2 or length > 62:
                self.pending = self.pending[1:]
                continue
            if len(self.pending) < length + 2:
                break
            frame = self.pending[:length + 2]
            self.pending = self.pending[length + 2:]
            if crc8(frame[2:-1]) == frame[-1]:
                self.frames[frame[2]] = self.frames.get(frame[2], 0) + 1
                self.last[frame[2]] = frame[3:-1]
                if frame[2] == 0x7B:
                    self.msp_replies.append(frame)
                if frame[2] == 0x7D:
                    self.display_frames.append(frame)

    def set(self, roll, pitch, throttle, yaw):
        self.channels = [roll, pitch, throttle, yaw] + [992] * 12

    def run(self):
        sock = None
        deadline = time.time() + 10
        while sock is None and time.time() < deadline and not self.stop.is_set():
            try:
                sock = socket.create_connection(("127.0.0.1", RX_PORT), timeout=1)
            except OSError:
                time.sleep(0.1)
        if sock is not None:
            sock.settimeout(0.005)
        while sock is not None and not self.stop.is_set():
            try:
                left = self.left
                if left != 0:
                    sock.sendall(crsf_frame(self.channels))
                    self.sent = time.time()
                    if left is not None:
                        self.left = left - 1
                if self.outbox:
                    sock.sendall(self.outbox.pop(0))
            except OSError:
                break
            try:
                self.count_frames(sock.recv(4096))
            except socket.timeout:
                pass
            except OSError:
                break
            time.sleep(0.02)
        if sock is not None:
            sock.close()
def sa_crc(data):
    """The SmartAudio check byte: CRC-8 with the polynomial 0xD5."""
    crc = 0
    for b in data:
        crc ^= b
        for _ in range(8):
            crc = ((crc << 1) ^ 0xD5) & 0xFF if crc & 0x80 else (crc << 1) & 0xFF
    return crc


class SmartAudio(threading.Thread):
    """A SmartAudio transmitter on UART6's port, or the port it is given: it answers the settings request with
    the channel or the frequency it was last told, channel A1 at first, at its first power level. It answers the
    pit mode frequency request with 5584 MHz and every other command with its value, and records each command with
    its value. Version 1 reports no pit mode."""

    def __init__(self, port=LOG_PORT, version=2):
        super().__init__(daemon=True)
        self.stop = threading.Event()
        self.commands = []
        self.pending = b""
        self.port = port
        self.version = version
        self.channel, self.frequency, self.by_frequency = 0, 5865, 0

    def take(self, sock):
        while True:
            start = self.pending.find(b"\xaa\x55")
            if start < 0 or len(self.pending) < start + 4:
                return
            length = self.pending[start + 3]
            if len(self.pending) < start + 5 + length:
                return
            code = self.pending[start + 2] >> 1
            payload = self.pending[start + 4:start + 4 + length]
            self.pending = self.pending[start + 5 + length:]
            value = int.from_bytes(payload, "big") if payload else 0
            self.commands.append((code, value))
            if code == 1:
                code, power = (0x01, 7) if self.version == 1 else (0x09, 0)
                body = bytes([code, 0x05, self.channel, power, self.by_frequency, *self.frequency.to_bytes(2, "big")])
            elif code == 4:
                freq = (5584 | 0x4000) if value & 0x4000 else value
                if not value & 0xC000:
                    self.frequency, self.by_frequency = value, 1
                body = bytes([0x04, 0x03, freq >> 8, freq & 0xFF, 0x01])
            else:
                if code == 3:
                    self.channel, self.by_frequency = payload[0], 0
                body = bytes([code, 0x02, payload[0] if payload else 0, 0x01])
            sock.sendall(b"\xaa\x55" + body + bytes([sa_crc(body)]))

    def run(self):
        sock = None
        deadline = time.time() + 10
        while sock is None and time.time() < deadline and not self.stop.is_set():
            try:
                sock = socket.create_connection(("127.0.0.1", self.port), timeout=1)
            except OSError:
                time.sleep(0.1)
        if sock is not None:
            sock.settimeout(0.05)
        while sock is not None and not self.stop.is_set():
            try:
                data = sock.recv(4096)
            except socket.timeout:
                continue
            except OSError:
                break
            if not data:
                break
            self.pending += data
            try:
                self.take(sock)
            except OSError:
                break
        if sock is not None:
            sock.close()


failures = []
features = None


def build_features(image):
    """The features the image's build contains, from the feature package generated beside its bin directory,
    or None for a build without one, which counts as every feature."""
    path = os.path.join(os.path.dirname(os.path.dirname(image)), "gen", "adaflight-build_features.ads")
    try:
        with open(path) as f:
            text = f.read()
    except OSError:
        return None
    return {m.group(1): m.group(2) == "True"
            for m in re.finditer(r"^\s*(\w+)\s*: constant Boolean := (\w+);", text, re.M)}


def built(feature):
    """Whether the image contains the feature, with a SKIP line for the checks that need a feature it leaves
    out."""
    if features is None or features.get(feature, True):
        return True
    print(f"SKIP the checks that need {feature}: the build leaves it out")
    return False


def contains(feature):
    """Whether the image contains the feature."""
    return features is None or features.get(feature, True)


def check(name, ok, detail=""):
    print(f"{'PASS' if ok else 'FAIL'} {name}{': ' + detail if detail and not ok else ''}")
    if not ok:
        failures.append(name)


def kiss_crc(data):
    crc = 0
    for byte in data:
        crc ^= byte
        for _ in range(8):
            crc = ((crc << 1) ^ 0x07) & 0xFF if crc & 0x80 else (crc << 1) & 0xFF
    return crc


class ESC(threading.Thread):
    """The ESCs' telemetry line on UART6's port: a ten byte frame every 30 ms with 42 degrees, 16.10 V,
    2.50 A, 77 mAh and 345 hundred electrical revolutions per minute, the charge growing by one mAh every
    tenth frame when growing is set."""

    FRAME = bytes([42]) + (1610).to_bytes(2, "big") + (250).to_bytes(2, "big") + (77).to_bytes(2, "big") \
        + (345).to_bytes(2, "big")

    def __init__(self, growing=False):
        super().__init__(daemon=True)
        self.stop = threading.Event()
        self.growing = growing

    def run(self):
        sock = None
        deadline = time.time() + 10
        while sock is None and time.time() < deadline and not self.stop.is_set():
            try:
                sock = socket.create_connection(("127.0.0.1", LOG_PORT), timeout=1)
            except OSError:
                time.sleep(0.1)
        if sock is None:
            return
        sent = 0
        while not self.stop.is_set():
            body = self.FRAME[:5] + (77 + sent // 10).to_bytes(2, "big") + self.FRAME[7:] if self.growing else self.FRAME
            try:
                sock.sendall(body + bytes([kiss_crc(body)]))
            except OSError:
                break
            sent += 1
            time.sleep(0.03)
        sock.close()


class ESCInfo(threading.Thread):
    """The ESC on UART6's port that answers the DShot ESC information command, a frame of 6 to motor 0 in the
    image's DShot log, with a KISS version 2 information frame: serial number 01 to 0C, firmware 1.31b, a
    KISS24A, normal rotation and 3D off."""

    FRAME = bytes(range(1, 13)) + bytes([255, 131, ord("b"), 3, 0, 0, 0, 0])

    def __init__(self, log):
        super().__init__(daemon=True)
        self.stop = threading.Event()
        self.log = log
        self.answers = 0

    def requests(self):
        try:
            with open(self.log) as f:
                return f.read().split().count("0,6,1")
        except OSError:
            return 0

    def run(self):
        sock = None
        deadline = time.time() + 10
        while sock is None and time.time() < deadline and not self.stop.is_set():
            try:
                sock = socket.create_connection(("127.0.0.1", LOG_PORT), timeout=1)
            except OSError:
                time.sleep(0.1)
        if sock is None:
            return
        frame = self.FRAME + bytes([kiss_crc(self.FRAME)])
        seen = self.requests()
        while not self.stop.is_set():
            now = self.requests()
            if now > seen:
                seen = now
                try:
                    sock.sendall(frame)
                except OSError:
                    break
                self.answers += 1
            time.sleep(0.0005)
        sock.close()


def ltm_frames(data):
    """The LTM frames in a byte stream with good checksums, as (letter, payload) pairs."""
    sizes = {ord("A"): 6, ord("S"): 7, ord("G"): 14, ord("O"): 14}
    frames = []
    i = data.find(b"$T")
    while 0 <= i and i + 3 <= len(data):
        size = sizes.get(data[i + 2])
        if size is not None and i + 3 + size < len(data):
            payload = data[i + 3:i + 3 + size]
            check = 0
            for b in payload:
                check ^= b
            if check == data[i + 3 + size]:
                frames.append((chr(data[i + 2]), payload))
        i = data.find(b"$T", i + 2)
    return frames


MAVLINK_CRC_EXTRA = {0: 50, 30: 39, 42: 28, 44: 221, 46: 11, 47: 153, 51: 196, 73: 38, 77: 143, 148: 178}


def x25(data, crc=0xFFFF):
    for byte in data:
        tmp = (byte ^ crc) & 0xFF
        tmp = (tmp ^ (tmp << 4)) & 0xFF
        crc = ((crc >> 8) ^ (tmp << 8) ^ (tmp << 3) ^ (tmp >> 4)) & 0xFFFF
    return crc


def mavlink_frames(data):
    """The MAVLink 2 frames in a byte stream with good checksums among the known messages, as (id, payload)."""
    frames = []
    i = data.find(b"\xfd")
    while 0 <= i and i + 12 <= len(data):
        length = data[i + 1]
        end = i + 10 + length + 2 + (13 if data[i + 2] & 1 else 0)
        msg = data[i + 7] | data[i + 8] << 8 | data[i + 9] << 16
        if msg in MAVLINK_CRC_EXTRA and end <= len(data):
            crc = x25(bytes(data[i + 1:i + 10 + length]) + bytes([MAVLINK_CRC_EXTRA[msg]]))
            if crc == data[i + 10 + length] | data[i + 11 + length] << 8:
                frames.append((msg, data[i + 10:i + 10 + length]))
        i = data.find(b"\xfd", i + 1)
    return frames


def mavlink_sequences(data):
    """The sequence numbers of the MAVLink 2 frames that follow one another in a byte stream, from its first frame
    with a good checksum among the known messages."""
    seqs = []
    i = data.find(b"\xfd")
    while 0 <= i and i + 12 <= len(data):
        length = data[i + 1]
        end = i + 12 + length + (13 if data[i + 2] & 1 else 0)
        msg = data[i + 7] | data[i + 8] << 8 | data[i + 9] << 16
        if seqs or (msg in MAVLINK_CRC_EXTRA and end <= len(data)
                    and x25(bytes(data[i + 1:i + 10 + length]) + bytes([MAVLINK_CRC_EXTRA[msg]]))
                    == data[i + 10 + length] | data[i + 11 + length] << 8):
            if end > len(data):
                break
            seqs.append(data[i + 4])
            i = end if end < len(data) and data[end] == 0xFD else -1
        else:
            i = data.find(b"\xfd", i + 1)
    return seqs


MAVLINK_STREAM_CRC_EXTRA = {0: 50, 1: 124, 2: 137, 24: 24, 30: 39, 33: 104, 35: 244, 42: 28, 46: 11, 49: 39, 74: 20,
                            147: 154, 242: 104, 253: 83}


def mavlink_stream_walk(data):
    """The MAVLink 2 stream messages that follow one another in a byte stream from its first frame with a good
    checksum, as (id, sequence number, size) triples, and how many bytes are left after the last of them."""
    frames = []
    i = data.find(b"\xfd")
    while 0 <= i and i + 12 <= len(data):
        length = data[i + 1]
        end = i + 12 + length
        msg = data[i + 7] | data[i + 8] << 8 | data[i + 9] << 16
        good = (data[i] == 0xFD and data[i + 2] == 0 and msg in MAVLINK_STREAM_CRC_EXTRA and end <= len(data)
                and x25(bytes(data[i + 1:i + 10 + length]) + bytes([MAVLINK_STREAM_CRC_EXTRA[msg]]))
                == data[i + 10 + length] | data[i + 11 + length] << 8)
        if good:
            frames.append((msg, data[i + 4], end - i))
            i = end
        elif frames:
            break
        else:
            i = data.find(b"\xfd", i + 1)
    return frames, (len(data) - i if frames else len(data))


def mavlink_command_long(command, param1):
    """A COMMAND_LONG from a ground station (system 255) to system 1, component 1."""
    payload = struct.pack("<7fHBBB", param1, 0, 0, 0, 0, 0, 0, command, 1, 1, 0)
    header = bytes([len(payload), 0, 0, 0, 255, 190]) + (76).to_bytes(3, "little")
    crc = x25(header + payload + bytes([152]))
    return b"\xfd" + header + payload + crc.to_bytes(2, "little")


def mavlink_frame(msg, payload, extra):
    """A MAVLink 2 frame from a ground station (system 255, component 190) with the message's CRC extra."""
    header = bytes([len(payload), 0, 0, 0, 255, 190]) + msg.to_bytes(3, "little")
    crc = x25(header + payload + bytes([extra]))
    return b"\xfd" + header + payload + crc.to_bytes(2, "little")


def mavlink_exchange(mav, frame, wait=0.6):
    """The frames a ground station's frame is answered with, each payload padded to its full length."""
    mav.sendall(frame)
    return [(m, bytes(p) + bytes(40)) for m, p in mavlink_frames(read_all(mav, wait))]


def mavlink_first(frames, msg):
    return next((p for m, p in frames if m == msg), None)


MISSION_POINTS = [(407000000, -1050000000, 30.0), (407010000, -1050010000, 45.0)]


def mavlink_mission_upload(mav):
    """A ground station uploads two waypoints: the count, then each item as it is asked for."""
    got = mavlink_exchange(mav, mavlink_frame(44, struct.pack("<HBBBI", 2, 1, 1, 0, 0), 221))
    asked = mavlink_first(got, 51)
    check("mission count answered with a request for item 0", asked is not None and asked[0] | asked[1] << 8 == 0,
          repr([m for m, _ in got]))
    for seq, (lat, lon, alt) in enumerate(MISSION_POINTS):
        item = struct.pack("<4fiifHHBBBBBB", 0, 0, 0, 0, lat, lon, alt, seq, 16, 1, 1, 5, 0, 1, 0)
        got = mavlink_exchange(mav, mavlink_frame(73, item, 38))
        if seq == 0:
            asked = mavlink_first(got, 51)
            check("first mission item answered with a request for item 1",
                  asked is not None and asked[0] | asked[1] << 8 == 1, repr([m for m, _ in got]))
        else:
            ack = mavlink_first(got, 47)
            check("last mission item acknowledged as accepted", ack is not None and ack[2] == 0,
                  repr([m for m, _ in got]))
    current = [p for m, p in mavlink_exchange(mav, b"", 2.5) if m == 42]
    check("mission current reports two stored items", any(p[2] | p[3] << 8 == 2 for p in current),
          repr([bytes(p[:6]).hex() for p in current]))


def mavlink_mission_readback(mav):
    """After a restart the station reads both waypoints back, sets the current item and clears the plan."""
    got = mavlink_exchange(mav, mavlink_frame(43, struct.pack("<BBB", 1, 1, 0), 132))
    count = mavlink_first(got, 44)
    check("stored mission survives a restart with its two items", count is not None and count[0] | count[1] << 8 == 2,
          repr([m for m, _ in got]))
    for seq, (lat, lon, alt) in enumerate(MISSION_POINTS):
        got = mavlink_exchange(mav, mavlink_frame(51, struct.pack("<HBBB", seq, 1, 1, 0), 196))
        item = mavlink_first(got, 73)
        fields = struct.unpack("<4fiifHHBBBBBB", item[:38]) if item else None
        check(f"mission item {seq} read back with its position and altitude",
              fields is not None and fields[4] == lat and fields[5] == lon and abs(fields[6] - alt) < 0.01
              and fields[7] == seq and fields[8] == 16, repr(fields))
    mav.sendall(mavlink_frame(47, struct.pack("<BBBBI", 1, 1, 0, 0, 0), 153))
    got = mavlink_exchange(mav, mavlink_frame(41, struct.pack("<HBB", 9, 1, 1), 28))
    ack = mavlink_first(got, 47)
    check("set current past the plan answered with an error", ack is not None and ack[2] == 1,
          repr([m for m, _ in got]))
    got = mavlink_exchange(mav, mavlink_frame(41, struct.pack("<HBB", 1, 1, 1), 28))
    check("set current inside the plan answered with the current item and no error",
          mavlink_first(got, 42) is not None and mavlink_first(got, 47) is None, repr([m for m, _ in got]))
    got = mavlink_exchange(mav, mavlink_frame(45, struct.pack("<BBB", 1, 1, 0), 232))
    ack = mavlink_first(got, 47)
    check("mission clear acknowledged as accepted", ack is not None and ack[2] == 0, repr([m for m, _ in got]))
    got = mavlink_exchange(mav, mavlink_frame(43, struct.pack("<BBB", 1, 1, 0), 132))
    count = mavlink_first(got, 44)
    check("cleared mission lists no item", count is not None and count[0] | count[1] << 8 == 0,
          repr([m for m, _ in got]))
    # A home set over the link and a mission count in one write: the item after them gives its altitude above
    # that home, which no GPS has set here.
    home = struct.pack("<7fHBBB", 0, 0, 0, 0, 40.7, -105.0, 100.0, 179, 1, 1, 0)
    got = mavlink_exchange(mav, mavlink_frame(76, home, 152)
                           + mavlink_frame(44, struct.pack("<HBBBI", 1, 1, 1, 0, 0), 221))
    ack = mavlink_first(got, 77)
    check("home set over MAVLink acknowledged as accepted", ack is not None and ack[2] == 0,
          repr([m for m, _ in got]))
    check("mission count after it answered with a request for item 0", mavlink_first(got, 51) is not None,
          repr([m for m, _ in got]))
    item = struct.pack("<4fiifHHBBBBBB", 0, 0, 0, 0, 407000000, -1050000000, 20.0, 0, 16, 1, 1, 6, 0, 1, 0)
    got = mavlink_exchange(mav, mavlink_frame(73, item, 38))
    ack = mavlink_first(got, 47)
    check("mission item above home accepted once the link set a home", ack is not None and ack[2] == 0,
          repr([(m, bytes(p[:4]).hex()) for m, p in got if m == 47]))
    mavlink_exchange(mav, mavlink_frame(43, struct.pack("<BBB", 1, 1, 0), 132))
    got = mavlink_exchange(mav, mavlink_frame(51, struct.pack("<HBBB", 0, 1, 1, 0), 196))
    item = mavlink_first(got, 73)
    fields = struct.unpack("<4fiifHHBBBBBB", item[:38]) if item else None
    check("that item reads back at its altitude plus the home's", fields is not None and abs(fields[6] - 120.0) < 0.01,
          repr(fields))
    mav.sendall(mavlink_frame(47, struct.pack("<BBBBI", 1, 1, 0, 0, 0), 153))
    read_all(mav, 0.3)
    mav.sendall(mavlink_frame(43, struct.pack("<BBB", 1, 1, 0), 132))
    seqs = mavlink_sequences(read_all(mav, 1.5))
    check("mission replies take their own sequence numbers on the link",
          len(seqs) >= 5 and all((b - a) % 256 == 1 for a, b in zip(seqs, seqs[1:])), repr(seqs[:24]))
    mav.sendall(mavlink_frame(47, struct.pack("<BBBBI", 1, 1, 0, 0, 0), 153))


def mavlink_override(channels_us):
    """A MAVLink 2 RC channels override from a ground station: channels one to eight, target system and
    component, then channels nine to eighteen, little-endian, with the message's CRC extra 124."""
    ch = (list(channels_us) + [0] * 18)[:18]
    payload = struct.pack("<8H", *ch[:8]) + bytes([1, 1]) + struct.pack("<10H", *ch[8:])
    header = bytes([len(payload), 0, 0, 0, 255, 190]) + (70).to_bytes(3, "little")
    crc = x25(header + payload + bytes([124]))
    return b"\xfd" + header + payload + crc.to_bytes(2, "little")


def fat16_image(path, sectors):
    """A card image: a partition table, then a FAT16 volume of 8-sector clusters from sector 8."""
    start = 8
    volume = sectors - start
    fat_sectors = (volume // 8 * 2 + 511) // 512
    mbr = bytearray(512)
    mbr[446:462] = bytes([0x00, 0x01, 0x01, 0x00, 0x06, 0xFE, 0xFF, 0xFF]) + start.to_bytes(4, "little") \
        + volume.to_bytes(4, "little")
    mbr[510:512] = b"\x55\xAA"
    boot = bytearray(512)
    boot[0:3] = b"\xEB\x3C\x90"
    boot[3:11] = b"ADAFLGHT"
    boot[11:13] = (512).to_bytes(2, "little")
    boot[13] = 8
    boot[14:16] = (1).to_bytes(2, "little")
    boot[16] = 2
    boot[17:19] = (512).to_bytes(2, "little")
    boot[19:21] = volume.to_bytes(2, "little")
    boot[21] = 0xF8
    boot[22:24] = fat_sectors.to_bytes(2, "little")
    boot[24:26] = (63).to_bytes(2, "little")
    boot[26:28] = (255).to_bytes(2, "little")
    boot[28:32] = start.to_bytes(4, "little")
    boot[36] = 0x80
    boot[38] = 0x29
    boot[43:54] = b"ADAFLIGHT  "
    boot[54:62] = b"FAT16   "
    boot[510:512] = b"\x55\xAA"
    fat = bytearray(fat_sectors * 512)
    fat[0:4] = b"\xF8\xFF\xFF\xFF"
    with open(path, "wb") as f:
        f.write(mbr)
        f.write(bytes(512 * (start - 1)))
        f.write(boot)
        f.write(fat)
        f.write(fat)
        f.truncate(sectors * 512)


def fat16_find(data, start, length, name):
    """The directory entry of an 8.3 name in a directory's bytes."""
    for at in range(start, start + length, 32):
        entry = data[at:at + 32]
        if entry[0] == 0:
            return None
        if entry[0:11] == name and entry[11] & 0x08 == 0:
            return entry
    return None


def fat16_log(path):
    """The LOGS directory's first log file's first cluster, from the card image, or the reason there is none."""
    with open(path, "rb") as f:
        data = f.read()
    start = int.from_bytes(data[454:458], "little") * 512
    reserved = int.from_bytes(data[start + 14:start + 16], "little")
    fats = data[start + 16]
    fat_sectors = int.from_bytes(data[start + 22:start + 24], "little")
    root_entries = int.from_bytes(data[start + 17:start + 19], "little")
    cluster_bytes = data[start + 13] * 512
    root = start + (reserved + fats * fat_sectors) * 512
    clusters = root + root_entries * 32
    logs = fat16_find(data, root, root_entries * 32, b"LOGS       ")
    if logs is None or logs[11] & 0x10 == 0:
        return None, "no LOGS directory"
    first = int.from_bytes(logs[26:28], "little")
    at = clusters + (first - 2) * cluster_bytes
    log = fat16_find(data, at, cluster_bytes, b"LOG00001BFL")
    if log is None:
        return None, "no LOG00001.BFL in LOGS"
    first = int.from_bytes(log[26:28], "little")
    if first < 2:
        return None, "log file without a cluster"
    at = clusters + (first - 2) * cluster_bytes
    return data[at:at + cluster_bytes], ""


class Disk:
    """A USB host and its bus over the image's disk port. A message is a letter, a length in two bytes with the high
    one first, then that many bytes. To the image go B for a bus reset, S with a setup packet, O with an endpoint
    number and a packet for it, I with an endpoint number whose transmission ended, U for a suspend and W for a
    resume. The image answers each with X once per endpoint operation (its kind, its address, its length in two
    bytes, its endpoint type, its count and that many bytes) and then E."""

    OPEN, CLOSE, PREPARE, TRANSMIT, STALL, CLEAR, ADDRESS, ARM, TEST, FLUSH = range(10)

    def __init__(self, sock):
        self.sock = sock
        self.sock.settimeout(5)
        self.tag = 0
        self.halts = []
        self.address = None
        self.opened = {}
        self.stalled = set()
        self.armed = {}
        self.waiting = {}

    def exact(self, count):
        data = b""
        while len(data) < count:
            chunk = self.sock.recv(count - len(data))
            if not chunk:
                raise OSError("the disk port closed")
            data += chunk
        return data

    def message(self):
        head = self.exact(3)
        return chr(head[0]), self.exact(head[1] * 256 + head[2])

    def event(self, kind, payload=b""):
        """One bus event and the endpoint operations it leaves, each applied to this host's view of the bus: the
        open endpoints with packet size and type, the stalled ones, each out endpoint's armed receive and each in
        endpoint's packet that waits for the host. A receive that is armed lasts over a close of its endpoint."""
        self.sock.sendall(kind.encode() + struct.pack(">H", len(payload)) + payload)
        done = []
        while True:
            letter, body = self.message()
            if letter == "E":
                return done
            what, address, length, count = body[0], body[1], body[2] * 256 + body[3], body[5]
            number = address & 0x7F
            done.append((what, address, length, body[6:6 + count]))
            if what == self.OPEN:
                self.opened[address] = (length, body[4])
            elif what == self.CLOSE:
                self.opened.pop(address, None)
                if address & 0x80:
                    self.waiting.pop(number, None)
            elif what == self.PREPARE:
                self.armed[number] = length
            elif what == self.TRANSMIT:
                self.waiting[number] = body[6:6 + count]
            elif what == self.STALL:
                self.stalled.add(address)
            elif what == self.CLEAR:
                self.stalled.discard(address)
            elif what == self.ADDRESS:
                self.address = address
            elif what == self.FLUSH and address & 0x80:
                self.waiting.pop(number, None)

    def reset(self):
        """A bus reset, which leaves the endpoints as the image sets them after it."""
        self.opened.clear()
        self.stalled.clear()
        self.armed.clear()
        self.waiting.clear()
        return self.event("B")

    def take(self, number):
        """The packet that waits on an in endpoint, with the end of its transmission reported."""
        if number not in self.waiting:
            raise OSError(f"in endpoint {number} has no packet")
        packet = self.waiting.pop(number)
        self.event("I", bytes([number]))
        return packet

    def give(self, number, packet):
        """A packet to an out endpoint that is armed for its length."""
        if self.armed.get(number, -1) < len(packet):
            raise OSError(f"out endpoint {number} takes no packet of {len(packet)} bytes")
        del self.armed[number]
        self.event("O", bytes([number]) + packet)

    def control(self, kind, request, value=0, index=0, length=0):
        """One control transfer without data from the host: its setup packet, its data stage and its status stage.
        Returns the bytes of the data stage, or None when the image stalls the request."""
        self.stalled -= {0x00, 0x80}
        self.waiting.pop(0, None)
        self.armed.pop(0, None)
        self.event("S", struct.pack("<BBHHH", kind, request, value, index, length))
        got = b""
        if 0x80 in self.stalled:
            return None
        if kind & 0x80 and length:
            while True:
                packet = self.take(0)
                got += packet
                if len(packet) < 64 or len(got) >= length:
                    break
            self.give(0, b"")
        elif self.take(0) != b"":
            raise OSError("a status stage with data")
        return got

    def clear_halt(self, address):
        """An endpoint's halt as a host meets it: noted, then cleared with the standard request."""
        self.halts.append(address)
        self.control(0x02, 1, 0, address)

    def enumerate(self, address):
        """A host's first requests after a bus reset: the device descriptor, an address, the configuration, the
        texts, the configuration set and the request for the count of logical units."""
        self.reset()
        found = {"device": self.control(0x80, 6, 0x0100, 0, 18)}
        self.control(0x00, 5, address)
        found["config"] = self.control(0x80, 6, 0x0200, 0, 255)
        found["texts"] = []
        for index in (1, 2, 3):
            raw = self.control(0x80, 6, 0x0300 | index, 0x0409, 255)
            text = raw and raw[1:2] == b"\x03"
            found["texts"].append(raw[2:raw[0]].decode("utf-16-le", "replace") if text else None)
        found["early"] = dict(self.opened), dict(self.armed)
        self.control(0x00, 9, 1)
        found["units"] = self.control(0xA1, 0xFE, 0, 0, 1)
        return found

    def wrapper(self, block, length, to_host=True, signature=0x43425355):
        self.tag += 1
        self.give(1, struct.pack("<IIIBBB", signature, self.tag, length, 0x80 if to_host else 0, 0, len(block))
                  + block.ljust(16, b"\0"))

    def command(self, block, length, to_host=True, data=b""):
        """One command: its wrapper, its data stage until a short packet, a halt or its length, each halt cleared,
        and its status wrapper. Returns the data toward the host, the status and the residue."""
        self.wrapper(block, length, to_host)
        got = b""
        if to_host:
            while len(got) < length and 1 in self.waiting:
                packet = self.take(1)
                got += packet
                if len(packet) < 64:
                    break
        elif data:
            for k in range(0, len(data), 64):
                if 0x01 in self.stalled or 1 not in self.armed:
                    break
                self.give(1, data[k:k + 64])
            if 0x01 in self.stalled:
                self.clear_halt(0x01)
        if 1 not in self.waiting and 0x81 in self.stalled:
            self.clear_halt(0x81)
        packet = self.take(1)
        if len(packet) != 13 or packet[:4] != b"USBS" or struct.unpack("<I", packet[4:8])[0] != self.tag:
            raise OSError(f"a status wrapper that is not valid: {packet.hex()}")
        _, residue, status = struct.unpack("<IIB", packet[4:])
        return got, status, residue

    def read(self, sector, count):
        block = bytes([0x28, 0]) + struct.pack(">I", sector) + b"\0" + struct.pack(">H", count) + b"\0"
        data, status, _ = self.command(block, count * 512)
        return data if status == 0 else None

    def directory(self):
        """The first sector of the disk's data area, its label and its root directory's files."""
        start_lba = struct.unpack("<I", self.read(0, 1)[454:458])[0]
        boot = self.read(start_lba, 1)
        reserved, fats = struct.unpack("<HB", boot[14:17])
        fat_size, root_cluster = struct.unpack("<I", boot[36:40])[0], struct.unpack("<I", boot[44:48])[0]
        data_lba = start_lba + reserved + fats * fat_size
        root = self.read(data_lba + (root_cluster - 2) * 8, 8)
        files = {}
        label = None
        for i in range(0, len(root), 32):
            entry = root[i:i + 32]
            if entry[0] == 0:
                break
            if entry[11] & 0x08:
                label = entry[:11]
                continue
            name = entry[:8].decode().rstrip() + "." + entry[8:11].decode().rstrip()
            files[name] = {"attr": entry[11],
                           "cluster": struct.unpack("<H", entry[20:22])[0] << 16 | struct.unpack("<H", entry[26:28])[0],
                           "size": struct.unpack("<I", entry[28:32])[0],
                           "created": struct.unpack("<HH", entry[14:18])[::-1],
                           "written": struct.unpack("<HH", entry[22:26])[::-1]}
        return data_lba, label, files


def fat_stamp(seconds):
    """A time in seconds since 1970 as a FAT directory entry's date and time words."""
    t = time.gmtime(seconds)
    return ((t.tm_year - 1980) << 9 | t.tm_mon << 5 | t.tm_mday, t.tm_hour << 11 | t.tm_min << 5 | t.tm_sec // 2)


def mass_storage_checks(image, store, chip, work):
    """Mass storage mode over a flash chip that has a flight log: the requests for it, then a USB host's part."""
    request = os.path.join(work, "msc-request.txt")
    extra = {"ADAFLIGHT_FLASH_IMAGE": chip, "ADAFLIGHT_MASS_STORAGE_REQUEST": request}
    # Without a chip the storage is not ready: the command line says so and the MSP reboot answers 0 and stays.
    proc, sock = start(image, store)
    try:
        time.sleep(2.5)
        ack = msp(sock, 68, bytes([2]))
        check("MSP reboot into mass storage mode without a chip answers not ready", ack == bytes([2, 0]), repr(ack))
        sock.sendall(b"#")
        read_all(sock, 0.8)
        text = cli(sock, "msc", 1.5)
        check("msc without a chip reports no storage", "# Storage not present or failed to initialize!" in text,
              text[-120:])
        check("an image without a chip stays out of mass storage mode", proc.poll() is None, repr(proc.poll()))
    finally:
        stop(proc)
        sock.close()
    def asked_time(proc):
        """The image's exit status and the time of the request it left."""
        try:
            code = proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            code = None
        try:
            with open(request) as f:
                return code, int(f.read().strip())
        except (OSError, ValueError):
            return code, None

    def save_timezone(minutes):
        proc, sock = start(image, store, extra)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            cli(sock, f"set timezone_offset_minutes = {minutes}")
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()

    # The MSP reboot in its UTC mode, without a clock: accepted, and the request has no time.
    proc, sock = start(image, store, extra)
    try:
        time.sleep(2.5)
        ack = msp(sock, 68, bytes([3]))
        check("MSP reboot into mass storage mode accepted", ack == bytes([3, 1]), repr(ack))
        code, asked = asked_time(proc)
        check("MSP reboot restarts into mass storage mode", code == 3, repr(code))
        check("a mass storage request without a clock has no time", asked == 0, repr(asked))
    finally:
        stop(proc)
        sock.close()
    # With a clock and a stored timezone of two hours: the UTC mode asks with the clock's time, the local mode with
    # that time moved by the timezone.
    clock = 1794600000
    save_timezone(120)
    for mode, moved, name in ((3, 0, "UTC"), (2, 120 * 60, "local")):
        proc, sock = start(image, store, extra)
        try:
            time.sleep(2.5)
            set_at = time.time()
            msp(sock, 246, clock.to_bytes(4, "little") + (0).to_bytes(2, "little"))
            ack = msp(sock, 68, bytes([mode]))
            code, asked = asked_time(proc)
            elapsed = time.time() - set_at
            expected = (clock + moved) * 1000
            check(f"MSP reboot into mass storage mode in its {name} mode asks with that mode's time",
                  ack == bytes([mode, 1]) and code == 3 and asked is not None
                  and expected <= asked <= expected + int(elapsed * 1000) + 1500, f"{ack} {code} {asked} {expected}")
        finally:
            stop(proc)
            sock.close()
    # The command line: an offset out of range is refused, and one in range moves the request's time in place of
    # the stored timezone.
    proc, sock = start(image, store, extra)
    try:
        time.sleep(2.5)
        set_at = time.time()
        msp(sock, 246, clock.to_bytes(4, "little") + (0).to_bytes(2, "little"))
        sock.sendall(b"#")
        read_all(sock, 0.8)
        text = cli(sock, "msc 781", 1.5)
        check("msc refuses a timezone offset out of range",
              "INVALID TIMEZONE OFFSET" in text and proc.poll() is None, text[-120:])
        text = cli(sock, "msc -90", 1.5)
        check("msc announces the restart", "# Restarting in mass storage mode" in text and "Rebooting" in text,
              text[-120:])
        code, asked = asked_time(proc)
        elapsed = time.time() - set_at
        check("msc restarts into mass storage mode", code == 3, repr(code))
        expected = (clock - 90 * 60) * 1000
        check("a mass storage request has the clock's time moved by the offset",
              asked is not None and expected <= asked <= expected + int(elapsed * 1000) + 1500,
              f"{asked} {expected} {elapsed:.1f}")
    finally:
        stop(proc)
        sock.close()
    save_timezone(0)
    asked = asked or 0
    # The mode itself, started with that request: a host reads the disk. Each flight start above may have added a
    # log to the chip, and the mode writes none, so the chip's image is read here.
    with open(chip, "rb") as f:
        flash = f.read()
    proc, sock = start(image, store, dict(extra, ADAFLIGHT_MASS_STORAGE=str(asked)), port=DISK_PORT)
    disk = Disk(sock)
    try:
        found = disk.enumerate(5)
        device, config = found["device"] or b"", found["config"] or b""
        check("mass storage device describes itself with one configuration and packets of 64 bytes",
              len(device) == 18 and device[:2] == bytes([18, 1]) and device[7] == 64 and device[17] == 1,
              device.hex())
        check("mass storage device takes the address a host gives it", disk.address == 5, repr(disk.address))
        ends = {config[k + 2]: (config[k + 3], config[k + 4] | config[k + 5] << 8) for k in (18, 25)
                if len(config) == 32 and config[k:k + 2] == bytes([7, 5])}
        check("its configuration is one interface of the bulk-only transport with two bulk endpoints",
              len(config) == 32 and config[:6] == bytes([9, 2, 32, 0, 1, 1]) and config[9:11] == bytes([9, 4])
              and config[13:17] == bytes([2, 8, 6, 0x50]) and ends == {0x81: (2, 64), 0x01: (2, 64)}, config.hex())
        check("its texts name the maker, the board and a serial number from the identifier",
              found["texts"] == ["Adaflight", "Adaflight (CLRACINGF4) MSC", "00ADA0014F57"], repr(found["texts"]))
        check("no bulk endpoint is open before a configuration is set",
              set(found["early"][0]) == {0x00, 0x80} and 1 not in found["early"][1], repr(found["early"]))
        check("a set configuration opens both bulk endpoints and arms the out endpoint for a command",
              disk.opened.get(0x81) == (64, 2) and disk.opened.get(0x01) == (64, 2) and disk.armed.get(1) == 31,
              f"{disk.opened} {disk.armed}")
        check("a device of one logical unit stalls the request for their count", found["units"] is None,
              repr(found["units"]))
        setting = disk.control(0x81, 0x0A, 0, 0, 1)
        check("mass storage interface reports alternate setting 0", setting == b"\0", repr(setting))
        data, status, residue = disk.command(bytes([0x12, 0, 0, 0, 36]), 36)
        check("mass storage inquiry names the disk",
              status == 0 and residue == 0 and data[8:32] == b"ADAFLT  Onboard Flash   " and data[1] == 0x80,
              repr(data))
        _, status, _ = disk.command(bytes([0x00]), 0, to_host=False)
        check("mass storage unit is ready", status == 0, repr(status))
        data, status, _ = disk.command(bytes([0x25]), 8)
        blocks = struct.unpack(">I", data[:4])[0] + 1 if len(data) == 8 else 0
        check("mass storage capacity is a disk past 256 MB in 512 byte blocks",
              status == 0 and data[4:] == struct.pack(">I", 512) and blocks > 256 * 1024 * 2, repr(data))
        data, status, residue = disk.command(bytes([0x1A, 0, 0x3F, 0, 192]), 192)
        check("mass storage mode sense reports write protection",
              status == 0 and residue == 184 and data == bytes([0, 0, 0x80, 0, 0, 0, 0, 0]), repr(data))
        first = disk.read(0, 1)
        start_lba = struct.unpack("<I", first[454:458])[0]
        check("disk has one FAT32 partition", first[510:] == b"\x55\xaa" and first[450] == 0x0C and start_lba > 0,
              first[446:462].hex())
        boot = disk.read(start_lba, 1)
        check("partition starts with a FAT32 boot sector",
              boot[82:90] == b"FAT32   " and boot[11:14] == bytes([0, 2, 8]) and boot[510:] == b"\x55\xaa",
              boot[:96].hex())
        data_lba, label, files = disk.directory()
        used = files.get("ADFL_ALL.BBL", {}).get("size", 0)
        check("disk is labelled for adaflight", label == b"ADAFLT     ", repr(label))
        logs = sorted(name for name in files if re.fullmatch(r"ADFL_\d{3}\.BBL", name))
        check("disk lists each log from 001, the file of all logs and the padding",
              len(logs) >= 1 and logs == [f"ADFL_{k + 1:03}.BBL" for k in range(len(logs))]
              and sorted(files) == logs + ["ADFL_ALL.BBL", "PADDING.TXT"], repr(sorted(files)))
        check("file of all logs is the chip's used space", 2048 <= used < 16 * 1024 * 1024 and used % 2048 == 0
              and flash[used:used + 2048] == b"\xff" * 2048, repr(used))
        log = files.get("ADFL_001.BBL", {"attr": 0, "cluster": 2, "size": 0, "created": None, "written": None})
        sizes = [files[name]["size"] for name in logs]
        check("log files are read-only, each whole blocks long, and together the used space",
              all(files[name]["attr"] == 0x21 for name in logs) and all(size % 2048 == 0 for size in sizes)
              and sum(sizes) == used, f"{sizes} {used}")
        check("each log file starts with a log's header",
              all(flash[sum(sizes[:k]):].startswith(b"H Product:Blackbox") for k in range(len(sizes))), repr(sizes))
        padding = files.get("PADDING.TXT", {"attr": 0, "size": 0})
        check("padding file is hidden and fills the disk to 256 MB",
              padding["attr"] == 0x23 and padding["size"] == 256 * 1024 * 1024 - 2 * used, repr(padding))
        stamp = fat_stamp(asked // 1000)
        check("files are dated from the request's time",
              log["created"] == stamp and log["written"] == stamp
              and files.get("ADFL_ALL.BBL", {}).get("created") == stamp, f"{log} {stamp}")
        sectors = (log["size"] + 511) // 512
        got = b""
        for k in range(0, sectors, 8):
            part = disk.read(data_lba + (log["cluster"] - 2) * 8 + k, min(8, sectors - k))
            if part is None:
                break
            got += part
        size = log["size"]
        check("first log file reads as the chip's bytes", len(got) >= size > 0 and got[:size] == flash[:size],
              f"{len(got)} {size}")
        last = files.get(logs[-1] if logs else "", {"cluster": 2, "size": 512})
        part = disk.read(data_lba + (last["cluster"] - 2) * 8 + last["size"] // 512 - 4, 4)
        check("last log file's end reads as the chip's bytes", part == flash[used - 2048:used],
              repr(part[:32] if part else part))
        whole = files.get("ADFL_ALL.BBL", {"cluster": 2})
        part = disk.read(data_lba + (whole["cluster"] - 2) * 8 + 1, 3)
        check("file of all logs reads as the chip's bytes", part == flash[512:2048], repr(part[:32] if part else part))
        disk.halts.clear()
        block = bytes([0x2A, 0]) + struct.pack(">I", 0) + b"\0" + struct.pack(">H", 1) + b"\0"
        _, status, residue = disk.command(block, 512, to_host=False, data=bytes(512))
        check("a write to the disk fails with both endpoints halted",
              status == 1 and residue == 512 and disk.halts == [0x01, 0x81], f"{status} {residue} {disk.halts}")
        data, status, _ = disk.command(bytes([0x03, 0, 0, 0, 18]), 18)
        check("sense after a write names write protection",
              status == 0 and len(data) == 18 and data[2] == 0x07 and data[12] == 0x27, data.hex())
        _, status, _ = disk.command(bytes([0x28, 0]) + struct.pack(">I", blocks) + b"\0\0\1\0", 512)
        data, _, _ = disk.command(bytes([0x03, 0, 0, 0, 18]), 18)
        check("a read past the disk's end fails as out of range",
              status == 1 and data[2] == 0x05 and data[12] == 0x21, f"{status} {data.hex()}")
        # A wrapper that is not valid halts the in endpoint until a transport reset; a refused command after that
        # reset still gets its status.
        disk.wrapper(bytes([0x00]), 0, to_host=False, signature=0x43425356)
        halt = 0x81 in disk.stalled
        disk.clear_halt(0x81)
        check("a wrapper that is not valid keeps the in endpoint halted",
              halt and 0x81 in disk.stalled and 1 not in disk.waiting, f"{halt} {disk.stalled} {disk.waiting}")
        disk.control(0x21, 0xFF)
        disk.clear_halt(0x81)
        disk.clear_halt(0x01)
        stale, status, _ = disk.command(bytes([0xA8]), 0, to_host=False)
        _, passed, _ = disk.command(bytes([0x00]), 0, to_host=False)
        check("a transport reset leaves no status behind, and commands after it get theirs",
              stale == b"" and status == 1 and passed == 0, f"{stale} {status} {passed}")
        disk.event("U")
        asleep = disk.control(0x81, 0x0A, 0, 0, 1)
        disk.event("W")
        awake = disk.control(0x81, 0x0A, 0, 0, 1)
        _, status, _ = disk.command(bytes([0x00]), 0, to_host=False)
        check("a suspended device refuses an interface request, and a resume puts its disk back in service",
              asleep is None and awake == b"\0" and status == 0, f"{asleep} {awake} {status}")
        sock.close()
        sock = socket.create_connection(("127.0.0.1", DISK_PORT), timeout=5)
        disk = Disk(sock)
        disk.enumerate(9)
        data, status, _ = disk.command(bytes([0x25]), 8)
        check("a second host finds the disk after the first one leaves",
              disk.address == 9 and status == 0 and data == struct.pack(">II", blocks - 1, 512), f"{status} {data}")
        check("mass storage mode runs until a reset", proc.poll() is None, repr(proc.poll()))
    except (OSError, struct.error, IndexError, TypeError) as error:
        check("mass storage mode answers a host", False, repr(error))
    finally:
        stop(proc)
        sock.close()
    # The mode started without a chip and without a time: a disk with its padding alone, dated 2018-01-01 13:00.
    proc, sock = start(image, store, {"ADAFLIGHT_MASS_STORAGE": "0"}, port=DISK_PORT)
    disk = Disk(sock)
    try:
        disk.enumerate(5)
        disk.command(bytes([0x25]), 8)
        _, label, files = disk.directory()
        padding = files.get("PADDING.TXT", {"size": 0, "created": None})
        check("mass storage mode without a chip shows a disk without logs",
              label == b"ADAFLT     " and list(files) == ["PADDING.TXT"] and padding["size"] == 256 * 1024 * 1024
              and padding["created"] == (38 << 9 | 1 << 5 | 1, 13 << 11), f"{label} {files}")
    except (OSError, struct.error, IndexError, TypeError) as error:
        check("mass storage mode without a chip answers a host", False, repr(error))
    finally:
        stop(proc)
        sock.close()
    if built("SD_Card"):
        card_storage_checks(image, store, chip, work)


def card_storage_checks(image, store, chip, work):
    """Mass storage mode with an SD card as the flight log's device: a USB host reads and writes the card's own
    blocks. The stored device is put back to the flash chip at the end."""
    card = os.path.join(work, "msc-card.img")
    sectors = 40960
    fat16_image(card, sectors)

    def store_settings(*lines):
        proc, sock = start(image, store)
        try:
            time.sleep(1.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in lines:
                cli(sock, f"set {line}")
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()

    def write(disk, sector, data):
        block = bytes([0x2A, 0]) + struct.pack(">I", sector) + b"\0" + struct.pack(">H", len(data) // 512) + b"\0"
        _, status, residue = disk.command(block, len(data), to_host=False, data=data)
        return status, residue

    store_settings("blackbox_device = SDCARD")
    try:
        # The MSP reboot is accepted with a card that answers, and answers 0 and stays without one.
        proc, sock = start(image, store, {"ADAFLIGHT_SD_IMAGE": card})
        try:
            time.sleep(2.5)
            ack = msp(sock, 68, bytes([3]))
            try:
                code = proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                code = None
            check("MSP reboot into mass storage mode is accepted with a card", ack == bytes([3, 1]) and code == 3,
                  f"{ack} {code}")
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store, {"ADAFLIGHT_FLASH_IMAGE": chip})
        try:
            time.sleep(2.5)
            ack = msp(sock, 68, bytes([3]))
            check("MSP reboot into mass storage mode without a card answers not ready beside a flash chip",
                  ack == bytes([3, 0]) and proc.poll() is None, f"{ack} {proc.poll()}")
        finally:
            stop(proc)
            sock.close()
        first = bytes((7 * k + 3) % 256 for k in range(512))
        pair = bytes((5 * k + 11) % 256 for k in range(1024))
        # The flight start above may have put a log on the card, and the mode writes only what a host sends, so the
        # card's image is read here.
        with open(card, "rb") as f:
            before = f.read()
        proc, sock = start(image, store, {"ADAFLIGHT_SD_IMAGE": card, "ADAFLIGHT_MASS_STORAGE": "0"}, port=DISK_PORT)
        disk = Disk(sock)
        try:
            disk.enumerate(5)
            data, status, _ = disk.command(bytes([0x12, 0, 0, 0, 36]), 36)
            check("mass storage inquiry names the card",
                  status == 0 and data[8:36] == b"ADAFLT  SD Card         0.01" and data[1] == 0x80, repr(data))
            _, status, _ = disk.command(bytes([0x00]), 0, to_host=False)
            check("mass storage unit over a card is ready", status == 0, repr(status))
            data, status, _ = disk.command(bytes([0x25]), 8)
            check("mass storage capacity is the card's blocks",
                  status == 0 and data == struct.pack(">II", sectors - 1, 512), repr(data))
            data, status, _ = disk.command(bytes([0x1A, 0, 0x3F, 0, 192]), 192)
            check("mass storage mode sense reports a card without write protection",
                  status == 0 and data == bytes(8), repr(data))
            got = disk.read(0, 4)
            check("a card's first blocks read as its image", got == before[:2048] and any(before[:512]),
                  repr(got[:32] if got else got))
            got = disk.read(sectors - 1, 1)
            check("a card's last block reads as its image", got == before[-512:], repr(got[:32] if got else got))
            disk.halts.clear()
            status, residue = write(disk, 30000, first)
            check("a write of one block to a card passes", status == 0 and residue == 0 and disk.halts == [],
                  f"{status} {residue} {disk.halts}")
            status, residue = write(disk, 30001, pair)
            check("a write of two blocks to a card passes", status == 0 and residue == 0 and disk.halts == [],
                  f"{status} {residue} {disk.halts}")
            got = disk.read(30000, 3)
            check("a card's written blocks read back", got == first + pair, repr(got[:32] if got else got))
            _, status, _ = disk.command(bytes([0x28, 0]) + struct.pack(">I", sectors) + b"\0\0\1\0", 512)
            data, _, _ = disk.command(bytes([0x03, 0, 0, 0, 18]), 18)
            check("a read past a card's end fails as out of range",
                  status == 1 and data[2] == 0x05 and data[12] == 0x21, f"{status} {data.hex()}")
            deadline = time.time() + 10
            after = b""
            while time.time() < deadline:
                with open(card, "rb") as f:
                    after = f.read()
                if after[30000 * 512:30003 * 512] == first + pair:
                    break
                time.sleep(0.5)
            check("a card's image has the written blocks and no other change",
                  after[:30000 * 512] == before[:30000 * 512] and after[30000 * 512:30003 * 512] == first + pair
                  and after[30003 * 512:] == before[30003 * 512:], f"{len(after)} {len(before)}")
            check("mass storage mode over a card runs until a reset", proc.poll() is None, repr(proc.poll()))
        except (OSError, struct.error, IndexError, TypeError) as error:
            check("mass storage mode over a card answers a host", False, repr(error))
        finally:
            stop(proc)
            sock.close()
        # The mode started with its card absent: a disk without a medium, and no wait without end.
        proc, sock = start(image, store, {"ADAFLIGHT_MASS_STORAGE": "0"}, port=DISK_PORT)
        disk = Disk(sock)
        try:
            disk.enumerate(5)
            _, status, _ = disk.command(bytes([0x00]), 0, to_host=False)
            sense, _, _ = disk.command(bytes([0x03, 0, 0, 0, 18]), 18)
            check("mass storage mode with its card absent reports no medium",
                  status == 1 and len(sense) == 18 and sense[2] == 0x02 and sense[12] == 0x3A,
                  f"{status} {sense.hex()}")
            _, status, _ = disk.command(bytes([0x25]), 8)
            check("an absent card has no capacity", status == 1, repr(status))
            _, status, _ = disk.command(bytes([0x28, 0, 0, 0, 0, 0, 0, 0, 1, 0]), 512)
            check("a read of an absent card fails", status == 1, repr(status))
            status, _ = write(disk, 0, first)
            check("a write to an absent card fails", status == 1, repr(status))
            check("mass storage mode with its card absent runs until a reset", proc.poll() is None,
                  repr(proc.poll()))
        except (OSError, struct.error, IndexError, TypeError) as error:
            check("mass storage mode with its card absent answers a host", False, repr(error))
        finally:
            stop(proc)
            sock.close()
        # A card that the stored configuration turns off leaves no flight log device, which a save stores, and a
        # card on SDIO is one this image does not serve: the mode ends in a reset for each.
        for lines, name in ((("sdcard_mode = OFF",), "its card turned off"),
                            (("sdcard_mode = SDIO", "blackbox_device = SDCARD"), "a card on SDIO")):
            store_settings(*lines)
            proc, _ = start(image, store, {"ADAFLIGHT_SD_IMAGE": card, "ADAFLIGHT_MASS_STORAGE": "0"}, port=None)
            try:
                try:
                    code = proc.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    code = None
                check(f"mass storage mode with {name} ends in a reset", code == 0, repr(code))
            finally:
                stop(proc)
    finally:
        store_settings("sdcard_mode = SPI", "blackbox_device = SPIFLASH")


def joystick_checks(image, work):
    """The composite USB device: with usb_hid_cdc on and a client on the image's USB port, the image logs a joystick
    report at each receiver update while disarmed, and a board in use as a joystick takes no stick command and
    opens no menu by sticks. The receiver is the MSP one, over a configuration store of its own."""
    store = os.path.join(work, "joystick-eeprom.bin")
    log = os.path.join(work, "joystick-reports.txt")
    channels = [1600, 1400, 1300, 1700, 1100, 1200, 1800, 1900, 2000, 1000, 1504, 1503, 1900, 1100, 1505, 1500]
    for stale in (store, log):
        if os.path.exists(stale):
            os.remove(stale)

    def configure(*lines):
        proc, sock = start(image, store)
        try:
            time.sleep(2.0)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            replies = [cli(sock, line) for line in lines]
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
            return replies
        finally:
            stop(proc)
            sock.close()

    def logged():
        """The image's joystick log: the device kind it started as, then its reports."""
        try:
            with open(log) as f:
                return f.read().split()
        except OSError:
            return []

    def reports():
        return logged()[1:]

    def axis(value):
        """A channel as an axis from -127 to 127, cut to a whole number toward zero."""
        return 254 * (min(max(value, 1000), 2000) - 1000) // 1000 - 127

    def stick_command(sock):
        """Throttle low with yaw left and pitch down for two seconds, which starts a gyro calibration when stick
        commands run. Returns whether the calibrating reason showed among the arming disable flags."""
        payload = struct.pack("<8H", 1500, 1000, 1000, 1000, 1500, 1500, 1500, 1500)
        for k in range(100):
            sock.sendall(msp_frame(200, payload))
            if k % 10 == 9:
                sock.sendall(msp_frame(150))
            time.sleep(0.02)
        data = read_all(sock, 0.3)
        started = False
        i = data.find(b"$M>")
        while 0 <= i and i + 6 <= len(data):
            size, cmd = data[i + 3], data[i + 4]
            body = data[i + 5:i + 5 + size]
            if cmd == 150 and len(body) >= 21 and len(body) >= 21 + body[15]:
                at = 16 + body[15]
                started = started or bool(int.from_bytes(body[at + 1:at + 5], "little") & 0x1000)
            i = data.find(b"$M>", i + 5 + size)
        return started

    def menu_by_sticks(sock):
        """Throttle centred with yaw left and pitch up, then the sticks let go. Returns whether the OSD drew a
        screen and whether it shows a menu after it."""
        rc_stream(sock, [1500, 2000, 1500, 1000, 1500, 1500, 1500, 1500], 25)
        rc_stream(sock, [1500, 1500, 1000, 1500, 1500, 1500, 1500, 1500], 60)
        try:
            with open(store + ".osd.txt") as f:
                screen = f.read()
        except OSError:
            screen = ""
        return screen != "", "-- QUICK --" in screen or "-- MAIN --" in screen

    roll, pitch, throttle, yaw = channels[:4]
    aux = channels[4:]
    expected = bytes([axis(v) & 0xFF for v in (roll,)] + [-axis(pitch) & 0xFF]
                     + [axis(v) & 0xFF for v in (aux[2], yaw, aux[0], throttle, aux[3], aux[1])]
                     + [sum(1 << k for k in range(8) if axis(aux[4 + k]) > 0)]).hex()
    replies = configure("feature RX_MSP", "set battery_meter = NONE", "set osd_displayport_device = MAX7456",
                        "set vcd_video_system = PAL")
    check("joystick checks have the MSP receiver, no voltage meter and an OSD",
          "Enabled RX_MSP" in replies[0] and "battery_meter set to NONE" in replies[1]
          and "osd_displayport_device set to MAX7456" in replies[2] and "vcd_video_system set to PAL" in replies[3],
          repr(replies))
    # The serial port alone: no report, and stick commands run with a client on the port.
    proc, sock = start(image, store, {"ADAFLIGHT_HID_LOG": log})
    try:
        time.sleep(5.0)
        usb = socket.create_connection(("127.0.0.1", VCP_PORT), timeout=1)
        rc_stream(sock, channels, 60)
        started = stick_command(sock)
        usb.close()
        check("usb_hid_cdc off starts the serial USB device", logged()[:1] == ["serial"], repr(logged()[:1]))
        check("a serial USB device sends no joystick report", reports() == [], repr(reports()[:2]))
        check("a serial USB device with a host leaves stick commands on", started)
    finally:
        stop(proc)
        sock.close()
    replies = configure("set usb_hid_cdc = ON")
    check("composite USB device set", "usb_hid_cdc set to ON" in replies[0], repr(replies))
    proc, sock = start(image, store, {"ADAFLIGHT_HID_LOG": log})
    try:
        time.sleep(5.0)
        rc_stream(sock, channels, 30)
        check("usb_hid_cdc on starts the composite USB device", logged()[:1] == ["composite"], repr(logged()[:1]))
        check("a composite USB device sends no report without a host on its port", reports() == [],
              repr(reports()[:2]))
        check("a composite USB device without a host leaves stick commands on", stick_command(sock))
        time.sleep(3.0)
        usb = socket.create_connection(("127.0.0.1", VCP_PORT), timeout=1)
        seen = rc_stream(sock, channels, 60)
        sent = reports()
        check("a composite USB device with a host sends a report at each receiver update",
              len(seen) >= 3 and len(sent) >= 10, f"{len(seen)} {len(sent)}")
        check("its joystick report has the receiver's channels as eight axes, pitch inverted, and eight buttons",
              sent.count(expected) >= 10, f"{sorted(set(sent))[:4]} {expected}")
        check("a board in use as a joystick takes no stick command", not stick_command(sock))
        if built("Menus"):
            check("a board in use as a joystick opens no menu by sticks", menu_by_sticks(sock) == (True, False))
            usb.close()
            time.sleep(1.0)
            check("the stick gesture opens the menu once the USB host left", menu_by_sticks(sock) == (True, True))
        else:
            usb.close()
    finally:
        stop(proc)
        sock.close()


def attitude_rate_checks(image, work):
    """The attitude task's rate: fast while the angle switch has the level mode on, slow with it off. The receiver
    is the MSP one, over a configuration store of its own."""
    store = os.path.join(work, "attitude-rate-eeprom.bin")
    if os.path.exists(store):
        os.remove(store)
    proc, sock = start(image, store)
    try:
        time.sleep(2.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("feature RX_MSP", "aux 0 1 1 1700 2100 0 0")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("attitude rate checks have the MSP receiver and angle mode on AUX2",
          "Enabled RX_MSP" in replies[0] and "aux 0 1 1 1700 2100 0 0" in replies[1], repr(replies))
    for switch, name, low, high in ((1800, "attitude task runs fast with angle mode on", 400, 600),
                                    (1000, "attitude task runs slow with angle mode off", 80, 120)):
        proc, sock = start(image, store)
        try:
            time.sleep(5.0)
            for k in range(4):
                rc_stream(sock, [1500, 1500, 1000, 1500, 1000, switch, 1500, 1500], 50)
            status = msp(sock, 150)
            angle = status is not None and len(status) >= 10 and bool(status[6] & 2)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "tasks", wait=1.5)
            rate = re.search(r"ATTITUDE\)\s+(\d+)", text)
            check(name, rate is not None and low <= int(rate.group(1)) <= high and angle == (switch == 1800),
                  repr((rate and rate.group(0), angle)))
        finally:
            stop(proc)
            sock.close()


def status_led_checks(image, work):
    """The status LEDs in the host's pin log, each lit by a low level. The first is on the board's pin and the
    other two on pins the resource command gives them. A start lights the third until the boot flashes, which
    toggle the first two. After it the first flashes while a reason keeps arming off, is off once arming is allowed and
    on while armed, and the second is on in angle mode. A beep lights the first for its length. The receiver is
    the MSP one, over a store of its own."""
    store = os.path.join(work, "status-led-eeprom.bin")
    log = os.path.join(work, "status-led-pins.txt")
    first, second, third = "B05", "C14", "C15"
    for stale in (store, log):
        if os.path.exists(stale):
            os.remove(stale)

    def changes(pin):
        """The pin's level changes so far, as (milliseconds, level)."""
        try:
            with open(log) as f:
                lines = [line.split() for line in f.read().splitlines()]
        except OSError:
            lines = []
        return [(int(l[0]), int(l[3])) for l in lines if len(l) == 4 and l[1] == "pin" and l[2] == pin]

    def level(pin):
        seen = changes(pin)
        return seen[-1][1] if seen else 1

    def stream(sock, *phases):
        """Raw RC frames at 50 Hz through each phase of channels and a frame count, without a gap, and a status
        request after each tenth frame. Returns the last status reply's armed and angle mode flags, the first
        two LEDs' changes over the second half of the last phase, and their levels at its end."""
        before = (0, 0)
        for channels, count in phases:
            payload = struct.pack(f"<{len(channels)}H", *channels)
            for k in range(count):
                sock.sendall(msp_frame(200, payload))
                if k % 10 == 9:
                    sock.sendall(msp_frame(150))
                if k == count // 2:
                    before = (len(changes(first)), len(changes(second)))
                time.sleep(0.02)
        late = (changes(first)[before[0]:], changes(second)[before[1]:])
        levels = (level(first), level(second))
        data = read_all(sock, 0.3)
        armed = angle = None
        i = data.find(b"$M>")
        while 0 <= i and i + 6 <= len(data):
            size, cmd = data[i + 3], data[i + 4]
            body = data[i + 5:i + 5 + size]
            if cmd == 150 and len(body) >= 10:
                armed, angle = bool(body[6] & 1), bool(body[6] & 2)
            i = data.find(b"$M>", i + 5 + size)
        return armed, angle, late, levels

    proc, sock = start(image, store)
    try:
        time.sleep(2.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("feature RX_MSP", f"resource LED 2 {second}", f"resource LED 3 {third}",
                                                "aux 0 0 0 1700 2100 0 0", "aux 1 1 1 1700 2100 0 0",
                                                "aux 2 13 2 1700 2100 0 0")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("status LED checks have the MSP receiver, pins for the second and third LED, and arm, angle and beeper "
          "switches",
          "Enabled RX_MSP" in replies[0] and f"Resource is set to {second}" in replies[1]
          and f"Resource is set to {third}" in replies[2] and "aux 0 0 0 1700" in replies[3]
          and "aux 1 1 1 1700" in replies[4] and "aux 2 13 2 1700" in replies[5], repr(replies))
    proc, sock = start(image, store,
                       {"ADAFLIGHT_PIN_LOG": log, "ADAFLIGHT_PIN_LOG_PINS": ",".join((first, second, third))})
    try:
        time.sleep(8.0)
        one, two, three = changes(first), changes(second), changes(third)
        check("a start lights the third LED until the boot flashes", [v for _, v in three] == [0, 1], repr(three))
        check("boot flashes toggle the second LED ten times from on and leave it off at their end",
              [v for _, v in two] == [0, 1] * 6 and bool(three) and abs(two[0][0] - three[-1][0]) <= 5
              and 40 <= two[11][0] - two[10][0] <= 70, repr(two))
        gaps = [b[0] - a[0] for a, b in zip(one[:10], one[1:10])]
        check("boot flashes toggle the first LED ten times from off, 50 ms apart",
              [v for _, v in one[:10]] == [0, 1] * 5 and all(40 <= g <= 70 for g in gaps), repr(one[:10]))
        # The start's beeps light that LED too, so the flashes are read once those have ended. A beep that ends
        # as a flash falls due turns the LED over and back within 50 ms, and those two changes are left out.
        kept = []
        for change in one[10:]:
            if kept and change[0] - kept[-1][0] < 50:
                kept.pop()
            else:
                kept.append(change)
        flashes = [b[0] - a[0] for a, b in zip(kept, kept[1:])]
        check("the first LED flashes each 500 ms while a reason keeps arming off",
              len(flashes) >= 4 and all(450 <= g <= 700 for g in flashes[-4:]), repr(flashes))
        # The accelerometer calibrated, which arming on this store waits for, then sticks at rest. A switch goes
        # on inside a stream: one that is on when the link comes back holds arming off.
        rest = [1500, 1500, 1000, 1500, 1000, 1000, 1500, 1500]
        angle_on = [1500, 1500, 1000, 1500, 1000, 1800, 1500, 1500]
        arm_on = [1500, 1500, 1000, 1500, 1800, 1000, 1500, 1500]
        msp(sock, 205)
        stream(sock, (rest, 200))
        armed, angle, late, levels = stream(sock, (rest, 200))
        check("the first LED is off once arming is allowed",
              armed is False and late[0] == [] and levels[0] == 1, repr((armed, late[0], levels)))
        # The beeper switch repeats a short beep, 100 ms on and 100 ms off.
        beeper_on = [1500, 1500, 1000, 1500, 1000, 1000, 1800, 1500]
        armed, angle, late, levels = stream(sock, (rest, 50), (beeper_on, 150))
        gaps = [b[0] - a[0] for a, b in zip(late[0], late[0][1:])]
        check("each beep lights the first LED for its length",
              len(gaps) >= 8 and all(80 <= g <= 140 for g in gaps)
              and all(a[1] != b[1] for a, b in zip(late[0], late[0][1:])), repr(late[0][:12]))
        armed, angle, late, levels = stream(sock, (beeper_on, 25), (rest, 100))
        check("the first LED is off after the beeps", late[0] == [] and levels[0] == 1, repr((late[0], levels)))
        armed, angle, late, levels = stream(sock, (rest, 50), (angle_on, 200))
        check("angle mode lights the second LED and leaves it on",
              angle is True and late[1] == [] and levels[1] == 0, repr((angle, late[1][:4], levels)))
        armed, angle, late, levels = stream(sock, (angle_on, 25), (rest, 100))
        check("the second LED goes off with angle mode", angle is False and levels[1] == 1, repr((angle, levels)))
        armed, angle, late, levels = stream(sock, (rest, 50), (arm_on, 200))
        check("the first LED is on while armed",
              armed is True and late[0] == [] and levels[0] == 0, repr((armed, late[0], levels)))
        armed, angle, late, levels = stream(sock, (arm_on, 25), (rest, 200))
        check("the first LED is off again after a disarm",
              armed is False and late[0] == [] and levels[0] == 1, repr((armed, late[0], levels)))
        # A link that comes back with the arm switch on keeps arming off by that switch alone. The receiver is
        # present, so no receiver loss beep drives the first LED, and its flashes are the arming status's.
        time.sleep(1.5)
        armed, angle, late, levels = stream(sock, (arm_on, 250))
        flashes = [b[0] - a[0] for a, b in zip(late[0], late[0][1:])]
        check("the first LED flashes each 500 ms while the arm switch alone keeps arming off",
              armed is False and len(flashes) >= 3 and all(450 <= g <= 700 for g in flashes),
              repr((armed, late[0])))
    finally:
        stop(proc)
        sock.close()


def boot_beep_checks(image, work):
    """The boot signal's ten beeps in the host's beeper log. With the USB beeper flag off they stay silent while a
    cable is in, by the detect pin or by a host on the port, and sound without one. With that flag on they sound
    with a host on the port."""
    store = os.path.join(work, "boot-beep-eeprom.bin")
    if os.path.exists(store):
        os.remove(store)

    def boot(host, plugged):
        """A start, the detect pin low unless plugged, and a client on the USB port as early as it opens when a
        host is wanted. Returns whether that client got on, and the times of the beeper's on calls in the first
        2.6 s: the boot signal ends by about 2.1 s when the barometer's detection goes through two drivers, and
        the next beeps come about 1.5 s after its end."""
        if os.path.exists(store + ".beeper.txt"):
            os.remove(store + ".beeper.txt")
        proc, _ = start(image, store, None if plugged else {"ADAFLIGHT_USB_UNPLUGGED": "1"}, port=None)
        usb = None
        try:
            deadline = time.time() + 2.0
            while host and usb is None and time.time() < deadline:
                try:
                    usb = socket.create_connection(("127.0.0.1", VCP_PORT), timeout=0.2)
                except OSError:
                    time.sleep(0.01)
            time.sleep(3.0)
            try:
                with open(store + ".beeper.txt") as f:
                    lines = [line.split(",") for line in f.read().split()]
            except OSError:
                lines = []
            return (not host or usb is not None), [int(l[0]) for l in lines if l[1] == "1" and int(l[0]) < 2600]
        finally:
            if usb is not None:
                usb.close()
            stop(proc)

    connected, beeps = boot(host=True, plugged=False)
    check("boot beeps sound with a USB host while the USB beeper flag is on", connected and len(beeps) == 10,
          repr((connected, beeps)))
    proc, sock = start(image, store)
    try:
        time.sleep(2.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        reply = cli(sock, "beeper -ON_USB")
        listed = cli(sock, "beeper")
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("USB beeper flag set off", "Disabled ON_USB" in reply and "Disabled:  ON_USB" in listed,
          repr((reply, listed[-200:])))
    connected, beeps = boot(host=False, plugged=False)
    check("boot beeps sound without a USB cable while the USB beeper flag is off", len(beeps) == 10, repr(beeps))
    connected, beeps = boot(host=False, plugged=True)
    check("boot beeps stay silent with a cable on the detect pin while that flag is off", beeps == [], repr(beeps))
    connected, beeps = boot(host=True, plugged=False)
    check("boot beeps stay silent with a USB host on the port while that flag is off", connected and beeps == [],
          repr((connected, beeps)))


def meter_read_checks(image, work):
    """Meter reads over MSP, over a configuration store of its own: an ESC sensor on UART6 sends 16.10 V as the
    battery's voltage, and a virtual current meter with a 10 A offset reports current on a disarmed board. A voltage
    meters read is the first request after the restart and must list the battery meter, id 10. Current meters reads
    are the only requests after it. One must report the virtual meter's current once the battery is found. A read two
    seconds later must report more consumption."""
    store = os.path.join(work, "meter-reads.bin")
    lines = ("esc_sensor_uart = UART6", "battery_meter = ESC", "current_meter = VIRTUAL", "ibatv_offset = 1000")
    proc, sock = start(image, store)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, "feature ESC_SENSOR")] + [cli(sock, f"set {line}") for line in lines]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("meter read checks have an ESC sensor's voltage and a virtual current meter with an offset",
          all(line.replace(" = ", " set to ") in reply for line, reply in zip(lines, replies[1:])), repr(replies))
    proc, sock = start(image, store)
    esc = ESC()
    esc.start()

    def virtual():
        """Consumption in mAh and current in mA of the virtual meter, id 80, in the current meters reply."""
        reply = msp(sock, 129) or b""
        found = [struct.unpack("<HH", reply[k + 1:k + 5]) for k in range(0, len(reply) - 4, 5) if reply[k] == 80]
        return found[0] if found else None
    try:
        time.sleep(2.5)
        voltages = msp(sock, 128)
        drawing, first = until(virtual, lambda v: v is not None and v[1] == 10000, wait=25.0)
        time.sleep(2.0)
        second = virtual()
    finally:
        esc.stop.set()
        stop(proc)
        sock.close()
    check("a voltage meters read as the first request lists the battery meter", voltages == bytes([10, 0]),
          repr(voltages))
    check("a current meters read reports the virtual meter's 10 A with a battery found", drawing, repr(first))
    check("a later current meters read reports more consumption with no other request between",
          first is not None and second is not None and second[0] >= first[0] + 3, repr((first, second)))


def small_angle_save_checks(image, work):
    """Attitude settings at configuration activation, over a configuration store of its own: the simulator link holds
    the craft rolled 40 degrees, past the default 25 degree small angle, so the angle reason blocks arming. An MSP
    arming configuration write of a 60 degree small angle leaves it until an MSP save, which clears it without a
    restart."""
    store = os.path.join(work, "small-angle-save.bin")
    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
    proc, sock = start(image, store, extra=sim_link)
    sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    done = threading.Event()
    tilt = math.radians(40.0)

    def tilted_feed():
        tick = 0
        while not done.is_set():
            sim.sendto(struct.pack("<18d", tick * 0.01, 0.0, 0.0, 0.0, 0.0, 9.80665 * math.sin(tilt),
                                   -9.80665 * math.cos(tilt), math.cos(tilt / 2), math.sin(tilt / 2), 0.0, 0.0,
                                   0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0), ("127.0.0.1", 9003))
            tick += 1
            time.sleep(0.01)
    threading.Thread(target=tilted_feed, daemon=True).start()
    angle = 1 << 8
    try:
        blocked, before = until(lambda: arming_flags(sock), lambda f: f is not None and f & angle != 0, wait=10.0)
        config = msp(sock, 61)
        written = msp(sock, 62, bytes([config[0], 0, 60, config[3]])) if config and len(config) >= 4 else None
        time.sleep(1.0)
        unsaved = arming_flags(sock)
        msp(sock, 250)
        cleared, after = until(lambda: arming_flags(sock), lambda f: f is not None and f & angle == 0, wait=4.0)
        readback = msp(sock, 61)
    finally:
        done.set()
        stop(proc)
        sock.close()
        sim.close()
    check("a 40 degree roll blocks arming with the angle reason", blocked, repr(before))
    check("an MSP small angle write leaves the angle reason until a save",
          written is not None and unsaved is not None and unsaved & angle != 0, repr((config, written, unsaved)))
    check("an MSP save applies the 60 degree small angle without a restart", cleared, repr(after))
    check("the saved arming configuration reads the 60 degree small angle", readback is not None and len(readback) >= 3
          and readback[2] == 60, repr(readback))


def board_information_field(info, offset, size):
    """Unsigned field of a board information reply, at an offset past its names, signature and MCU type."""
    try:
        i = 8 + 1 + info[8]
        i += 1 + info[i]
        i += 1 + info[i]
        i += 32 + 1 + offset
        return int.from_bytes(info[i:i + size], "little") if len(info) >= i + size else None
    except IndexError:
        return None


def board_problem_checks(image, work):
    """Board information over a configuration store of its own: a fresh accelerometer asks for its calibration and an
    MSP calibration clears that problem, a fresh board reports itself unconfigured until an MSP save, without a
    restart, a motor protocol that drives no motor is a problem, and a simulator's accelerometer counts as
    calibrated."""
    proc, sock = start(image, os.path.join(work, "board-problems.bin"))

    def field(offset, size):
        return board_information_field(msp(sock, 4) or b"", offset, size)

    def problems():
        return field(1 + 2, 4)
    try:
        time.sleep(2.5)
        before = problems()
        check("board information asks for an accelerometer calibration on a fresh configuration", before == 1,
              repr(before))
        msp(sock, 205)
        cleared, after = until(problems, lambda p: p == 0, wait=6.0)
        check("accelerometer calibration over MSP clears that problem", cleared, repr(after))
        state = field(0, 1)
        check("board information reports a fresh board unconfigured", state == 0, repr(state))
        msp(sock, 250)
        saved, state = until(lambda: field(0, 1), lambda s: s == 1, wait=4.0)
        check("board information reports it configured after an MSP save, without a restart", saved, repr(state))
    finally:
        stop(proc)
        sock.close()
    found = []
    for protocol in ("PWM", "DISABLED", "DSHOT300", "PROSHOT1000", None):
        proc, sock = start(image, os.path.join(work, "board-problems.bin"))
        try:
            time.sleep(2.5)
            found.append(problems())
            if protocol is not None:
                sock.sendall(b"#")
                read_all(sock, 0.8)
                reply = cli(sock, "set motor_pwm_protocol = " + protocol)
                check(f"board problem checks have motor protocol {protocol}", f"set to {protocol}" in reply, repr(reply))
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
    check("board information names a motor protocol that drives no motor", found[2] == 2 and found[4] == 2, repr(found))
    check("board information has no problem with PWM and DShot motors", found[1] == 0 and found[3] == 0, repr(found))
    # A simulator's accelerometer counts as calibrated: a fresh configuration lists no such problem, and angle mode on
    # a switch leaves no calibration reason, which the same store gives without the simulator link.
    sim_store = os.path.join(work, "board-problems-sim.bin")
    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
    proc, sock = start(image, sim_store, sim_link)
    try:
        time.sleep(2.5)
        sim_problems = problems()
        check("simulator link's fresh accelerometer asks for no calibration", sim_problems == 0, repr(sim_problems))
        sock.sendall(b"#")
        read_all(sock, 0.8)
        cli(sock, "aux 0 1 0 1700 2100 0 0")
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()

    def angle_reasons(extra):
        proc, sock = start(image, sim_store, extra)
        try:
            time.sleep(5.0)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            return cli(sock, "status", 1.5).split("Arming disable flags:")[-1]
        finally:
            stop(proc)
            sock.close()
    reasons = angle_reasons(sim_link)
    check("angle mode on a switch leaves no accelerometer calibration reason under the simulator link",
          "NO_ACC_CAL" not in reasons, reasons.strip()[:80])
    reasons = angle_reasons(None)
    check("angle mode on a switch asks for an accelerometer calibration without the simulator link",
          "NO_ACC_CAL" in reasons, reasons.strip()[:80])


def pid_disarm_checks(image, work):
    """PID controller disarms over the simulator link, each from a configuration store of its own: a touchdown jerk past
    landing_disarm_threshold with the sticks centred and the throttle low after a takeoff disarms and keeps arming off
    by the switch, and a crash with crash_recovery at DISARM disarms and keeps arming off by the crash reason."""
    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
    rest = [992, 992, 172, 992]

    def flight(name, lines, event):
        store = os.path.join(work, f"pid-disarm-{name}.bin")
        proc, sock = start(image, store, extra=sim_link)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ["set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0", "set runaway_takeoff_prevention = OFF"] + lines:
                cli(sock, line)
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store, extra=sim_link)
        receiver = Receiver()
        receiver.start()
        sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        done = threading.Event()
        feed = {"roll": 0.0, "acc_z": -9.80665}

        def feed_sim():
            tick = 0
            while not done.is_set():
                sim.sendto(struct.pack("<18d", tick * 0.01, feed["roll"], 0.0, 0.0, 0.0, 0.0, feed["acc_z"], 1.0, 0.0,
                                       0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0), ("127.0.0.1", 9003))
                tick += 1
                time.sleep(0.01)

        def armed_and_reasons():
            status = msp(sock, 150)
            if status is None or len(status) < 21 + status[15]:
                return None, 0
            at = 16 + status[15]
            return status[6] & 1, int.from_bytes(status[at + 1:at + 5], "little")
        threading.Thread(target=feed_sim, daemon=True).start()
        try:
            time.sleep(8.0)
            arming_free(sock)
            receiver.channels = rest + [1811] + [992] * 11
            time.sleep(1.0)
            _, before = until(armed_and_reasons, lambda v: v[0] == 1, wait=8.0)
            event(receiver, feed)
            time.sleep(0.5)
            return before, armed_and_reasons()
        finally:
            done.set()
            receiver.stop.set()
            stop(proc)
            sock.close()
            sim.close()

    def touchdown(receiver, feed):
        receiver.channels = [992, 992, 992, 992, 1811] + [992] * 11
        time.sleep(1.0)
        receiver.channels = rest + [1811] + [992] * 11
        time.sleep(1.0)
        feed["acc_z"] = -70.0
        time.sleep(0.05)
        feed["acc_z"] = -9.80665

    def crash(receiver, feed):
        receiver.channels = [992, 992, 992, 992, 1811] + [992] * 11
        time.sleep(1.0)
        feed["roll"] = 10.0
        time.sleep(0.3)
        feed["roll"] = 0.0
    before, after = flight("landing", ["set landing_disarm_threshold = 10"], touchdown)
    check("craft arms before its touchdown", before[0] == 1, repr(before))
    check("touchdown jerk disarms and keeps arming off by the switch", after[0] == 0 and after[1] & (1 << 29) != 0,
          repr((after[0], hex(after[1]))))
    before, after = flight("crash", ["set crash_recovery = DISARM"], crash)
    check("craft arms before its crash", before[0] == 1, repr(before))
    check("crash with crash recovery at DISARM disarms and keeps arming off by the crash reason",
          after[0] == 0 and after[1] & (1 << 6) != 0, repr((after[0], hex(after[1]))))


def beep_request_checks(image, work):
    """Beeps asked for outside the beeper's own task, over the simulator link and a configuration store of its own. The
    flight log's erase box beeps twice as the erase of a NAND chip begins and twice as it ends. A craft armed in crash
    flip has its arming tone first, with the crash flip tone asked for in the same pass. A crash with crash_recovery at
    BEEP sounds the beeper until its recovery ends, once the craft is level again, with that craft still armed.

    A PID profile selected by sticks, over MSP or on the command line beeps as often as its number. On the command
    line, play_sound sounds an arming tone and flash_erase beeps twice."""
    if not contains("Flash_Chip"):
        return
    store, chip = os.path.join(work, "beep-requests.bin"), os.path.join(work, "beep-requests-nand.img")
    with open(chip, "wb") as f:
        for _ in range(128):
            f.write(b"\xff" * (1024 * 1024))
        f.seek(0)
        f.write(b"\x55" * 65536)
    extra = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1", "ADAFLIGHT_FLASH_IMAGE": chip}
    proc, sock = start(image, store, extra)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0",
                                                "aux 1 35 1 1700 2100 0 0", "aux 2 31 2 1700 2100 0 0",
                                                "set runaway_takeoff_prevention = OFF",
                                                "set blackbox_device = SPIFLASH", "set crash_recovery = BEEP",
                                                "beeper -ALL", "beeper ON_USB", "beeper ARMING", "beeper CRASHFLIP",
                                                "beeper BLACKBOX_ERASE", "beeper MULTI_BEEPS")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("beep request checks have crash flip and erase boxes, a flash chip's log and a crash recovery that beeps",
          "aux 1 35 1 1700 2100 0 0" in replies[2] and "aux 2 31 2 1700 2100 0 0" in replies[3]
          and "blackbox_device set to SPIFLASH" in replies[5] and "crash_recovery set to BEEP" in replies[6],
          repr(replies))

    def beeps():
        """The beeper's times on and off in milliseconds, in pairs, the last pair without its end while it is on."""
        try:
            with open(store + ".beeper.txt") as f:
                times = [int(line.split(",")[0]) for line in f.read().split()]
        except (OSError, ValueError):
            return []
        return [tuple(times[n:n + 2]) for n in range(0, len(times), 2)]

    def lengths(pairs):
        return [pair[1] - pair[0] for pair in pairs if len(pair) == 2]

    if os.path.exists(store + ".beeper.txt"):
        os.remove(store + ".beeper.txt")
    proc, sock = start(image, store, extra)
    receiver = Receiver()
    receiver.channels = [992, 992, 172, 992, 172, 172, 172] + [992] * 9
    receiver.start()
    sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    done = threading.Event()
    feed = {"roll": 0.0}

    def feed_sim():
        tick = 0
        while not done.is_set():
            sim.sendto(struct.pack("<18d", tick * 0.01, feed["roll"], 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0,
                                   0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0), ("127.0.0.1", 9003))
            tick += 1
            time.sleep(0.01)
    threading.Thread(target=feed_sim, daemon=True).start()
    try:
        time.sleep(8.0)
        arming_free(sock)
        quiet = len(beeps())
        receiver.channels[6] = 1811
        until(lambda: len(beeps()), lambda n: n >= quiet + 4, wait=60.0)
        time.sleep(0.5)
        erase = beeps()[quiet:]
        with open(chip, "rb") as f:
            empty = f.read(65536) == b"\xff" * 65536
        receiver.channels[6] = 172
        time.sleep(1.0)
        quiet = len(beeps())
        receiver.channels[5] = 1811
        time.sleep(0.5)
        receiver.channels[4] = 1811
        flipped, _ = arm_flag(sock)
        until(lambda: len(beeps()), lambda n: n >= quiet + 3, wait=4.0)
        flip = beeps()[quiet:]
        receiver.channels[4:6] = [172, 172]
        time.sleep(2.0)
        arming_free(sock)
        receiver.channels[4] = 1811
        armed, _ = arm_flag(sock)
        receiver.channels[2] = 992
        time.sleep(1.5)
        quiet = beeps()
        feed["roll"] = 10.0
        time.sleep(0.3)
        feed["roll"] = 0.0
        time.sleep(1.0)
        tilted = beeps()[len(quiet):]
        feed["roll"] = -10.0
        time.sleep(0.3)
        feed["roll"] = 0.0
        time.sleep(3.0)
        crash = beeps()[len(quiet):]
        still, status = arm_flag(sock, wait=1.0)
        receiver.channels[2:5] = [172, 992, 172]
        time.sleep(2.0)
        quiet = len(beeps())
        receiver.channels[0:4] = [1811, 992, 172, 172]
        time.sleep(1.5)
        receiver.channels[0:4] = [992, 992, 172, 992]
        time.sleep(0.5)
        by_sticks = len(lengths(beeps()[quiet:]))
        quiet = len(beeps())
        msp(sock, 210, bytes([2]))
        time.sleep(1.5)
        by_message = len(lengths(beeps()[quiet:]))
        sock.sendall(b"#")
        read_all(sock, 0.8)
        quiet = len(beeps())
        cli(sock, "profile 1", wait=1.5)
        by_command = len(lengths(beeps()[quiet:]))
        quiet = len(beeps())
        played = cli(sock, "play_sound 4", wait=1.5)
        sound = lengths(beeps()[quiet:])
    finally:
        done.set()
        receiver.stop.set()
        stop(proc)
        sock.close()
        sim.close()
    with open(chip, "wb") as f:
        f.write(b"\x55" * 65536 + b"\xff" * (16 * 1024 * 1024 - 65536))
    proc, sock = start(image, store, {"ADAFLIGHT_FLASH_IMAGE": chip})
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        quiet = len(beeps())
        reply = cli(sock, "flash_erase", wait=2.0)
        until(lambda: lengths(beeps()[quiet:]), lambda n: len(n) >= 2)
        time.sleep(1.0)
        erase_command = lengths(beeps()[quiet:])
    finally:
        stop(proc)
        sock.close()
    with open(chip, "rb") as f:
        blank = f.read(65536) == b"\xff" * 65536
    check("the erase box empties a NAND chip and beeps twice as its erase begins and twice as it ends",
          empty and len(lengths(erase)) == 4 and erase[2][0] - erase[1][1] >= 200, repr((empty, erase)))
    check("a craft armed in crash flip has its arming tone before the crash flip tone",
          flipped and len(lengths(flip)) >= 3 and lengths(flip)[0] >= 260 and lengths(flip)[1] <= 100
          and 150 <= lengths(flip)[2] <= 250, repr((flipped, lengths(flip))))
    check("a crash with crash_recovery at BEEP sounds the beeper while the craft is tilted", armed and len(tilted) == 1
          and len(tilted[0]) == 1, repr((armed, tilted)))
    check("PID profile three by sticks and over MSP beeps three times, and profile two on the command line twice",
          (by_sticks, by_message, by_command) == (3, 3, 2), repr((by_sticks, by_message, by_command)))
    check("play_sound sounds the arming tone", "ARMING" in played and len(sound) == 2 and sound[0] >= 260
          and sound[1] <= 100, repr((played, sound)))
    check("flash_erase empties a NOR chip and beeps twice", blank and "Done." in reply and len(erase_command) == 2,
          repr((blank, reply[-200:], erase_command)))
    check("the beeper is off again once the craft is level, still armed",
          still and bool(crash) and len(crash[-1]) == 2, repr((crash, status[:8] if status else status)))


def acro_trainer_checks(image, work):
    """Acro trainer over the simulator link, over a configuration store of its own: armed in acro with the acro trainer
    debug values and roll stick right, the trainer writes nothing with its box on AUX2 off, passes the roll setpoint
    through once the box is on and the craft is still, and turns that setpoint back once a roll rate carries the
    angle past its limit toward the stick."""
    store = os.path.join(work, "acro-trainer.bin")
    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
    proc, sock = start(image, store, extra=sim_link)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0",
                                                "aux 1 47 1 1700 2100 0 0", "set runaway_takeoff_prevention = OFF",
                                                "set debug_mode = ACRO_TRAINER")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("acro trainer checks have the trainer's box on AUX2 and its debug values",
          "aux 1 47 1 1700 2100 0 0" in replies[2] and "debug_mode set to ACRO_TRAINER" in replies[4], repr(replies))
    proc, sock = start(image, store, extra=sim_link)
    receiver = Receiver()
    receiver.start()
    sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    done = threading.Event()
    feed = {"roll": 0.0}

    def trainer_feed():
        tick = 0
        while not done.is_set():
            sim.sendto(struct.pack("<18d", tick * 0.01, feed["roll"], 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0,
                                   0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0), ("127.0.0.1", 9003))
            tick += 1
            time.sleep(0.01)
    threading.Thread(target=trainer_feed, daemon=True).start()
    try:
        time.sleep(8.0)
        arming_free(sock)
        receiver.channels = [992, 992, 172, 992, 1811, 172] + [992] * 10
        time.sleep(1.0)
        armed, status = arm_flag(sock)
        receiver.channels[0] = 1400
        time.sleep(1.0)
        idle = debug_values(sock)
        receiver.channels[5] = 1811
        passed, still = until(lambda: debug_values(sock), lambda d: len(d) == 8 and d[2] > 50, wait=3.0)
        feed["roll"] = 10.0
        limited, turned = until(lambda: debug_values(sock), lambda d: len(d) == 8 and d[1] == 1 and d[2] < 0, wait=3.0)
    finally:
        done.set()
        receiver.stop.set()
        stop(proc)
        sock.close()
        sim.close()
    check("craft arms in acro with the acro trainer's box off", armed, repr(status))
    check("acro trainer writes no debug values with its box off", idle == [0] * 8, repr(idle))
    check("acro trainer passes the roll setpoint through while the craft is still", passed, repr(still))
    check("acro trainer turns the roll setpoint back once the angle passes its limit toward the stick", limited,
          repr(turned))


def horizon_stick_checks(image, work):
    """Stick deflection in horizon mode over the simulator link, over a configuration store of its own: a craft that
    leans 40 degrees is armed in horizon mode with RC smoothing at 1 Hz. While its pitch stick swings from end to end
    the smoothed deflection stays near zero, so roll goes on levelling. Roll stops levelling once that stick stays at
    one end. An iterm relax debug value shows the roll setpoint."""
    store = os.path.join(work, "horizon-stick.bin")
    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
    proc, sock = start(image, store, extra=sim_link)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0",
                                                "aux 1 2 1 1700 2100 0 0", "set runaway_takeoff_prevention = OFF",
                                                "set small_angle = 180", "set rc_smoothing_setpoint_cutoff = 1",
                                                "set debug_mode = ITERM_RELAX")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("horizon stick checks have horizon mode on AUX2 and a 1 Hz setpoint cutoff",
          "aux 1 2 1 1700 2100 0 0" in replies[2] and "set to 1" in replies[5]
          and "debug_mode set to ITERM_RELAX" in replies[6], repr(replies))
    proc, sock = start(image, store, extra=sim_link)
    receiver = Receiver()
    receiver.start()
    sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    done = threading.Event()
    swinging = threading.Event()
    lean = math.radians(40.0)

    def leaning_feed():
        tick = 0
        while not done.is_set():
            if swinging.is_set() and tick % 4 == 0:
                receiver.channels[1] = 172 if tick % 8 else 1811
            sim.sendto(struct.pack("<18d", tick * 0.01, 0.0, 0.0, 0.0, 0.0, 9.80665 * math.sin(lean),
                                   -9.80665 * math.cos(lean), math.cos(lean / 2), math.sin(lean / 2), 0.0, 0.0,
                                   0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0), ("127.0.0.1", 9003))
            tick += 1
            time.sleep(0.01)
    threading.Thread(target=leaning_feed, daemon=True).start()
    try:
        time.sleep(8.0)
        arming_free(sock)
        receiver.channels = [992, 992, 172, 992, 1811, 1811] + [992] * 10
        time.sleep(1.0)
        armed, status = arm_flag(sock)
        swinging.set()
        time.sleep(1.5)
        levels, swung = until(lambda: debug_values(sock), lambda d: len(d) == 8 and abs(d[2]) > 60, wait=4.0)
        swinging.clear()
        time.sleep(0.1)
        receiver.channels[1] = 1811
        time.sleep(1.0)
        stops, kept = until(lambda: debug_values(sock), lambda d: len(d) == 8 and abs(d[2]) < 10, wait=3.0)
    finally:
        done.set()
        receiver.stop.set()
        stop(proc)
        sock.close()
        sim.close()
    check("a leaning craft arms in horizon mode", armed, repr(status))
    check("horizon mode levels roll while a smoothed pitch stick swings from end to end", levels, repr(swung))
    check("horizon mode stops levelling roll once its pitch stick stays at one end", stops, repr(kept))


def camera_angle_checks(image, work):
    """FPV camera angle mix over the simulator link, over a configuration store of its own: a level craft is armed
    with fpv_mix_degrees at 30 and its yaw stick at one end. Roll's setpoint stays at zero with the FPV ANGLE MIX box
    off. With that box on it is half of yaw's full rate of 670 degrees per second, sine of 30 degrees being one half.
    With headfree mode on beside that box it is zero again. An iterm relax debug value shows the roll setpoint."""
    store = os.path.join(work, "camera-angle.bin")
    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
    proc, sock = start(image, store, extra=sim_link)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0",
                                                "aux 1 30 1 1700 2100 0 0", "aux 2 6 2 1700 2100 0 0",
                                                "set runaway_takeoff_prevention = OFF",
                                                "set fpv_mix_degrees = 30", "set debug_mode = ITERM_RELAX")]
        rate = cli(sock, "get yaw_srate")
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("camera angle checks have FPV ANGLE MIX and headfree boxes, a 30 degree camera and a 670 degree yaw rate",
          "aux 1 30 1 1700 2100 0 0" in replies[2] and "aux 2 6 2 1700 2100 0 0" in replies[3]
          and "fpv_mix_degrees set to 30" in replies[5] and "debug_mode set to ITERM_RELAX" in replies[6]
          and "yaw_srate = 67" in rate, repr((replies, rate)))
    proc, sock = start(image, store, extra=sim_link)
    receiver = Receiver()
    receiver.start()
    sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    done = threading.Event()

    def level_feed():
        tick = 0
        while not done.is_set():
            sim.sendto(struct.pack("<18d", tick * 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0, 0.0,
                                   0.0, 0.0, 0.0, 0.0, 0.0, 0.0), ("127.0.0.1", 9003))
            tick += 1
            time.sleep(0.01)

    def roll_setpoint(ok):
        return until(lambda: debug_values(sock), lambda d: len(d) == 8 and ok(abs(d[2])), wait=4.0)
    threading.Thread(target=level_feed, daemon=True).start()
    try:
        time.sleep(8.0)
        arming_free(sock)
        receiver.channels = [992, 992, 172, 992, 1811, 172, 172] + [992] * 9
        time.sleep(1.0)
        armed, status = arm_flag(sock)
        receiver.channels[3] = 1811
        time.sleep(1.5)
        alone, before = roll_setpoint(lambda roll: roll < 10)
        receiver.channels[5] = 1811
        time.sleep(1.0)
        mixed, during = roll_setpoint(lambda roll: 320 <= roll <= 350)
        receiver.channels[6] = 1811
        time.sleep(1.0)
        headfree, held = roll_setpoint(lambda roll: roll < 10)
        receiver.channels[6] = 172
        time.sleep(1.0)
        again, resumed = roll_setpoint(lambda roll: 320 <= roll <= 350)
        receiver.channels[5] = 172
        time.sleep(1.0)
        back, after = roll_setpoint(lambda roll: roll < 10)
    finally:
        done.set()
        receiver.stop.set()
        stop(proc)
        sock.close()
        sim.close()
    check("a level craft arms with its camera angle mix box off", armed, repr(status))
    check("yaw stick at one end leaves roll's setpoint at zero with the FPV ANGLE MIX box off", alone, repr(before))
    check("yaw stick at one end gives roll half of yaw's full rate with the box on and a 30 degree camera", mixed,
          repr(during))
    check("roll's setpoint is zero with headfree mode on beside the FPV ANGLE MIX box", headfree, repr(held))
    check("roll has half of yaw's full rate again once headfree mode is off", again, repr(resumed))
    check("roll's setpoint is zero again once the FPV ANGLE MIX box is off", back, repr(after))


def chirp_checks(image, work):
    """Chirp excitation over the simulator link, over a configuration store of its own: armed in acro with the chirp
    debug values, its box on AUX2 off names no axis, on it sweeps roll with a rising frequency and an excitation, and
    off and on again it takes pitch."""
    store = os.path.join(work, "chirp.bin")
    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
    proc, sock = start(image, store, extra=sim_link)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0",
                                                "aux 1 55 1 1700 2100 0 0", "set runaway_takeoff_prevention = OFF",
                                                "set debug_mode = CHIRP")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("chirp checks have the chirp's box on AUX2 and its debug values",
          "aux 1 55 1 1700 2100 0 0" in replies[2] and "debug_mode set to CHIRP" in replies[4], repr(replies))
    proc, sock = start(image, store, extra=sim_link)
    receiver = Receiver()
    receiver.start()
    sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    done = threading.Event()

    def chirp_feed():
        tick = 0
        while not done.is_set():
            sim.sendto(struct.pack("<18d", tick * 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0,
                                   0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0), ("127.0.0.1", 9003))
            tick += 1
            time.sleep(0.01)
    threading.Thread(target=chirp_feed, daemon=True).start()
    try:
        time.sleep(8.0)
        arming_free(sock)
        receiver.channels = [992, 992, 172, 992, 1811, 172] + [992] * 10
        time.sleep(1.0)
        armed, status = arm_flag(sock)
        idle = debug_values(sock)
        receiver.channels[5] = 1811
        swept, early = until(lambda: debug_values(sock), lambda d: len(d) == 8 and d[1] == 0 and d[2] > 0, wait=3.0)
        time.sleep(2.0)
        later = debug_values(sock)
        receiver.channels[5] = 172
        time.sleep(0.5)
        receiver.channels[5] = 1811
        moved, pitch = until(lambda: debug_values(sock), lambda d: len(d) == 8 and d[1] == 1, wait=3.0)
    finally:
        done.set()
        receiver.stop.set()
        stop(proc)
        sock.close()
        sim.close()
    check("craft arms in acro with the chirp's box off", armed, repr(status))
    check("chirp names no axis with its box off", len(idle) == 8 and idle[1] == -1, repr(idle))
    check("chirp sweeps roll with a rising frequency once its box is on",
          swept and len(later) == 8 and later[1] == 0 and later[2] > early[2], repr((early, later)))
    check("chirp takes pitch once its box goes off and on again", moved, repr(pitch))


class RateFeed(threading.Thread):
    """A craft's sensors over the simulator link at 100 Hz: its roll and yaw rates in rad/s, its heading in degrees to
    the right, its pitch in degrees with the nose down, its speed north in m/s and its place as longitude, latitude and
    altitude."""

    def __init__(self):
        super().__init__(daemon=True)
        self.roll = self.yaw = self.heading = self.pitch = self.north = 0.0
        self.place = (0.0, 0.0, 0.0)
        self.stop = threading.Event()

    def run(self):
        tick = 0
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sim:
            while not self.stop.is_set():
                half, tilt = math.radians(self.heading) / 2.0, math.radians(self.pitch)
                sim.sendto(struct.pack("<18d", tick * 0.01, self.roll, 0.0, self.yaw, 9.80665 * math.sin(tilt), 0.0,
                                       -9.80665 * math.cos(tilt), math.cos(half), 0.0, 0.0, math.sin(half),
                                       0.0, self.north, 0.0, *self.place, 0.0), ("127.0.0.1", 9003))
                tick += 1
                time.sleep(0.01)


def motor_values(sock):
    """The four motor values of the MSP motor reply, zeros without one."""
    reply = msp(sock, 104)
    return [int.from_bytes(reply[i:i + 2], "little") for i in range(0, 8, 2)] if reply and len(reply) >= 8 else [0] * 4


def roll_correction(sock):
    """How far the motor values turn a quad about its roll axis, in microseconds."""
    rear_right, front_right, rear_left, front_left = motor_values(sock)
    return abs(rear_left + front_left - rear_right - front_right) // 2


def roll_corrections(sock, seconds):
    """The least and the largest roll correction over that time."""
    end = time.time() + seconds
    seen = [roll_correction(sock)]
    while time.time() < end:
        seen.append(roll_correction(sock))
    return min(seen), max(seen)


def single_frame_checks(image, work):
    """Sticks of the current receiver frame, over a configuration store of its own. One frame raises throttle on an armed
    craft, and no frame follows it. In one of up to five tries, the runaway takeoff check has to count stable flight
    within 140 ms of that frame. A signal counts as lost after 150 ms, and a board reads its sticks again then."""
    store = os.path.join(work, "single-frame.bin")
    lines = ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0", "set debug_mode = RUNAWAY_TAKEOFF",
             "set runaway_takeoff_deactivate_delay = 1000")
    proc, sock = start(image, store)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in lines]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("single frame checks have their settings",
          all((line[4:].replace(" = ", " set to ") if line.startswith("set ") else line) in reply
              for line, reply in zip(lines, replies)), repr(replies))
    proc, sock = start(image, store)
    receiver = Receiver()

    def stable():
        """Whether the runaway takeoff check counts stable flight, by one quick read of its debug value."""
        sock.sendall(msp_frame(254))
        data, end = b"", time.time() + 0.1
        while time.time() < end:
            try:
                data += sock.recv(4096)
            except socket.timeout:
                continue
            found, values = whole_reply(data, 254)
            if found:
                return bool(values) and int.from_bytes(values[4:6], "little") == 1
        return False

    receiver.start()
    try:
        free, reasons = arming_free(sock)
        receiver.channels[4] = 1811
        armed, _ = arm_flag(sock)
        rest = stable()
        sock.settimeout(0.01)
        delays = []
        while armed and len(delays) < 5 and not any(d < 0.14 for d in delays):
            receiver.left = 0
            time.sleep(0.04)
            receiver.channels[2] = 1000
            receiver.left = 1
            began = time.time()
            while not stable() and time.time() < began + 0.4:
                pass
            delays.append(round(time.time() - receiver.sent, 3))
            receiver.channels[2] = 172
            receiver.left = None
            time.sleep(0.5)
        check("one receiver frame's throttle counts in that frame's runaway takeoff check",
              armed and not rest and bool(delays) and min(delays) < 0.14, repr((free, reasons, armed, rest, delays)))
    finally:
        receiver.stop.set()
        stop(proc)
        sock.close()


class FlightLog(threading.Thread):
    """Reader of the flight log on UART6's port."""

    def __init__(self):
        super().__init__(daemon=True)
        self.stop = threading.Event()
        self.data = b""

    def run(self):
        sock = None
        while sock is None and not self.stop.is_set():
            try:
                sock = socket.create_connection(("127.0.0.1", LOG_PORT), timeout=1)
                sock.settimeout(0.2)
            except OSError:
                time.sleep(0.05)
        while sock is not None and not self.stop.is_set():
            try:
                part = sock.recv(65536)
            except socket.timeout:
                continue
            except OSError:
                break
            if not part:
                break
            self.data += part
        if sock is not None:
            sock.close()

    def adjustments(self, function, value):
        """Number of logged events with this function and value. The value is a signed variable byte number."""
        code, number = 2 * value, b""
        while code > 127:
            number += bytes([code & 127 | 128])
            code >>= 7
        return self.data.count(b"E" + bytes([13, function]) + number + bytes([code]))


def settings_in_flight_checks(image, work):
    """Settings that change on an armed craft, over the simulator link and a configuration store of its own. A rate
    profile selected over MSP and an adjustment on AUX3 bring their throttle curves. A steady roll rate builds up an
    integral correction, which an adjustment step on AUX2 and MSP writes of PID gains, advanced PID settings and filters
    keep. The filter write moves the gyro's dynamic lowpass at a steady throttle.

    Yaw spin recovery leaves roll alone from 870 degrees per second of yaw, 200 past the maximum rate. An adjustment on
    AUX4 lowers that. A flight log on UART6 has an event for each of these adjustments."""
    store = os.path.join(work, "settings-in-flight.bin")
    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
    proc, sock = start(image, store, extra=sim_link)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0",
                                                "adjrange 0 0 1 900 2100 1 1 0 0", "set runaway_takeoff_prevention = OFF",
                                                "rateprofile 1", "set thr_expo = 100", "rateprofile 0",
                                                "adjrange 1 0 2 900 2100 3 2 50 50",
                                                "adjrange 2 0 3 900 2100 5 3 47 20", "set debug_mode = DYN_LPF",
                                                "set blackbox_device = SERIAL", "set blackbox_uart = UART6")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("settings in flight have adjustments on three switches and a second throttle curve",
          "adjrange 0 0 1 900 2100 1 1 0 0" in replies[2] and "thr_expo set to 100" in replies[5]
          and "adjrange 1 0 2 900 2100 3 2 50 50" in replies[7] and "adjrange 2 0 3 900 2100 5 3 47 20" in replies[8]
          and "debug_mode set to DYN_LPF" in replies[9], repr(replies))
    proc, sock = start(image, store, extra=sim_link)
    receiver = Receiver()
    receiver.channels[6:8] = [172, 1811]
    receiver.start()
    feed = RateFeed()
    feed.start()
    log = FlightLog()
    log.start()

    def spinning():
        """Whether five readings in a row leave roll alone while yaw steers."""
        seen = [motor_values(sock) for _ in range(5)]
        return all(abs(m[0] + m[1] - m[2] - m[3]) < 80 and max(m) - min(m) > 400 for m in seen), seen
    try:
        time.sleep(8.0)
        arming_free(sock)
        receiver.channels[4] = 1811
        time.sleep(1.0)
        armed, status = arm_flag(sock)
        receiver.channels[2] = 580
        time.sleep(1.0)
        first = motor_values(sock)
        msp(sock, 210, bytes([0x80 | 1]))
        time.sleep(1.0)
        second = motor_values(sock)
        msp(sock, 210, bytes([0x80]))
        time.sleep(1.0)
        back = motor_values(sock)
        receiver.channels[6] = 1811
        time.sleep(1.0)
        curved = motor_values(sock)
        receiver.channels[6] = 172
        time.sleep(1.0)
        flat = motor_values(sock)
        receiver.channels[2] = 992
        feed.roll = 0.2
        time.sleep(3.0)
        built, _ = roll_corrections(sock, 0.3)
        rate = msp(sock, 111)
        receiver.channels[5] = 1811
        stepped, _ = roll_corrections(sock, 1.2)
        receiver.channels[5] = 992
        new_rate = msp(sock, 111)
        ack = msp(sock, 202, msp(sock, 112))
        written, _ = roll_corrections(sock, 1.0)
        advanced_ack = msp(sock, 95, msp(sock, 94))
        advanced, _ = roll_corrections(sock, 1.0)
        wide = debug_values(sock)
        filters = msp(sock, 92)
        filter_ack = msp(sock, 93, filters[:31] + (300).to_bytes(2, "little") + filters[33:])
        filtered, _ = roll_corrections(sock, 1.0)
        narrow = debug_values(sock)
        feed.yaw = 14.8
        time.sleep(0.5)
        turning, _ = roll_corrections(sock, 0.3)
        feed.yaw = 15.7
        time.sleep(0.5)
        spun = spinning()
        feed.yaw = 10.5
        ended, after = until(lambda: roll_correction(sock), lambda part: part > 100, wait=6.0)
        receiver.channels[7] = 172
        slowed = until(spinning, lambda seen: seen[0], wait=4.0)
        feed.yaw = 0.0
        settled, last = until(lambda: roll_correction(sock), lambda part: part > 0.8 * built, wait=6.0)
        time.sleep(0.5)
    finally:
        log.stop.set()
        feed.stop.set()
        receiver.stop.set()
        stop(proc)
        sock.close()
    check("craft arms for its settings in flight", armed, repr(status))
    check("rate profile selected over MSP in flight brings its throttle curve",
          sum(second) - sum(first) > 300 and abs(sum(back) - sum(first)) < 100, repr((first, second, back)))
    check("throttle expo adjustment in flight brings its throttle curve",
          sum(curved) - sum(back) > 300 and abs(sum(flat) - sum(back)) < 100, repr((back, curved, flat)))
    check("steady roll rate builds up a motor correction", built > 150, repr(built))
    check("adjustment step in flight keeps the motor correction",
          rate is not None and new_rate is not None and new_rate[0] > rate[0] and stepped > 0.8 * built,
          repr((rate and rate[0], new_rate and new_rate[0], built, stepped)))
    check("PID write in flight keeps the motor correction", ack == b"" and written > 0.8 * built, repr((ack, built, written)))
    check("advanced PID write in flight keeps the motor correction",
          advanced_ack == b"" and advanced > 0.8 * built, repr((advanced_ack, built, advanced)))
    check("filter write in flight keeps the motor correction",
          filter_ack == b"" and filtered > 0.8 * built, repr((filter_ack, built, filtered)))
    check("filter write in flight moves the dynamic lowpass to its new range at a steady throttle",
          len(wide) == 8 and len(narrow) == 8 and wide[2] > 350 and 250 <= narrow[2] <= 300, repr((wide, narrow)))
    check("yaw rate of 848 degrees per second keeps the roll correction", turning > 100, repr((built, turning)))
    check("yaw rate of 900 degrees per second starts yaw spin recovery, which leaves roll alone", spun[0],
          repr(spun[1]))
    check("yaw spin recovery ends at 602 degrees per second", ended, repr((built, after)))
    check("yaw rate adjustment in flight starts yaw spin recovery at 602 degrees per second", slowed[0],
          repr(slowed[1][1]))
    check("yaw spin recovery ends with the spin", settled, repr((built, last)))
    if contains("Blackbox"):
        events = [log.adjustments(function, value) for function, value in
                  ((3, 100), (3, 0), (1, new_rate[0] if new_rate else 0), (5, 26))]
        check("flight log has one event for each throttle expo and yaw rate that a dial sets and for a rate step",
              events == [1, 1, 1, 1], repr((len(log.data), events)))


def rescue_settings_checks(image, work):
    """Rescue and hold settings written over MSP, over the simulator link with a virtual GPS and a store of its own. A
    lower satellite minimum lets a craft with a rescue switch arm. That minimum is stored for a second start, which
    flies in altitude hold at a constant altitude, where a deadband of zero turns stick control off. The motors rise
    after a higher hover throttle is written, and return once the first value is back."""
    store = os.path.join(work, "rescue-settings.bin")
    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
    proc, sock = start(image, store, extra=sim_link)
    lines = ("feature GPS", "set gps_provider = VIRTUAL", "set gps_rescue_min_sats = 50", "set rx_uart = UART3",
             "set ap_hover_throttle = 1300", "set alt_hold_deadband = 0", "set runaway_takeoff_prevention = OFF",
             "aux 0 0 0 1700 2100 0 0", "aux 1 3 1 1700 2100 0 0", "aux 2 46 2 1700 2100 0 0")
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in lines]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("rescue settings checks have a satellite minimum of 50 and a hover throttle of 1300",
          "gps_rescue_min_sats set to 50" in replies[2] and "ap_hover_throttle set to 1300" in replies[4]
          and "alt_hold_deadband set to 0" in replies[5], repr(replies))
    feed = RateFeed()
    feed.place = (-105.25, 40.0, 1600.0)
    receiver = Receiver()
    receiver.channels[6] = 172
    proc, sock = start(image, store, extra=sim_link)
    feed.start()
    receiver.start()
    no_fix = 1 << 18

    def write(first, value):
        """A rescue settings write with one field changed from the values that the image reports."""
        now = msp(sock, 135) or bytes(16)
        return msp(sock, 225, now[:first] + value + now[first + len(value):]) == b""

    def mean():
        return sum(motor_values(sock)) // 4
    try:
        time.sleep(4.0)
        msp(sock, 205)
        waiting, before = until(lambda: arming_reasons(sock), lambda r: r == no_fix, wait=20.0)
        lowered = write(15, bytes([5]))
        ready, after = until(lambda: arming_reasons(sock), lambda r: r == 0, wait=5.0)
        stored = msp(sock, 250) == b""
        receiver.stop.set()
        stop(proc)
        sock.close()
        receiver = Receiver()
        receiver.channels[6] = 172
        proc, sock = start(image, store, extra=sim_link)
        receiver.start()
        time.sleep(4.0)
        free, reasons = arming_free(sock)
        receiver.channels[4] = 1811
        time.sleep(1.0)
        armed, status = arm_flag(sock)
        receiver.channels[2] = 992
        time.sleep(1.0)
        receiver.channels[5] = 1811
        time.sleep(2.0)
        low = mean()
        raised = write(12, (1600).to_bytes(2, "little"))
        rose, high = until(mean, lambda m: m > low + 150, wait=4.0)
        returned = write(12, (1300).to_bytes(2, "little"))
        fell, last = until(mean, lambda m: abs(m - low) < 60, wait=4.0)
    finally:
        feed.stop.set()
        receiver.stop.set()
        stop(proc)
        sock.close()
    check("satellite minimum of 50 keeps a craft with a rescue switch from arming", waiting, repr(before))
    check("lower satellite minimum over MSP lets that craft arm", lowered and ready, repr((lowered, after)))
    check("craft arms with that minimum stored", stored and free and armed, repr((stored, reasons, status)))
    check("higher hover throttle over MSP raises the motors in altitude hold", raised and rose,
          repr((low, raised, high)))
    check("first hover throttle over MSP lowers them again", rose and returned and fell, repr((low, high, returned, last)))


def saved_settings_checks(image, work):
    """Settings that a craft takes into use without a restart, over the simulator link and a configuration store of its
    own. A roll deadband of 32 microseconds, written and saved over MSP before arming, ignores a stick 20 microseconds
    off its centre and follows one 60 off. An advanced PID write in flight sets I term relax to 1 Hz: its filter then
    lags a full roll step for longer than at 15 Hz."""
    store = os.path.join(work, "saved-settings.bin")
    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
    proc, sock = start(image, store, extra=sim_link)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0",
                                                "set runaway_takeoff_prevention = OFF", "set debug_mode = ITERM_RELAX")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("saved settings show the I term relax debug values", "debug_mode set to ITERM_RELAX" in replies[3],
          repr(replies))
    proc, sock = start(image, store, extra=sim_link)
    receiver = Receiver()
    receiver.start()
    feed = RateFeed()
    feed.start()

    def lags():
        """How many of 100 debug replies, asked for 10 milliseconds apart, show the relax filter over 40 degrees per
        second behind a full roll step."""
        receiver.channels[0] = 1811
        for _ in range(100):
            sock.sendall(msp_frame(254))
            time.sleep(0.01)
        replies = read_all(sock, 0.5).split(b"$M>\x10\xfe")[1:]
        receiver.channels[0] = 992
        time.sleep(1.0)
        return sum(int.from_bytes(reply[:2], "little", signed=True) > 40 for reply in replies)
    try:
        time.sleep(8.0)
        deadbands = msp(sock, 125)
        ack = msp(sock, 218, bytes([32]) + deadbands[1:])
        saved = msp(sock, 250)
        time.sleep(1.0)
        arming_free(sock)
        receiver.channels[4] = 1811
        time.sleep(1.0)
        armed, status = arm_flag(sock)
        receiver.channels[2] = 992
        time.sleep(1.0)
        receiver.channels[0] = 1024
        _, inside = roll_corrections(sock, 3.0)
        receiver.channels[0] = 1088
        time.sleep(2.0)
        outside, _ = roll_corrections(sock, 1.0)
        receiver.channels[0] = 992
        time.sleep(1.0)
        fast = lags()
        advanced = msp(sock, 94)
        advanced_ack = msp(sock, 95, advanced[:46] + bytes([1]) + advanced[47:])
        slow = lags()
    finally:
        feed.stop.set()
        receiver.stop.set()
        stop(proc)
        sock.close()
    check("craft arms with its saved deadband", armed and ack == b"" and saved == b"", repr((status, ack, saved)))
    check("roll stick inside a deadband saved over MSP does not turn the craft", inside < 20, repr(inside))
    check("roll stick outside a deadband saved over MSP turns the craft", outside > 60, repr(outside))
    check("I term relax cutoff written in flight slows its filter down",
          advanced[46] == 15 and advanced_ack == b"" and 0 < fast < 15 and slow > 25, repr((advanced[46], fast, slow)))


def heading_hold_checks(image, work):
    """MAG mode on a craft with the simulator's compass and its direct attitude, over a configuration store of its
    own. A mode range written over MSP starts the heading hold task. With the switch on, a heading turned away brings a
    yaw correction, and the yaw stick takes a new heading. Off, the craft's yaw is left alone. POSHOLD without the GPS
    feature flies no hold, so the heading hold goes on under it, and a MAG range removed there leaves no yaw rate
    behind. A mode range removed and added on the command line stops and starts that task. Stick deadbands take up the
    receiver's rounding, which this unmoving craft's integral terms would add up."""
    store = os.path.join(work, "heading-hold.bin")
    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1", "ADAFLIGHT_SIMULATOR_ATTITUDE": "direct"}
    proc, sock = start(image, store, extra=sim_link)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0",
                                                "set runaway_takeoff_prevention = OFF",
                                                "set debug_mode = AUTOPILOT_HEADING", "set deadband = 3",
                                                "set yaw_deadband = 3", "feature -GPS", "aux 2 11 2 1700 2100 0 0")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("heading hold checks have stick deadbands and record the heading controller",
          "debug_mode set to AUTOPILOT_HEADING" in replies[3] and "yaw_deadband set to 3" in replies[5], repr(replies))
    proc, sock = start(image, store, extra=sim_link)
    receiver = Receiver()
    receiver.channels[5], receiver.channels[6] = 172, 172
    receiver.start()
    feed = RateFeed()
    feed.start()

    def mode_shown(box=5):
        """Whether the status reply's flags have MAG mode, or another box, by its place among the box ids."""
        ids, status = msp(sock, 119), msp(sock, 101)
        return bool(ids and status and box in ids and int.from_bytes(status[6:10], "little") >> ids.index(box) & 1)

    def yaw_correction():
        """How far the motor values turn a quad about its yaw axis, in microseconds."""
        rear_right, front_right, rear_left, front_left = motor_values(sock)
        return (front_right + rear_left - rear_right - front_left) // 4
    try:
        time.sleep(8.0)
        idle = debug_values(sock)
        ack = msp(sock, 35, bytes([1, 5, 1, 32, 48]))
        started, running = until(lambda: debug_values(sock), lambda d: len(d) == 8 and d[7] == 4, wait=3.0)
        arming_free(sock)
        receiver.channels[4] = 1811
        time.sleep(1.0)
        armed, status = arm_flag(sock)
        receiver.channels[2] = 992
        time.sleep(1.0)
        feed.heading = 30.0
        time.sleep(1.5)
        off_shown, off = mode_shown(), yaw_correction()
        receiver.channels[5] = 1811
        on_shown = until(mode_shown, lambda shown: shown, wait=3.0)[0]
        level = yaw_correction()
        feed.heading = 60.0
        right_held, right = until(yaw_correction, lambda y: abs(y) > 40, wait=5.0)
        held = debug_values(sock)
        feed.heading = 0.0
        left_held, left = until(yaw_correction, lambda y: abs(y) > 40 and (y > 0) != (right > 0), wait=8.0)
        receiver.channels[3] = 172
        feed.heading = 300.0
        time.sleep(1.0)
        receiver.channels[3] = 992
        taken, new = until(lambda: debug_values(sock), lambda d: len(d) == 8 and abs(d[2]) <= 10, wait=4.0)
        feed.heading = 330.0
        turned = until(lambda: debug_values(sock), lambda d: len(d) == 8 and abs(d[2] - 300) <= 20, wait=4.0)
        receiver.channels[6] = 1811
        position = until(lambda: mode_shown(11), lambda shown: shown, wait=3.0)[0]
        steering = yaw_correction()
        feed.heading = 270.0
        followed, other = until(yaw_correction, lambda y: abs(y) > 40 and (y > 0) != (steering > 0), wait=8.0)
        feed.heading = 303.0
        time.sleep(0.5)
        msp(sock, 35, bytes([1, 5, 1, 48, 48]))
        gone = until(mode_shown, lambda shown: not shown, wait=3.0)[0]
        first = yaw_correction()
        time.sleep(1.5)
        drift = yaw_correction() - first
        msp(sock, 35, bytes([1, 5, 1, 32, 48]))
        again = until(mode_shown, lambda shown: shown, wait=3.0)[0]
        receiver.channels[6] = 172
        until(lambda: mode_shown(11), lambda shown: not shown, wait=3.0)
        receiver.channels[5] = 172
        released = until(mode_shown, lambda shown: not shown, wait=3.0)[0]
        time.sleep(0.5)
        before = yaw_correction()
        receiver.channels[3] = 172
        time.sleep(0.5)
        stick = yaw_correction() - before
        receiver.channels[3] = 992
        receiver.channels[2], receiver.channels[4] = 172, 172
        time.sleep(1.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        cli(sock, "aux 1 0 0 900 900 0 0")
        without = cli(sock, "tasks", wait=1.5)
        cli(sock, "aux 1 5 1 1700 2100 0 0")
        time.sleep(0.5)
        with_range = cli(sock, "tasks", wait=1.5)
    finally:
        feed.stop.set()
        receiver.stop.set()
        stop(proc)
        sock.close()
    check("mode range written over MSP starts the heading hold task",
          len(idle) == 8 and idle[7] == 0 and ack == b"" and started, repr((idle, ack, running)))
    check("craft arms for its heading hold", armed, repr(status))
    check("craft without MAG mode leaves its heading alone", not off_shown and abs(off) < 10, repr((off_shown, off)))
    check("MAG mode takes the present heading", on_shown and abs(level) < 10, repr((on_shown, level)))
    check("craft turned to the right in MAG mode steers back",
          right_held and len(held) == 8 and abs(held[2] - 300) <= 20, repr((right, held)))
    check("craft turned to the left in MAG mode steers the other way", left_held, repr((right, left)))
    check("heading error to the right acts as a yaw stick to the left", abs(stick) > 40 and (stick > 0) == (right > 0),
          repr((right, stick)))
    check("yaw stick takes a new heading in MAG mode", taken and turned[0], repr((new, turned[1])))
    check("heading hold goes on under POSHOLD without its task", position and followed,
          repr((position, steering, other)))
    check("MAG range removed under POSHOLD leaves no yaw rate behind", gone and abs(drift) < 30,
          repr((gone, first, drift)))
    check("MAG mode ends with its switch", again and released, repr((again, released)))
    check("mode range from the command line stops and starts the heading hold task",
          "MAGHOLD" not in without and "MAGHOLD" in with_range, repr((without[-400:], with_range[-400:])))


def optical_flow_velocity_checks(image, work):
    """Optical flow velocity in the position estimate, over a configuration store of its own: a UP-T1 module on
    UART4 sends 150 cm with flow integrals, optical flow as the only position source and the velocity debug values.
    Disarmed, the flow velocity debug values stay zero. Armed over the simulator link, they read the flow rates
    over the 150 cm height."""
    if not (built("Rangefinder") and built("Optical_Flow")):
        return
    store = os.path.join(work, "optical-flow-velocity.bin")
    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
    proc, sock = start(image, store, extra=sim_link)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("set rangefinder_hardware = UPT1", "set rangefinder_uart = UART4",
                                                "set opticalflow_hardware = UPT1", "set opticalflow_uart = UART4",
                                                "feature RANGEFINDER", "feature OPTICALFLOW",
                                                "set poshold_position_source = OPTICALFLOW_ONLY",
                                                "set debug_mode = VELOCITY_EST", "set rx_uart = UART3",
                                                "aux 0 0 0 1700 2100 0 0", "set runaway_takeoff_prevention = OFF")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("optical flow velocity checks have a UP-T1 as the only position source with the velocity debug values",
          "poshold_position_source set to OPTICALFLOW_ONLY" in replies[6]
          and "debug_mode set to VELOCITY_EST" in replies[7], repr(replies))
    module = Lidar(upt1_frame(1500), prefix=b"UPIXELS UP-T1 READY.\r\n")
    module.start()
    proc, sock = start(image, store, extra=sim_link)
    receiver = Receiver()
    receiver.start()
    sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    done = threading.Event()

    def level_feed():
        tick = 0
        while not done.is_set():
            sim.sendto(struct.pack("<18d", tick * 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0,
                                   0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0), ("127.0.0.1", 9003))
            tick += 1
            time.sleep(0.01)
    threading.Thread(target=level_feed, daemon=True).start()
    try:
        time.sleep(8.0)
        idle = debug_values(sock)
        arming_free(sock)
        receiver.channels = [992, 992, 172, 992, 1811] + [992] * 11
        time.sleep(1.0)
        armed, status = arm_flag(sock)
        fused, values = until(lambda: debug_values(sock),
                              lambda d: len(d) == 8 and 100 <= math.hypot(d[2], d[3]) <= 250, wait=3.0)
    finally:
        done.set()
        receiver.stop.set()
        module.stop.set()
        stop(proc)
        sock.close()
        sim.close()
    check("flow velocity debug values stay zero while disarmed", len(idle) == 8 and idle[2] == 0 and idle[3] == 0,
          repr(idle))
    check("craft arms with the UP-T1 as the only position source", armed, repr(status))
    check("flow velocity reads the flow rates over the 150 cm height once armed", fused, repr(values))


def timer_owners(sock):
    """The timer list's owners by channel, such as BEEPER for "TIM3 CH1"."""
    owners = {}
    timer = ""
    for row in cli(sock, "timer show", 1.5).splitlines():
        if row.startswith("TIM"):
            timer = row.split(":")[0]
        elif "CH" in row and ":" in row:
            owners[f"{timer} {row.split(':')[0].strip()}"] = row.split(":", 1)[1].strip()
    return owners


def timer_setting_checks(image, work):
    """Settings that depend on pin timers, over a configuration store of its own. A beeper frequency lasts through a
    save and a restart where the beeper's pin has a timer channel, and becomes zero without one. The beeper then has
    that channel. Where a motor of the mix has it through another pin, the beeper has it with bit banging alone, and
    an LED strip or a software serial port gets none, so that each motor has its channel. Without bit banging,
    bidirectional DShot goes off where a motor is on a complementary channel, and stays on over normal channels."""
    store = os.path.join(work, "timer-settings.bin")

    def session(*lines):
        """After a start: the beeper frequency, the bidirectional DShot setting and the timer list's owners, then some
        lines and a save."""
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            shown = [re.search(name + r" = (\w+)", cli(sock, "get " + name)) for name in
                     ("beeper_frequency", "dshot_bidir")]
            owners = timer_owners(sock)
            for line in lines:
                cli(sock, line)
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
            return (*(found.group(1) if found else None for found in shown), owners)
        finally:
            stop(proc)
            sock.close()

    def quad(owners):
        """Whether each motor of a quad has a timer channel."""
        return all(f"MOTOR {m}" in owners.values() for m in range(1, 5))

    session("resource BEEPER 1 B04", "timer B04 AF2", "set beeper_frequency = 2500", "timer B00 AF1", "timer B01 AF3",
            "set motor_pwm_protocol = DSHOT300", "set dshot_bitbang = OFF", "set dshot_bidir = ON")
    frequency, telemetry, owners = session("resource BEEPER 1 B06", "timer B06 AF2", "timer B00 AF2", "timer B01 AF2",
                                           "dma pin B00 0", "dma pin B01 0", "set dshot_bidir = ON")
    check("beeper frequency on a timer pin lasts through a restart", frequency == "2500", repr(frequency))
    check("bidirectional DShot goes off for a motor on a complementary channel", telemetry == "OFF", repr(telemetry))
    check("beeper with a frequency has its pin's timer channel", owners.get("TIM3 CH1") == "BEEPER", repr(owners))
    _, telemetry, owners = session("resource MOTOR 1 D12", "timer D12 AF2", "dma pin D12 0")
    check("bidirectional DShot stays on over normal timer channels", telemetry == "ON", repr(telemetry))
    check("beeper on another pin has that pin's timer channel",
          owners.get("TIM4 CH1") == "BEEPER" and quad(owners), repr(owners))
    frequency, _, owners = session("set dshot_bitbang = ON")
    check("beeper leaves a timer channel that a motor's pin has too",
          frequency == "2500" and owners.get("TIM4 CH1") == "MOTOR 1" and quad(owners), repr((frequency, owners)))
    _, _, owners = session("timer B06 NONE")
    check("beeper has that channel with bit-banged motors", owners.get("TIM4 CH1") == "BEEPER", repr(owners))
    frequency, _, _ = session("resource LED_STRIP 1 B06", "led 0 0,0::C:2", "timer B06 AF2", "set dshot_bitbang = OFF")
    check("beeper frequency becomes zero without a timer", frequency == "0", repr(frequency))
    _, _, owners = session("resource LED_STRIP 1 NONE", "resource SOFTSERIAL_TX 1 B06", "feature SOFTSERIAL",
                           "set vtx_uart = SOFT1", "set vtx_type = SMARTAUDIO")
    check("LED strip gets no timer channel that a motor has through another pin",
          owners.get("TIM4 CH1") == "MOTOR 1" and quad(owners), repr(owners))
    _, _, owners = session("resource SOFTSERIAL_TX 1 NONE", "resource MOTOR 1 B00", "resource MOTOR 5 D12",
                           "resource BEEPER 1 B06", "set beeper_frequency = 2500")
    check("software serial port leaves a timer channel to the motor that has it through another pin",
          owners.get("TIM4 CH1") == "MOTOR 1" and quad(owners), repr(owners))
    _, _, owners = session()
    check("beeper has a timer channel of a motor pin that the mix leaves unused",
          owners.get("TIM4 CH1") == "BEEPER" and quad(owners), repr(owners))


def battery_profile_checks(image, work):
    """Battery profiles selected with a battery connected, over a configuration store of its own. An ESC sensor on UART6
    sends 16.10 V as the battery's voltage, which reads as four cells. Profile 1 forces six cells, for which that
    voltage is critical. Profile 2 forces five with a Li-ion pack's limits, and profile 0 detects four again. Each is
    selected over MSP, with AUX2 and from the command line.

    The battery symbol on an MSP display on UART4 follows each profile's limits, and limits that two MSP messages write.
    On an armed craft, profile 1 starts a throttle cutoff to 50 %, which profile 0 ends."""
    store = os.path.join(work, "battery-profiles.bin")
    proc, sock = start(image, store)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("feature ESC_SENSOR", "set esc_sensor_uart = UART6",
                                                "set battery_meter = ESC", "set rx_uart = UART3",
                                                "adjrange 0 0 1 900 2100 33 1 0 0",
                                                "battery_profile 1", "set force_battery_cell_count = 6",
                                                "battery_profile 2", "set force_battery_cell_count = 5",
                                                "set vbat_min_cell_voltage = 250",
                                                "set vbat_warning_cell_voltage = 260",
                                                "battery_profile 0", "set vbat_cutoff_percent = 50",
                                                "aux 0 0 0 1700 2100 0 0", "set osd_displayport_device = MSP",
                                                "set osd_uart = UART4", "set osd_vbat_pos = 2122")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("battery profiles 1 and 2 force six and five cells",
          "force_battery_cell_count set to 6" in replies[6] and "force_battery_cell_count set to 5" in replies[8]
          and "adjrange 0 0 1 900 2100 33 1 0 0" in replies[4], repr(replies))
    check("battery profile checks have a cutoff, a Li-ion profile and the voltage on an MSP display",
          "vbat_min_cell_voltage set to 250" in replies[9] and "vbat_cutoff_percent set to 50" in replies[12]
          and "osd_vbat_pos set to 2122" in replies[16], repr(replies))
    proc, sock = start(image, store)
    esc = ESC()
    esc.start()
    receiver = Receiver()
    receiver.channels[5] = 172
    receiver.start()
    display = None

    def battery():
        """Cell count and battery state, 0 while fine and 2 while critical, of the MSP battery reply."""
        reply = msp(sock, 130)
        return (reply[0], reply[8]) if reply and len(reply) >= 11 else None

    def symbol():
        """The character ahead of the voltage on the display."""
        texts = [p[4:] for p in msp_pushes(read_all(display, 0.5), 182) if p and p[0] == 3 and b"16.1" in p]
        return texts[-1][texts[-1].index(b"16.1") - 1] if texts and not texts[-1].startswith(b"16.1") else None

    def thrust():
        return sum(motor_values(sock)) // 4
    order = ((1, 992, (6, 2), "(6S battery - CRITICAL)", 0x97), (2, 1811, (5, 0), "(5S battery - OK)", 0x93),
             (0, 172, (4, 0), "(4S battery - OK)", 0x91))
    try:
        display = socket.create_connection(("127.0.0.1", GPS_PORT), timeout=1)
        display.settimeout(0.3)
        connected, found = until(battery, lambda b: b == (4, 0), wait=20.0)
        written, drawn, switched, typed = [], [], [], []
        for profile, _, want, _, code in order:
            msp(sock, 210, bytes([64 + profile]))
            written.append(until(battery, lambda b: b == want, wait=5.0))
            drawn.append(until(symbol, lambda s: s == code, wait=5.0))
        limits, cells = msp(sock, 32) or b"", msp2(sock, 0x300E, bytes([0])) or b""
        raised = msp(sock, 33, limits[:7] + struct.pack("<3H", 400, 430, 400)) == b""
        rewritten = [(raised, until(symbol, lambda s: s == 0x96, wait=5.0))]
        lowered = msp2(sock, 0x300F, cells) == b""
        rewritten.append((lowered, until(symbol, lambda s: s == 0x91, wait=5.0)))
        for _, channel, want, _, _ in order:
            receiver.channels[5] = channel
            switched.append(until(battery, lambda b: b == want, wait=5.0))
        arming_free(sock)
        receiver.channels[4] = 1811
        time.sleep(1.0)
        armed, status = arm_flag(sock)
        receiver.channels[2] = 992
        time.sleep(1.0)
        full = thrust()
        receiver.channels[5] = 992
        limited, low = until(thrust, lambda t: t < full - 60, wait=15.0)
        receiver.channels[5] = 172
        time.sleep(0.6)
        climbing = thrust()
        free, back = until(thrust, lambda t: t >= full - 5, wait=20.0)
        receiver.channels[2], receiver.channels[4] = 172, 172
        time.sleep(1.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        for profile, _, _, want, _ in order:
            cli(sock, f"battery_profile {profile}")
            typed.append(until(lambda: cli(sock, "status", 1.5), lambda text: want in text, wait=8.0))
    finally:
        receiver.stop.set()
        esc.stop.set()
        stop(proc)
        sock.close()
        if display is not None:
            display.close()
    check("battery of 16.10 V reads as four cells", connected, repr(found))
    check("battery profile selected over MSP changes cells and state", all(ok for ok, _ in written), repr(written))
    check("battery symbol follows the selected profile's cell limits", all(ok for ok, _ in drawn), repr(drawn))
    check("battery symbol follows cell limits written over MSP", all(taken and seen[0] for taken, seen in rewritten),
          repr((limits, cells, rewritten)))
    check("battery profile selected with a switch changes cells and state", all(ok for ok, _ in switched),
          repr(switched))
    check("battery profile that makes the battery critical in flight limits throttle", armed and limited,
          repr((armed, status, full, low)))
    check("battery profile that fits again brings throttle back step by step",
          limited and free and climbing < full - 30, repr((full, low, climbing, back)))
    check("battery profile selected from the command line changes cells and state", all(ok for ok, _ in typed),
          repr(typed))


def arming_request_checks(image, work):
    """What arming, disarming and stick commands ask of other units, over the simulator link and a configuration store
    of its own. Stick commands step a transmitter's band and channel until the first arming, and a switch condition has
    the last word over them. Arming takes back trust in the GPS course that a fast flight north with the nose down had
    earned. A disarm brings the statistics page, and one on the launch stand or in crash flip does not. The launch
    trigger clears integral corrections built up on the stand. Arming sets the RPM limiter's throttle scale back to its
    estimate after a flight at full throttle has moved it."""
    store = os.path.join(work, "arming-requests.bin")
    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}

    def configure(*lines):
        proc, sock = start(image, store, extra=sim_link)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            replies = [cli(sock, line) for line in lines]
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        return replies

    def flight(steps, device, feed):
        proc, sock = start(image, store, extra=sim_link)
        receiver = Receiver()
        for thread in (device, receiver, feed):
            thread.start()
        try:
            steps(sock, receiver, feed)
        finally:
            for thread in (device, receiver, feed):
                thread.stop.set()
            stop(proc)
            sock.close()

    def page():
        """Whether the statistics page is on the analog display."""
        try:
            with open(store + ".osd.txt") as screen:
                return "STATS" in screen.read()
        except OSError:
            return False

    def debug_value(sock, index):
        values = debug_values(sock)
        return values[index] if values else None

    def arm(sock, receiver):
        arming_free(sock)
        receiver.channels[4] = 1811
        return arm_flag(sock)[0]

    def disarm(receiver):
        receiver.channels[2] = receiver.channels[4] = 172

    def flight_steps(sock, receiver, feed):
        def transmitter():
            reply = msp(sock, 88)
            return (reply[1], reply[2]) if reply and len(reply) > 2 else None
        ready, found = until(transmitter, lambda v: v == (1, 1), wait=20.0)
        places = []
        for roll, yaw, want in ((1811, 172, (2, 1)), (1811, 1811, (2, 2)), (172, 1811, (2, 1)), (172, 172, (1, 1))):
            receiver.set(roll, 992, 1811, yaw)
            places.append(until(transmitter, lambda v: v == want, wait=6.0))
            receiver.set(992, 992, 172, 992)
            time.sleep(0.4)
        check("stick commands step the transmitter's band and channel up and down",
              ready and all(ok for ok, _ in places), repr((found, places)))

        def band_up():
            """Each band and channel in a stream of replies around the stick command for the next band."""
            receiver.channels[:4] = [1811, 992, 1811, 172]
            for _ in range(100):
                sock.sendall(msp_frame(88))
                time.sleep(0.01)
            receiver.channels[:4] = [992, 992, 172, 992]
            return sorted({(p[1], p[2]) for p in msp_pushes(read_all(sock, 0.5), 88) if len(p) > 2})
        receiver.channels[6] = 1811
        time.sleep(0.5)
        seen = band_up()
        check("switch condition for band 1 has the last word over a stick command", ready and seen == [(1, 1)],
              repr(seen))
        receiver.channels[4:8] = [172] * 4
        blocked, first = until(lambda: debug_value(sock, 4), lambda v: v == 1, wait=20.0)
        feed.pitch = 20.0
        trusted, second = until(lambda: debug_value(sock, 4), lambda v: v == 0, wait=20.0)
        feed.pitch = 0.0
        time.sleep(1.5)
        kept = debug_value(sock, 4)
        armed = arm(sock, receiver)
        taken_back, last = until(lambda: debug_value(sock, 4), lambda v: v == 1, wait=5.0)
        check("flight north with the nose down earns trust in the GPS course", blocked and trusted and kept == 0,
              repr((first, second, kept)))
        check("arming takes back trust in the GPS course", kept == 0 and armed and taken_back, repr((armed, last)))
        disarm(receiver)
        shown = until(page, bool, wait=6.0)[0]
        check("disarm after a flight brings the statistics page", armed and shown, repr((armed, shown)))
        seen = band_up()
        check("stick commands leave the transmitter alone after the first arming", armed and seen == [(1, 1)],
              repr(seen))
        receiver.channels[5] = 1811
        time.sleep(0.5)
        armed = arm(sock, receiver)
        cleared = until(page, lambda v: not v, wait=6.0)[0]
        disarm(receiver)
        shown = until(page, bool, wait=4.0)[0]
        check("disarm on the launch stand leaves the statistics page out", armed and cleared and not shown,
              repr((armed, cleared, shown)))
        armed = arm(sock, receiver)
        feed.roll = 0.3
        time.sleep(3.0)
        feed.roll = 0.0
        time.sleep(0.5)
        stand = roll_corrections(sock, 1.0)
        receiver.channels[2] = 900
        time.sleep(0.7)
        after = roll_corrections(sock, 1.0)
        check("launch trigger clears the integral correction built up on the stand",
              armed and stand[0] >= 24 and after[1] <= stand[0] // 3, repr((armed, stand, after)))
        disarm(receiver)
        shown = until(page, bool, wait=6.0)[0]
        check("disarm after a launch brings the statistics page", armed and shown, repr((armed, shown)))
        receiver.channels[5], receiver.channels[7] = 172, 1811
        time.sleep(0.5)
        armed = arm(sock, receiver)
        cleared = until(page, lambda v: not v, wait=6.0)[0]
        disarm(receiver)
        shown = until(page, bool, wait=4.0)[0]
        check("disarm in crash flip leaves the statistics page out", armed and cleared and not shown,
              repr((armed, cleared, shown)))

    def limiter_steps(sock, receiver, feed):
        def scale():
            return debug_value(sock, 2)
        connected, volts = until(lambda: msp(sock, 130), lambda b: bool(b and b[0] == 4), wait=20.0)
        armed = arm(sock, receiver)
        time.sleep(0.5)
        first = scale()
        receiver.channels[2] = 1811
        moved, top = until(scale, lambda v: v is not None and first is not None and abs(v - first) > 5, wait=10.0)
        disarm(receiver)
        time.sleep(1.0)
        kept = scale()
        again = arm(sock, receiver)
        back, last = until(scale, lambda v: v is not None and first is not None and abs(v - first) <= 1, wait=5.0)
        check("full throttle moves the RPM limiter's throttle scale", connected and armed and moved,
              repr((volts, armed, first, top)))
        check("arming sets the RPM limiter's throttle scale back to its estimate",
              moved and kept is not None and abs(kept - first) > 5 and again and back, repr((first, kept, again, last)))
    replies = configure("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0", "aux 1 49 1 1700 2100 0 0",
                        "set deadband = 3", "set yaw_deadband = 3", "set runaway_takeoff_prevention = OFF",
                        "feature GPS", "set gps_provider = VIRTUAL", "set debug_mode = ATTITUDE",
                        "set osd_displayport_device = MAX7456", "set vcd_video_system = PAL", "set vtx_uart = UART6",
                        "set vtx_type = SMARTAUDIO", "set vtx_band = 1", "set vtx_channel = 1", "set vtx_power = 1",
                        "vtxtable bands 2", "vtxtable channels 8",
                        "vtxtable band 1 BOSCAM_A A FACTORY 5865 5845 5825 5805 5785 5765 5745 5725",
                        "vtxtable band 2 BOSCAM_B B FACTORY 5733 5752 5771 5790 5809 5828 5847 5866",
                        "vtxtable powerlevels 2", "vtxtable powervalues 0 1", "vtxtable powerlabels 25 200",
                        "vtx 0 2 1 0 0 1700 2100", "aux 2 35 3 1700 2100 0 0", "set launch_control_mode = NORMAL")
    check("arming request checks have a launch switch, a virtual GPS and a transmitter",
          "aux 1 49 1 1700 2100 0 0" in replies[2] and "gps_provider set to VIRTUAL" in replies[7]
          and "vtx 0 2 1 0 0 1700 2100" in replies[-3] and "aux 2 35 3 1700 2100 0 0" in replies[-2]
          and "debug_mode set to ATTITUDE" in replies[8] and "vtx_uart set to UART6" in replies[11]
          and "launch_control_mode set to NORMAL" in replies[-1], repr(replies))
    feed = RateFeed()
    feed.north, feed.place = 10.0, (-105.25, 40.0, 1600.0)
    flight(flight_steps, SmartAudio(), feed)
    replies = configure("set vtx_uart = NONE", "feature ESC_SENSOR", "set esc_sensor_uart = UART6",
                        "set battery_meter = ESC", "set dshot_bidir = ON", "set rpm_limit = ON",
                        "set rpm_limit_value = 4000", "set debug_mode = RPM_LIMIT")
    check("RPM limiter set with DShot telemetry and a battery voltage",
          "battery_meter set to ESC" in replies[3] and "dshot_bidir set to ON" in replies[4]
          and "rpm_limit set to ON" in replies[5] and "rpm_limit_value set to 4000" in replies[6]
          and "debug_mode set to RPM_LIMIT" in replies[7], repr(replies))
    flight(limiter_steps, ESC(), RateFeed())


def ez_landing_checks(image, work):
    """Speed limit of the EZ landing mixer, over a configuration store of its own. A u-blox module reports 4 m/s down
    and 3 m/s over ground, a speed of 5 m/s, and the limit is full at twice the landing speed of 5 m/s. The debug
    values show half of it with a fix, and zero once the module has been silent for long enough to lose its fix."""
    if not built("GPS"):
        return
    store = os.path.join(work, "ez-landing.bin")
    lines = ("feature GPS", "set gps_provider = UBLOX", "set gps_auto_config = OFF", "set gps_uart = UART4",
             "set mixer_type = EZLANDING", "set ez_landing_speed = 50", "set debug_mode = EZLANDING")
    proc, sock = start(image, store)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in lines]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("EZ landing checks have their mixer, its landing speed and its debug values",
          "mixer_type set to EZLANDING" in replies[4] and "ez_landing_speed set to 50" in replies[5]
          and "debug_mode set to EZLANDING" in replies[6], repr(replies))
    proc, sock = start(image, store)
    gps = UbloxGPS()
    gps.speed_down, gps.ground_speed = 4000, 3000
    gps.start()
    try:
        moving, values = until(lambda: debug_values(sock), lambda d: len(d) == 8 and d[5] == 5000, wait=10.0)
        check("GPS speed of 5 m/s brings the EZ landing speed limit to one half", moving, repr(values))
        gps.stop.set()
        lost, values = until(lambda: debug_values(sock), lambda d: len(d) == 8 and d[5] == 0, wait=10.0)
        check("lost GPS fix takes the EZ landing speed limit back to zero", moving and lost, repr(values))
    finally:
        gps.stop.set()
        stop(proc)
        sock.close()


def rangefinder_altitude_checks(image, work):
    """Rangefinder altitude in the position estimate, over a configuration store of its own: a TFmini on UART4 as
    the only altitude source with the altitude debug values reads 150 cm, then 250 cm. The relative rangefinder
    altitude starts at zero and reads the 100 cm step, and the estimated altitude over MSP follows it."""
    if not built("Rangefinder"):
        return
    store = os.path.join(work, "rangefinder-altitude.bin")
    proc, sock = start(image, store)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("set rangefinder_hardware = TFMINI", "set rangefinder_uart = UART4",
                                                "set altitude_source = RANGEFINDER_ONLY", "set debug_mode = ALTITUDE",
                                                "feature RANGEFINDER")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("rangefinder altitude checks have a TFmini on UART4 as the only altitude source",
          "altitude_source set to RANGEFINDER_ONLY" in replies[2] and "debug_mode set to ALTITUDE" in replies[3],
          repr(replies))
    lidar = Lidar()
    lidar.start()
    proc, sock = start(image, store)

    def altitude():
        reply = msp(sock, 109)
        return struct.unpack("<i", reply[:4])[0] if reply and len(reply) >= 4 else None
    try:
        time.sleep(3.0)
        ground, start_values = until(lambda: debug_values(sock), lambda d: len(d) == 8, wait=2.0)
        before = altitude()
        lidar.frame = tfmini_frame(250)
        stepped, values = until(lambda: debug_values(sock), lambda d: len(d) == 8 and d[0] == 100, wait=3.0)
        climbed, after = until(altitude, lambda a: a is not None and before is not None and a - before >= 90, wait=3.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        status = cli(sock, "status", 1.5)
        ports = cli(sock, "peripherals", 1.5)
    finally:
        lidar.stop.set()
        stop(proc)
        sock.close()
    check("status names the rangefinder found", "RANGEFINDER: TFMINI\r\n" in status,
          status[status.find("GYRO:"):][:160])
    check("peripheral list stars the rangefinder on the port it opened",
          re.search(r"serial UART4: [^\r\n]*\*", ports) is not None, ports[:300])
    check("relative rangefinder altitude starts at zero", ground and start_values[0] == 0, repr(start_values))
    check("relative rangefinder altitude reads the 100 cm step", stepped, repr(values))
    check("estimated altitude follows the rangefinder", climbed, repr((before, after)))


def sim_servo_checks(image, work):
    """Servos in the simulator link's raw packet, over a configuration store of its own: a flying wing lists one motor
    with its two elevons right after it, centred at rest, and roll in passthrough moves them apart."""
    store = os.path.join(work, "sim-servo.bin")
    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
    proc, sock = start(image, store, extra=sim_link)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        for line in ("feature -RX_SERIAL", "feature RX_UDP", "set motor_pwm_protocol = PWM", "mixer FLYING_WING",
                     "aux 1 12 1 1700 2100 0 0"):
            cli(sock, line)
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    proc, sock = start(image, store, extra=sim_link)
    done = threading.Event()
    sticks = [1500, 1500, 1000, 1500] + [1000] * 12

    def feed_link():
        out = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        i = 0
        while not done.is_set():
            out.sendto(struct.pack("<18d", i * 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                                   0.0, -105.25, 40.0, 1600.0, 0.0), ("127.0.0.1", 9003))
            if i % 2 == 0:
                out.sendto(struct.pack("<d16H", i * 0.01, *sticks), ("127.0.0.1", 9004))
            i += 1
            time.sleep(0.01)
        out.close()
    raw_link = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    raw_link.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    raw_link.bind(("127.0.0.1", 9001))
    raw_link.settimeout(0.05)

    def latest_raw(seconds):
        found, end = None, time.time() + seconds
        while time.time() < end:
            try:
                data = raw_link.recv(128)
                if len(data) == 68:
                    found = struct.unpack("<H2x16f", data)
            except socket.timeout:
                pass
        return found
    threading.Thread(target=feed_link, daemon=True).start()
    try:
        time.sleep(3.0)
        rest = latest_raw(1.0)
        check("flying wing's raw packet lists one motor with two centred elevons after it",
              rest is not None and rest[0] == 1 and all(abs(v - 1500.0) <= 20.0 for v in rest[2:4]), repr(rest))
        sticks[4:6] = [1000, 1900]
        sticks[0] = 1900
        time.sleep(1.0)
        rolled = latest_raw(1.0)
        check("roll in passthrough moves the elevons apart in the raw packet",
              rolled is not None and abs((rolled[2] - 1500.0) + (rolled[3] - 1500.0)) <= 40.0
              and abs(rolled[2] - rolled[3]) >= 200.0, repr(rolled))
    finally:
        done.set()
        stop(proc)
        sock.close()
        raw_link.close()


def filter_order_checks(image, work):
    """MSP filter writes that leave the D term's dynamic lowpass minimum above its maximum, or its notch cutoff above
    its center, over a configuration store of their own: each is answered, reads back as written, and the board
    keeps answering."""
    proc, sock = start(image, os.path.join(work, "filter-order.bin"))
    try:
        time.sleep(2.5)
        for name, fields in (("dynamic lowpass minimum above its maximum", {33: 331}),
                             ("notch cutoff above its center", {9: 100, 11: 150})):
            base = bytearray(msp(sock, 92) or b"")
            if len(base) < 35:
                check("MSP filter write with the D term " + name + " is answered", False, repr(bytes(base)))
                continue
            for offset, value in fields.items():
                base[offset:offset + 2] = value.to_bytes(2, "little")
            reply = msp(sock, 93, bytes(base))
            check("MSP filter write with the D term " + name + " is answered", reply == b"", repr(reply))
            back = msp(sock, 92) or b""
            check("D term " + name + " reads back as written",
                  all(back[o:o + 2] == v.to_bytes(2, "little") for o, v in fields.items()), back.hex())
            api = msp(sock, 1)
            check("board answers after the D term " + name, api is not None and len(api) == 3, repr(api))
    finally:
        stop(proc)
        sock.close()


def command_line_fact_checks(image, work):
    """What a board reports to the command line, over a configuration store of its own: the debug mode in use, the
    failed I2C transfers, each gyro's bus, and the function that each serial port is open for. Board information has
    the same device counts as `status`, and a gyro rate of 1 kHz."""
    store = os.path.join(work, "command-line-facts.bin")
    gps, flow, log = built("GPS"), built("Optical_Flow"), built("Blackbox")

    proc, sock = start(image, store)
    try:
        time.sleep(2.5)
        status = msp(sock, 101)
        counted = int.from_bytes(status[2:4], "little") if status is not None and len(status) >= 4 else None
        board = msp(sock, 4) or b""
        sock.sendall(b"#")
        read_all(sock, 0.8)
        text = cli(sock, "status", 1.5)
        gyro_rate = board_information_field(board, 1, 2)
        check("board information gives the gyro's sample rate", gyro_rate == 1000, repr(gyro_rate))
        devices = re.search(r"DEVICES DETECTED: SPI=(\d+), I2C=(\d+)", text)
        listed = tuple(int(n) for n in devices.groups()) if devices else None
        told = (board_information_field(board, 7, 1), board_information_field(board, 8, 1))
        check("board information counts the devices that status lists", listed is not None and sum(listed) > 0
              and told == listed, repr((told, listed)))
        found = re.search(r"I2C=\d+ \((\d+) errors\)", text)
        check("status counts the I2C transfers that failed at this start",
              found is not None and int(found.group(1)) > 0, text[text.find("DEVICES"):][:60])
        check("MSP status reply counts the same failed I2C transfers",
              found is not None and counted is not None and int(found.group(1)) == counted,
              repr((counted, text[text.find("DEVICES"):][:60])))
        text = cli(sock, "tasks", 1.5)
        check("task list without the scheduler's debug mode leaves its cycle line out",
              "Scheduler start cycles" not in text, text[-200:])
        text = cli(sock, "peripherals", 1.5)
        check("peripheral list gives the virtual gyro no bus",
              re.search(r"gyro 1: \w+\*\r\n", text) is not None and "acc: " in text
              and " on SPI" not in text[text.find("gyro 1:"):], text[text.find("gyro 1:"):][:200])
        check("peripheral list stars the MSP on the port of this session",
              re.search(r"serial UART1: [^\r\n]*msp[^\r\n,]*\*", text) is not None, text[:300])
        for line in (["debug_mode = SCHEDULER_DETERMINISM"] + ["gps_uart = UART3"] * gps
                     + ["opticalflow_hardware = UPT1", "opticalflow_uart = UART4"] * flow
                     + ["blackbox_device = SERIAL", "blackbox_uart = UART6"] * log):
            text = cli(sock, "set " + line)
            check(f"{line} set for the command line facts", line.replace(" = ", " set to ") in text, text[-120:])
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    proc, sock = start(image, store, {"ADAFLIGHT_GYRO_CHIP": "MPU6000"})
    try:
        time.sleep(3.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        text = cli(sock, "tasks", 1.5)
        check("task list adds the scheduler's cycle line in its debug mode", "Scheduler start cycles" in text,
              text[-200:])
        text = cli(sock, "peripherals", 1.5)
        check("peripheral list puts a gyro chip and its accelerometer on the chip's SPI bus",
              "gyro 1: MPU6000* on SPI1\r\n" in text and "acc: MPU6000 on SPI1\r\n" in text,
              text[text.find("gyro 1:"):][:200])
        if gps:
            check("peripheral list stars no function on a port that nothing opened",
                  "serial UART3: gps\r\n" in text, text[:300])
            text_set = cli(sock, "feature GPS")
            check("GPS feature set for the command line facts", "Enabled GPS" in text_set, text_set[-80:])
        if flow:
            check("peripheral list stars the flow module that opened its port",
                  "serial UART4: opticalflow*\r\n" in text, text[:300])
        if log:
            check("peripheral list stars no flight log on its port before a log starts",
                  "serial UART6: blackbox\r\n" in text, text[:300])
            text_set = cli(sock, "set blackbox_mode = ALWAYS")
            check("log from the start set for the command line facts", "blackbox_mode set to ALWAYS" in text_set,
                  text_set[-80:])
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    proc, sock = start(image, store)
    try:
        time.sleep(3.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        text = cli(sock, "peripherals", 1.5)
        if gps:
            check("peripheral list stars the GPS on the port that it opened", "serial UART3: gps*\r\n" in text,
                  text[:300])
        if log:
            check("peripheral list stars the flight log on its port while a log is open",
                  "serial UART6: blackbox*\r\n" in text, text[:300])
            check("peripheral list keeps the MSP star on this session's port beside that log",
                  re.search(r"serial UART1: [^\r\n]*msp[^\r\n,]*\*", text) is not None, text[:300])
    finally:
        stop(proc)
        sock.close()


def status_request_checks(image, work):
    """MSP writes sent in one burst with an extended status request, over a configuration store of their own: the
    status answers with the PID and rate profiles just selected, the MSP arming block just set, and the reboot
    requirement an RC smoothing cutoff change just raised."""
    proc, sock = start(image, os.path.join(work, "status-request.bin"))

    def frame(cmd, payload=b""):
        check = len(payload) ^ cmd
        for b in payload:
            check ^= b
        return b"$M<" + bytes([len(payload), cmd]) + payload + bytes([check])

    def status_after(cmd, payload):
        sock.sendall(frame(cmd, payload) + frame(150))
        data, replies = read_all(sock, 0.5), []
        while len(data) >= 6 and data[:3] == b"$M>" and len(data) >= 6 + data[3]:
            replies.append((data[4], data[5:5 + data[3]]))
            data = data[6 + data[3]:]
        return replies[1][1] if len(replies) == 2 and replies[1][0] == 150 else b""

    def arming_bits(status):
        if len(status) < 17 or len(status) < 21 + status[15]:
            return None
        at = 17 + status[15]
        return int.from_bytes(status[at:at + 4], "little")
    try:
        time.sleep(2.5)
        status = status_after(210, bytes([1]))
        check("extended status in the same burst as a PID profile selection reads that profile",
              len(status) > 10 and status[10] == 1, status.hex())
        status = status_after(210, bytes([0x82]))
        check("extended status in the same burst as a rate profile selection reads that profile",
              len(status) > 14 and status[14] == 2, status.hex())
        bits = arming_bits(status_after(99, bytes([1, 0])))
        check("extended status in the same burst as an MSP arming block reads that block",
              bits is not None and bits >> 16 & 1 == 1, repr(bits))
        rx = bytearray(msp(sock, 44) or b"")
        if len(rx) > 25:
            rx[25] = (rx[25] + 7) & 0xFF
        status = status_after(45, bytes(rx))
        bits = arming_bits(status)
        check("extended status in the same burst as an RC smoothing cutoff change reads a reboot required",
              len(status) >= 6 and status[-6] == 1 and bits is not None and bits >> 21 & 1 == 1, status.hex())
    finally:
        stop(proc)
        sock.close()


def activity_led_checks(image, work):
    """The status LEDs' activity signals in the host's pin log, each LED lit by a low level. The second LED toggles
    each 150 ms while a GPS fix has enough satellites, and goes on and off around a compass's start. The first LED
    is on while serial passthrough moves bytes. GPS solutions come over MSP, the compass is the simulator's, and
    passthrough goes to the GPS port."""
    if not contains("GPS"):
        return
    store = os.path.join(work, "activity-led-eeprom.bin")
    log = os.path.join(work, "activity-led-pins.txt")
    first, second = "B05", "C14"
    logging = {"ADAFLIGHT_PIN_LOG": log, "ADAFLIGHT_PIN_LOG_PINS": ",".join((first, second))}
    if os.path.exists(store):
        os.remove(store)

    def changes(pin):
        try:
            with open(log) as f:
                lines = [line.split() for line in f.read().splitlines()]
        except OSError:
            lines = []
        return [(int(l[0]), int(l[3])) for l in lines if len(l) == 4 and l[1] == "pin" and l[2] == pin]

    def configure(*lines):
        proc, sock = start(image, store)
        try:
            time.sleep(2.0)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            replies = [cli(sock, line) for line in lines]
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
            return replies
        finally:
            stop(proc)
            sock.close()

    def solutions(sock, satellites, count):
        """Raw GPS solutions over MSP each 100 ms, with a fix. Returns the second LED's changes over them."""
        before = len(changes(second))
        for _ in range(count):
            sock.sendall(msp_frame(201, struct.pack("<BBiiHH", 1, satellites, 401234567, -1052345678, 1650, 345)))
            time.sleep(0.1)
        seen = changes(second)[before:]
        read_all(sock, 0.3)
        return seen

    replies = configure("feature GPS", "set gps_provider = MSP", f"resource LED 2 {second}")
    check("activity LED checks have a GPS over MSP and a pin for the second LED",
          "gps_provider set to MSP" in replies[1] and f"Resource is set to {second}" in replies[2], repr(replies))
    for stale in (log,):
        if os.path.exists(stale):
            os.remove(stale)
    proc, sock = start(image, store, logging)
    try:
        time.sleep(4.0)
        # Each toggle lights that LED, and the next modes step, with no level mode on, turns it off again.
        seen = solutions(sock, 12, 25)
        lit = [ms for ms, v in seen if v == 0]
        gaps = [b - a for a, b in zip(lit, lit[1:])]
        check("a GPS fix with twelve satellites toggles the second LED each 150 ms",
              len(gaps) >= 8 and all(130 <= g <= 230 for g in gaps), repr(seen[:12]))
        solutions(sock, 5, 5)
        seen = solutions(sock, 5, 15)
        check("a GPS fix with five satellites leaves the second LED alone", seen == [], repr(seen[:6]))
    finally:
        stop(proc)
        sock.close()
    # A compass's start: the simulator link gives the image its virtual compass.
    if os.path.exists(log):
        os.remove(log)
    proc, sock = start(image, store, dict(logging, ADAFLIGHT_SIMULATOR="gazebo,127.0.0.1"))
    try:
        time.sleep(4.0)
        seen = [v for _, v in changes(second)]
        check("a compass's start lights the second LED before the boot flashes", seen[:14] == [0, 1] * 7, repr(seen[:16]))
        if contains("Compass"):
            names = msp(sock, 116) or b""
            check("box names offer MAG with the simulator's compass", b";MAG;" in names, repr(names[:120]))
    finally:
        stop(proc)
        sock.close()
    # Serial passthrough to the GPS port: the first LED is on while bytes move, and still otherwise.
    replies = configure("set gps_provider = NMEA", "set gps_uart = UART4")
    check("activity LED checks have a GPS port for passthrough", "gps_uart set to UART4" in replies[1], repr(replies))
    if os.path.exists(log):
        os.remove(log)
    proc, sock = start(image, store, logging)
    uart4 = None
    try:
        time.sleep(2.5)
        uart4 = socket.create_connection(("127.0.0.1", GPS_PORT), timeout=1)
        uart4.settimeout(0.3)
        started = msp(sock, 245, bytes([0xFD, 54]))
        read_all(uart4, 0.5)
        time.sleep(1.2)
        before = len(changes(first))
        time.sleep(1.2)
        idle = changes(first)[before:]
        for k in range(3):
            sock.sendall(b"to the module\r\n")
            collect(uart4, b"\r\n", 2.0)
            time.sleep(0.2)
        for k in range(2):
            uart4.sendall(b"$GPTXT,from the module*00\r\n")
            collect(sock, b"*00\r\n", 2.0)
            time.sleep(0.2)
        moved = [v for _, v in changes(first)[before + len(idle):]]
        check("serial passthrough leaves the first LED still without bytes", started == b"\x01" and idle == [],
              repr((started, idle)))
        check("serial passthrough lights the first LED while bytes move, each way",
              len(moved) >= 10 and moved == [0, 1] * (len(moved) // 2), repr(moved[:16]))
    finally:
        stop(proc)
        sock.close()
        if uart4 is not None:
            uart4.close()


def huffman_decode(coded, count):
    """The first bytes of a Huffman coded flash read, by the code table of the core's source."""
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "core", "src", "adaflight-huffman_table.adb")
    with open(path) as f:
        entries = re.findall(r"(\d+) => \(Len =>\s*(\d+), Code => 16#([0-9A-F]+)#\)", f.read())
    codes = {(int(length), int(code, 16) >> (12 - int(length))): int(symbol) for symbol, length, code in entries}
    out, value, length = [], 0, 0
    for byte in coded:
        for bit in range(7, -1, -1):
            value, length = value << 1 | byte >> bit & 1, length + 1
            if (length, value) in codes:
                out.append(codes[(length, value)])
                value, length = 0, 0
                if len(out) == count:
                    return bytes(out)
    return bytes(out)


def gps_frame_source_checks(image, work):
    """CRSF GPS frames at the receiver port, over a configuration store of its own. The port gets them for GPS
    solutions over MSP, in the raw form and in an MSP GPS sensor's form, and for a virtual GPS under the simulator
    link. Extended GPS frames arrive after a speed negotiation. After three frames with a wrong checksum, GPS frames
    arrive without extended GPS frames."""
    if not contains("GPS"):
        return
    store = os.path.join(work, "gps-frame-source.bin")
    if os.path.exists(store):
        os.remove(store)

    def set_up(*lines):
        proc, sock = start(image, store)
        try:
            time.sleep(2.0)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            replies = [cli(sock, line) for line in lines]
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
            return replies
        finally:
            stop(proc)
            sock.close()

    def gps_frames(receiver, send, count):
        """How many GPS frames reach the receiver port over count solutions, one each 100 ms."""
        before = receiver.frames.get(0x02, 0)
        for index in range(count):
            send(index)
            time.sleep(0.1)
        time.sleep(0.5)
        return receiver.frames.get(0x02, 0) - before

    replies = set_up("feature GPS", "feature TELEMETRY", "set gps_provider = MSP", "set rx_uart = UART3",
                     "set crsf_use_negotiated_baud = ON")
    check("GPS frame checks have a GPS over MSP and a receiver port",
          "gps_provider set to MSP" in replies[2] and "rx_uart set to UART3" in replies[3], repr(replies))
    check("GPS frame checks have a receiver port that takes a negotiated speed",
          "crsf_use_negotiated_baud set to ON" in replies[4], repr(replies[4]))
    proc, sock = start(image, store)
    receiver = Receiver()
    receiver.start()
    try:
        time.sleep(4.0)
        gps_frames(receiver, lambda index: None, 10)
        check("the receiver port gets frames and no GPS frame before a solution",
              receiver.frames.get(0x02, 0) == 0 and sum(receiver.frames.values()) > 0, repr(dict(receiver.frames)))
        raw = gps_frames(receiver, lambda index: sock.sendall(msp_frame(
            201, struct.pack("<BBiiHH", 1, 12, 401234567 + index, -1052345678, 1650, 345))), 20)
        read_all(sock, 0.3)
        check("the receiver port gets GPS frames for raw GPS solutions over MSP", raw > 5,
              repr((raw, dict(receiver.frames))))

        def sensor(index):
            payload = struct.pack("<BHIBBHHHHiiiiiiHHHBBBBB", 0, 2300, 123456789 + 100 * index, 3, 14, 120, 180, 25,
                                  135, -1052000000, 400500000, 170050, 300, 400, -10, 12345, 0, 2026, 11, 10, 9, 0, 0)
            body = bytes([0]) + (0x1F03).to_bytes(2, "little") + len(payload).to_bytes(2, "little") + payload
            sock.sendall(b"$X<" + body + bytes([crc8(body)]))
        sensed = gps_frames(receiver, sensor, 20)
        read_all(sock, 0.3)
        check("the receiver port gets GPS frames for an MSP GPS sensor's solutions", sensed > 5,
              repr((sensed, dict(receiver.frames))))

        def extended_frames(count):
            """How many extended GPS frames and GPS frames reach the receiver port over count raw solutions."""
            before = receiver.frames.get(0x06, 0)
            plain = gps_frames(receiver, lambda index: sock.sendall(msp_frame(
                201, struct.pack("<BBiiHH", 1, 12, 401300000 + index, -1052345678, 1650, 345))), count)
            read_all(sock, 0.3)
            return receiver.frames.get(0x06, 0) - before, plain
        check("no extended GPS frame reaches the receiver port before a speed negotiation",
              receiver.frames.get(0x06, 0) == 0 and receiver.frames.get(0x32, 0) == 0, repr(dict(receiver.frames)))
        receiver.outbox.append(crsf_speed_proposal(1, 400000))
        time.sleep(0.5)
        extended, plain = extended_frames(20)
        check("a speed proposal gets one response, and extended GPS frames follow it beside GPS frames",
              receiver.frames.get(0x32, 0) == 1 and extended > 5 and plain > 5,
              repr((extended, plain, dict(receiver.frames))))
        gps_frames(receiver, sensor, 20)
        read_all(sock, 0.3)
        payload = receiver.last.get(0x06, b"")
        accuracy = struct.unpack(">7xH4x2H", payload[:17]) if len(payload) >= 17 else ()
        check("an extended GPS frame has an MSP GPS sensor's speed, horizontal and vertical accuracy",
              accuracy == (25, 120, 180), repr((accuracy, payload.hex())))
        channels = crsf_frame(receiver.channels)
        receiver.outbox.append((channels[:-1] + bytes([channels[-1] ^ 0xFF])) * 3)
        time.sleep(0.5)
        extended, plain = extended_frames(20)
        check("GPS frames arrive without extended GPS frames after three frames with a wrong checksum",
              extended == 0 and plain > 5, repr((extended, plain, dict(receiver.frames))))
        receiver.outbox.append(crsf_speed_proposal(1, 400000))
        time.sleep(0.5)
        extended, plain = extended_frames(20)
        check("extended GPS frames return after a second speed proposal",
              receiver.frames.get(0x32, 0) == 2 and extended > 5 and plain > 5,
              repr((extended, plain, dict(receiver.frames))))
    finally:
        receiver.stop.set()
        stop(proc)
        sock.close()
    replies = set_up("set gps_provider = VIRTUAL")
    check("GPS frame checks have a virtual GPS", "gps_provider set to VIRTUAL" in replies[0], repr(replies))
    proc, sock = start(image, store, {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"})
    receiver = Receiver()
    feed = RateFeed()
    feed.place = (-105.25, 40.0, 1600.0)
    receiver.start()
    feed.start()
    try:
        time.sleep(4.0)
        virtual = gps_frames(receiver, lambda index: None, 20)
        check("the receiver port gets GPS frames for a virtual GPS", virtual > 5,
              repr((virtual, dict(receiver.frames))))
    finally:
        feed.stop.set()
        receiver.stop.set()
        stop(proc)
        sock.close()


def crsf_sensor_checks(image, work):
    """CRSF barometer and compass frames at the receiver port, over a configuration store of its own. The simulator link
    feeds both sensors: air pressure at 1000 m and the field of a level craft. A climb to 1050 m then shows in the
    barometer altitude frame, which counts from sea level, since that link's barometer has no ground calibration."""
    if not contains("Barometer") or not contains("Compass"):
        return
    store = os.path.join(work, "crsf-sensors.bin")
    if os.path.exists(store):
        os.remove(store)
    proc, sock = start(image, store)
    try:
        time.sleep(2.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("feature TELEMETRY", "set rx_uart = UART3")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("CRSF sensor checks have a receiver port", "rx_uart set to UART3" in replies[1], repr(replies))
    proc, sock = start(image, store, {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"})
    receiver, feed = Receiver(), RateFeed()
    feed.place = (0.0, 0.0, 1000.0)
    pascals = 101325.0 * (1.0 - 2.25577e-5 * 1000.0) ** 5.25588
    receiver.start()
    feed.start()
    try:
        time.sleep(7.0)
        reply = msp(sock, 102) or b""
        field = struct.unpack("<3h", reply[12:18]) if len(reply) >= 18 else ()
        baro = struct.unpack(">2i", receiver.last.get(0x11, bytes(8)))
        mag = struct.unpack(">3h", receiver.last.get(0x12, bytes(6)))
        seen = repr((baro, mag, field, dict(receiver.frames)))
        check("a CRSF barometer frame has air pressure and temperature",
              abs(baro[0] - pascals) <= 1 and baro[1] == 2500, seen)
        check("a CRSF compass frame has three times the compass's field",
              any(field) and all(abs(m - 3 * f) <= 3 for m, f in zip(mag, field)), seen)
        low = int.from_bytes(receiver.last.get(0x09, bytes(3))[:2], "big") - 10000
        feed.place = (0.0, 0.0, 1050.0)
        time.sleep(3.0)
        high = int.from_bytes(receiver.last.get(0x09, bytes(3))[:2], "big") - 10000
        check("a CRSF barometer altitude frame follows a climb from 1000 m to 1050 m, in decimeters",
              abs(low - 10000) <= 20 and abs(high - 10500) <= 20, repr((low, high)))
    finally:
        feed.stop.set()
        receiver.stop.set()
        stop(proc)
        sock.close()


def flash_read_checks(image, store, chip):
    """MSP flash reads of a chip that has a flight log, against the chip's image: a plain read, one cut to the
    reply's room, a legacy read, reads at and past the volume's end, and the log read back in Huffman coded
    replies."""
    proc, sock = start(image, store, {"ADAFLIGHT_FLASH_IMAGE": chip})
    replies = {}
    pieces = []
    try:
        time.sleep(2.5)
        summary = msp(sock, 70)
        size = int.from_bytes(summary[5:9], "little") if summary and len(summary) == 13 else 0
        used = int.from_bytes(summary[9:13], "little") if summary and len(summary) == 13 else 0
        replies["plain"] = msp(sock, 71, struct.pack("<IH", 0, 300))
        replies["cut"] = msp(sock, 71, struct.pack("<IHB", 100, 4096, 0))
        replies["legacy"] = msp(sock, 71, struct.pack("<I", 16))
        replies["end"] = msp(sock, 71, struct.pack("<IH", max(size, 10) - 10, 100))
        replies["past"] = msp(sock, 71, struct.pack("<IHB", size, 100, 1))
        at = 0
        while at < min(used, 6000) and len(pieces) < 60:
            reply = msp(sock, 71, struct.pack("<IHB", at, 4096, 1))
            if reply is None or len(reply) < 9 or int.from_bytes(reply[7:9], "little") == 0:
                break
            pieces.append((at, reply))
            at += int.from_bytes(reply[7:9], "little")
    finally:
        stop(proc)
        sock.close()
    with open(chip, "rb") as f:
        content = f.read()

    def plain(reply, address):
        """A plain reply's bytes when its address, count and method are in order."""
        if reply is None or len(reply) < 7 or int.from_bytes(reply[:4], "little") != address or reply[6] != 0:
            return None
        count = int.from_bytes(reply[4:6], "little")
        return reply[7:] if len(reply) == 7 + count else None

    got = plain(replies["plain"], 0)
    check("MSP flash read gives the chip's bytes", size == len(content) and got == content[:300],
          repr((size, got[:20] if got else replies["plain"])))
    got = plain(replies["cut"], 100)
    check("MSP flash read cuts a read to its reply's room", got == content[100:596], repr(len(got) if got else got))
    reply = replies["legacy"]
    check("MSP flash read answers the short form with 128 bytes",
          reply is not None and reply == struct.pack("<I", 16) + content[16:144], repr(reply[:12] if reply else reply))
    got = plain(replies["end"], size - 10)
    check("MSP flash read stops at the volume's end", size >= 10 and got == content[size - 10:], repr(got))
    reply = replies["past"]
    check("MSP flash read past the volume's end is an empty coded reply",
          reply == struct.pack("<IHBH", size, 2, 1, 0), repr(reply))
    whole = b""
    in_order = True
    for at, reply in pieces:
        coded = int.from_bytes(reply[7:9], "little")
        in_order = (in_order and int.from_bytes(reply[:4], "little") == at and reply[6] == 1
                    and len(reply) == 7 + int.from_bytes(reply[4:6], "little"))
        whole += huffman_decode(reply[9:], coded)
    check("MSP flash reads with compression give the log back",
          in_order and len(whole) >= min(used, 6000) > 0 and whole == content[:len(whole)],
          repr((in_order, used, len(whole), len(pieces))))


def nand_flash_checks(image, work):
    """A W25N01G NAND chip in the flash chip's place, as an image of 128 MB over a store of its own: its geometry
    and partitions, an erase that clears its filesystem blocks and leaves its bad block management blocks, a
    flight log written through its page buffer, reads that stop at a page's end, empty replies from a chip that
    stays busy after a page read, and the failure flashes when a block erase does not end."""
    store = os.path.join(work, "nand-eeprom.bin")
    chip = os.path.join(work, "nand.img")
    log = os.path.join(work, "nand-pins.txt")
    block = 131072
    for stale in (store, log):
        if os.path.exists(stale):
            os.remove(stale)
    with open(chip, "wb") as f:
        for _ in range(128):
            f.write(b"\xff" * (1024 * 1024))
        f.seek(0)
        f.write(b"U" * (6 * block))
        for at, text in ((1002 * block + 100, b"old data in the last block"), (1003 * block, b"bad block marks")):
            f.seek(at)
            f.write(text)

    def summary_of(sock):
        reply = msp(sock, 70)
        if reply is None or len(reply) != 13:
            return None
        return reply[0], int.from_bytes(reply[1:5], "little"), int.from_bytes(reply[5:9], "little"), \
            int.from_bytes(reply[9:13], "little")

    def image_bytes(at, count):
        with open(chip, "rb") as f:
            f.seek(at)
            return f.read(count)

    proc, sock = start(image, store, {"ADAFLIGHT_FLASH_IMAGE": chip})
    try:
        time.sleep(2.5)
        first = summary_of(sock)
        check("MSP flash summary sizes a NAND chip's filesystem partition",
              first is not None and first[0] == 3 and first[1] == 1003 and first[2] == 1003 * block, repr(first))
        check("a NAND chip with old data in six blocks starts after them",
              first is not None and first[3] == 6 * block, repr(first))
        sock.sendall(b"#")
        read_all(sock, 0.8)
        text = cli(sock, "flash_info", 1.5)
        check("flash_info names a NAND chip's geometry",
              "sectors=1024, sectorSize=131072, pagesPerSector=64, pageSize=2048, totalSize=134217728" in text
              and "JEDEC ID=0x00efaa21" in text, text[-300:])
        check("flash_info lists a NAND chip's bad block management blocks and the filesystem's before them",
              "BBMGMT    1003 1023" in text and "FLASHFS   0 1002" in text and "FlashFS size=131465216" in text,
              text[-300:])
        text = cli(sock, "set blackbox_device = SPIFLASH")
        check("flight log device set to the NAND chip", "blackbox_device set to SPIFLASH" in text, text[-120:])
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    proc, sock = start(image, store, {"ADAFLIGHT_FLASH_IMAGE": chip})
    try:
        time.sleep(2.5)
        erased = msp(sock, 72)
        during = summary_of(sock)
        deadline = time.time() + 60.0
        after = summary_of(sock)
        while (after is None or after[0] != 3 or after[3] != 0) and time.time() < deadline:
            time.sleep(0.5)
            after = summary_of(sock)
        check("a NAND chip is not ready while its blocks are erased", during is not None and during[0] == 2,
              repr(during))
        check("MSP flash erase empties a NAND chip", erased is not None and after is not None and after[0] == 3
              and after[3] == 0, repr((erased, after)))
        sock.sendall(b"#")
        read_all(sock, 0.8)
        cli(sock, "set blackbox_mode = ALWAYS")
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("a NAND erase clears its filesystem blocks",
          image_bytes(0, 6 * block) == b"\xff" * (6 * block)
          and image_bytes(1002 * block + 100, 32) == b"\xff" * 32,
          repr((image_bytes(0, 8), image_bytes(5 * block, 8), image_bytes(1002 * block + 100, 8))))
    check("a NAND erase leaves its bad block management blocks", image_bytes(1003 * block, 15) == b"bad block marks",
          repr(image_bytes(1003 * block, 15)))
    replies = {}
    pieces = []
    text = ""
    proc, sock = start(image, store, {"ADAFLIGHT_FLASH_IMAGE": chip})
    try:
        deadline = time.time() + 24.0
        used = 0
        while used < 6144 and time.time() < deadline:
            now = summary_of(sock)
            used = now[3] if now else 0
            time.sleep(0.5)
        replies["plain"] = msp(sock, 71, struct.pack("<IH", 2000, 300))
        replies["whole"] = msp(sock, 71, struct.pack("<IH", 2048, 300))
        at = 0
        while at < 4500 and len(pieces) < 20:
            reply = msp(sock, 71, struct.pack("<IHB", at, 4096, 1))
            if reply is None or len(reply) < 9 or int.from_bytes(reply[7:9], "little") == 0:
                break
            pieces.append((at, reply))
            at += int.from_bytes(reply[7:9], "little")
        sock.sendall(b"#")
        read_all(sock, 0.8)
        text = cli(sock, "flash_read 2040 16", 1.5)
    finally:
        stop(proc)
        sock.close()
    content = image_bytes(0, 16384)
    check("NAND image starts with the log header",
          content.startswith(b"H Product:Blackbox flight data recorder by Nicholas Sherlock\n"), repr(content[:60]))
    check("MSP flash summary counts the log's bytes on a NAND chip", used >= 6144, repr(used))
    reply = replies["plain"]
    check("MSP flash read stops at a NAND page's end",
          reply is not None and reply[:7] == struct.pack("<IHB", 2000, 48, 0) and reply[7:] == content[2000:2048],
          repr(reply[:12] if reply else reply))
    reply = replies["whole"]
    check("MSP flash read from a NAND page's start gives all it asked for",
          reply is not None and reply[:7] == struct.pack("<IHB", 2048, 300, 0) and reply[7:] == content[2048:2348],
          repr(reply[:12] if reply else reply))
    whole = b""
    in_order = True
    for at, reply in pieces:
        coded = int.from_bytes(reply[7:9], "little")
        in_order = (in_order and int.from_bytes(reply[:4], "little") == at and reply[6] == 1
                    and len(reply) == 7 + int.from_bytes(reply[4:6], "little"))
        whole += huffman_decode(reply[9:], coded)
    check("MSP flash reads with compression cross a NAND page's end",
          in_order and len(whole) > 4096 and whole == content[:len(whole)], repr((in_order, len(whole), len(pieces))))
    check("flash_read crosses a NAND page's end",
          content[2040:2056].decode("ascii", "replace") in text, repr((text[-80:], content[2040:2056])))
    proc, sock = start(image, store, {"ADAFLIGHT_FLASH_IMAGE": chip, "ADAFLIGHT_FLASH_STUCK": "read"})
    try:
        time.sleep(2.5)
        plain = msp(sock, 71, struct.pack("<IH", 0, 300))
        coded = msp(sock, 71, struct.pack("<IHB", 0, 4096, 1))
        busy = summary_of(sock)
        check("a plain MSP flash read of a NAND chip that stays busy is empty",
              plain == struct.pack("<IHB", 0, 0, 0), repr(plain))
        check("a coded MSP flash read of a NAND chip that stays busy ends empty",
              coded == struct.pack("<IHBH", 0, 2, 1, 0), repr(coded))
        check("a NAND chip that stays busy is reported not ready", busy is not None and busy[0] == 2, repr(busy))
    finally:
        stop(proc)
        sock.close()
    led = "B05"

    def changes():
        try:
            with open(log) as f:
                lines = [line.split() for line in f.read().splitlines()]
        except OSError:
            lines = []
        return [int(l[0]) for l in lines if len(l) == 4 and l[1] == "pin" and l[2] == led]

    def beep_changes():
        try:
            with open(store + ".beeper.txt") as f:
                return [int(line.split(",")[0]) for line in f.read().splitlines() if "," in line]
        except OSError:
            return []

    proc, sock = start(image, store, {"ADAFLIGHT_FLASH_IMAGE": chip, "ADAFLIGHT_FLASH_STUCK": "erase",
                                      "ADAFLIGHT_PIN_LOG": log, "ADAFLIGHT_PIN_LOG_PINS": led})
    try:
        time.sleep(6.0)
        before = len(changes())
        beeps_before = len(beep_changes())
        erased = msp(sock, 72)
        time.sleep(9.5)
        times = changes()[before:]
        beep_times = beep_changes()[beeps_before:]
        beep_groups = [[]]
        for k, at in enumerate(beep_times):
            if k > 0 and at - beep_times[k - 1] > 420:
                beep_groups.append([])
            beep_groups[-1].append(at)
        groups = [[]]
        for k, at in enumerate(times):
            if k > 0 and at - times[k - 1] > 420:
                groups.append([])
            groups[-1].append(at)
        long_gaps = [b - a for a, b in zip(groups[1], groups[1][1:])] if len(groups) > 1 else []
        check("a NAND block erase that does not end gives five short failure flashes",
              erased is not None and len(groups) >= 2 and len(groups[0]) in (10, 11), repr([len(g) for g in groups]))
        check("the failure flashes then give the flash write failure's code as twelve long flashes",
              len(groups) >= 2 and len(groups[1]) == 24 and all(180 <= g <= 400 for g in long_gaps),
              repr(([len(g) for g in groups], long_gaps[:6])))
        check("the beeper sounds through the first half of each failure flash, five short and twelve long",
              len(beep_groups) >= 2 and len(beep_groups[0]) in (9, 10) and len(beep_groups[1]) == 24,
              repr([len(g) for g in beep_groups]))
        check("the failure flashes repeat before a reset", proc.poll() is None, repr(proc.poll()))
    finally:
        stop(proc)
        sock.close()


def failure_mode_checks(image, work):
    """The failure mode: a save to a configuration store that cannot be written, here a file made read-only,
    gives the store failure's code as six long flashes after five short ones, with a beep in each, ten times, and
    then the image ends as a restart into the bootloader does. Over a configuration store of its own."""
    store = os.path.join(work, "failure-eeprom.bin")
    log = os.path.join(work, "failure-pins.txt")
    led = "B05"
    for stale in (store, log, store + ".beeper.txt"):
        if os.path.exists(stale):
            os.chmod(stale, 0o644)
            os.remove(stale)

    def stamps(path, pin=None):
        try:
            with open(path) as f:
                lines = f.read().splitlines()
        except OSError:
            return []
        if pin is None:
            return [int(line.split(",")[0]) for line in lines if "," in line]
        fields = [line.split() for line in lines]
        return [int(l[0]) for l in fields if len(l) == 4 and l[1] == "pin" and l[2] == pin]

    def grouped(times):
        groups = [[]]
        for k, at in enumerate(times):
            if k > 0 and at - times[k - 1] > 420:
                groups.append([])
            groups[-1].append(at)
        return [len(g) for g in groups]

    code = None
    proc, sock = start(image, store, {"ADAFLIGHT_PIN_LOG": log, "ADAFLIGHT_PIN_LOG_PINS": led})
    try:
        time.sleep(6.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        cli(sock, "set debug_mode = GYRO_SCALED")
        os.chmod(store, 0o444)
        leds_before = len(stamps(log, led))
        beeps_before = len(stamps(store + ".beeper.txt"))
        sock.sendall(b"save\r\n")
        answer = read_all(sock, 3.0)
        try:
            code = proc.wait(timeout=75)
        except subprocess.TimeoutExpired:
            code = None
    finally:
        stop(proc)
        sock.close()
        os.chmod(store, 0o644)
    leds = grouped(stamps(log, led)[leds_before:])
    beeps = grouped(stamps(store + ".beeper.txt")[beeps_before:])
    check("a save to a store that cannot be written flashes its failure code ten times",
          len(leds) == 20 and all(s in (10, 11) for s in leds[0::2]) and all(s == 12 for s in leds[1::2]),
          repr(leds))
    check("each of those flashes has its beep",
          len(beeps) == 20 and all(s in (9, 10) for s in beeps[0::2]) and all(s == 12 for s in beeps[1::2]),
          repr(beeps))
    check("the failure mode ends in a restart into the bootloader", code == 2, repr(code))
    check("a save to such a store is echoed and gets no answer", answer == b"save\r\n", repr(answer))


def hott_checks(image, work):
    """HoTT telemetry on UART3: a receiver's two request bytes for the electric air module get its message of 44
    bytes and a checksum, a byte per telemetry task run; a request for the GPS module gets none without a GPS; and
    bytes that arrive while an answer goes out are dropped. Over a configuration store of its own."""
    if not built("HoTT_Telemetry"):
        return
    store = os.path.join(work, "hott-eeprom.bin")
    if os.path.exists(store):
        os.remove(store)
    proc, sock = start(image, store)
    try:
        time.sleep(2.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("feature TELEMETRY", "set telemetry_1_protocol = HOTT",
                                                "set telemetry_1_uart = UART3")]
        options = cli(sock, "options")
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("HoTT telemetry set on UART3",
          "telemetry_1_protocol set to HOTT" in replies[1] and "telemetry_1_uart set to UART3" in replies[2],
          repr(replies))
    check("options list the HoTT telemetry", "12302" in options.split(), options[-120:])
    proc, sock = start(image, store)
    try:
        time.sleep(3.0)
        link = socket.create_connection(("127.0.0.1", RX_PORT), timeout=1)
        link.settimeout(0.3)
        read_all(link, 0.5)
        link.sendall(bytes([0x80, 0x8E]))
        message = read_all(link, 1.2)
        check("a request for the electric air module gets its message and checksum",
              len(message) == 45 and message[0] == 0x7C and message[1] == 0x8E and message[43] == 0x7D
              and message[44] == sum(message[:44]) & 0xFF, repr((len(message), message[:4].hex(), message[-3:].hex())))
        altitude = message[26] | message[27] << 8 if len(message) == 45 else None
        check("its altitude field is near the 500 m offset of the ground",
              altitude is not None and 495 <= altitude <= 505, repr(altitude))
        link.sendall(bytes([0x80, 0x8A]))
        none = read_all(link, 0.8)
        check("a request for the GPS module gets no answer without a GPS", none == b"", repr(none[:8]))
        link.sendall(bytes([0x80, 0x8E]))
        time.sleep(0.06)
        link.sendall(bytes([0x80, 0x8E]))
        both = read_all(link, 1.5)
        check("a request that arrives while an answer goes out is dropped",
              len(both) == 45 and both[44] == sum(both[:44]) & 0xFF, repr(len(both)))
        link.close()
    finally:
        stop(proc)
        sock.close()


def hott_menu_checks(image, work):
    """HoTT text mode as a menu display, on UART3 with the MSP receiver for sticks and an arm switch. A text mode
    request opens the menu on the text screen, buttons move the cursor and edit, set leaves with a save, previous
    opens the menu again, and the text mode's end leaves with a save. An armed craft gets no menu. A menu that
    sticks open on the silent HoTT display stays, shows in a later text mode and leaves at its end. After a text
    mode session the menu stick command still moves the menu to the OSD, where set leaves it. Before any of it, a
    store without a HoTT port has no HoTT display. Over a configuration store of its own."""
    if not (built("HoTT_Telemetry") and built("Menus")):
        return
    store = os.path.join(work, "hott-menu-eeprom.bin")
    screen_file = store + ".osd.txt"
    for path in (store, screen_file):
        if os.path.exists(path):
            os.remove(path)
    proc, sock = start(image, store)
    try:
        time.sleep(2.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("feature TELEMETRY", "feature RX_MSP", "feature OSD",
                                                "set osd_displayport_device = MAX7456", "set vcd_video_system = PAL",
                                                "aux 0 0 0 1700 2100 0 0")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("HoTT menu checks have the MSP receiver, an OSD and an arm switch",
          "RX_MSP" in replies[1] and "osd_displayport_device set to MAX7456" in replies[3]
          and "aux 0 0 0 1700" in replies[5], repr(replies))
    rest = [1500, 1500, 1000, 1500, 1000, 1000, 1500, 1500]
    arm_on = [1500, 1500, 1000, 1500, 1800, 1000, 1500, 1500]
    gesture = [1500, 2000, 1500, 1000, 1000, 1000, 1500, 1500]
    nil, previous, set_button, decrease, increase, following = 0xF, 0x7, 0x9, 0xB, 0xD, 0xE
    menu_flag = 1 << 14
    proc, sock = start(image, store)
    link = None

    def run(seconds, channels=rest, request=None, want=0):
        """Raw RC frames at 50 Hz for that time, a request on the HoTT port after its first frames, and a status
        request each 200 ms. Returns that port's bytes and each status reply's armed flag and arming disable
        flags. Ends early once the wanted count of bytes arrived."""
        answer, inbox = b"", b""
        began = time.time()
        next_frame = next_status = began
        sent = request is None
        while time.time() < began + seconds and not (want and len(answer) >= want):
            now = time.time()
            if now >= next_frame:
                sock.sendall(msp_frame(200, struct.pack("<8H", *channels)))
                next_frame = now + 0.02
            if now >= next_status:
                sock.sendall(msp_frame(150))
                next_status = now + 0.2
            if not sent and now >= began + 0.05:
                link.sendall(request)
                sent = True
            for ready in select.select([sock] if link is None else [link, sock], [], [], 0.005)[0]:
                try:
                    chunk = ready.recv(8192)
                except OSError:
                    chunk = b""
                if ready is link:
                    answer += chunk
                else:
                    inbox += chunk
        statuses = []
        i = inbox.find(b"$M>")
        while 0 <= i and i + 6 <= len(inbox):
            size, cmd = inbox[i + 3], inbox[i + 4]
            body = inbox[i + 5:i + 5 + size]
            if cmd == 150 and len(body) == size >= 16 and size >= 21 + body[15]:
                at = 16 + body[15]
                statuses.append((bool(body[6] & 1), int.from_bytes(body[at + 1:at + 5], "little")))
            i = inbox.find(b"$M>", i + 5 + size)
        return answer, statuses

    def ask(button, channels=rest):
        """A text mode request with that button: its answer, then the statuses of the 300 ms after it."""
        answer, _ = run(1.5, channels, bytes([0x7F, 0xE0 | button]), want=173)
        return answer, run(0.3, channels)[1]

    def framed(answer):
        return (len(answer) == 173 and answer[0] == 0x7B and answer[171] == 0x7D
                and answer[172] == sum(answer[:172]) & 0xFF)

    def rows(answer):
        return [answer[3 + 21 * r:24 + 21 * r].decode("latin1") for r in range(8)] if framed(answer) else []

    def titled(answer):
        return bool(rows(answer)) and rows(answer)[0].strip() in ("-- QUICK --", "-- MAIN --")

    def blank(answer):
        return bool(rows(answer)) and all(row.strip(" \0") == "" for row in rows(answer))

    def cursor(answer):
        at = [r for r, row in enumerate(rows(answer)) if row.startswith(">")]
        return at[0] if len(at) == 1 else None

    def line(answer, label):
        """The value of the line with that label, up to the screen's last column, none without that line."""
        found = [row for row in rows(answer) if row[1:].startswith(label + " ")]
        return found[0][1 + len(label):].lstrip() if found else None

    def menu_open(statuses):
        return bool(statuses) and bool(statuses[-1][1] & menu_flag)

    def on_osd():
        """Whether the OSD's screen shows a menu's title, read up to three times past a file caught mid-write."""
        for _ in range(3):
            try:
                with open(screen_file) as f:
                    text = f.read()
            except OSError:
                text = ""
            if "-- QUICK --" in text or "-- MAIN --" in text:
                return True
            time.sleep(0.005)
        return False

    # Without a HoTT port the OSD is the menu's only display, so a held stick command leaves its menu there.
    try:
        time.sleep(3.0)
        run(1.0)
        seen = []
        for _ in range(25):
            run(0.1, gesture)
            seen.append(on_osd())
        shown = seen[seen.index(True):] if True in seen else []
        gaps = [k for k in range(len(shown) - 2) if not any(shown[k:k + 3])]
        check("without a HoTT port a held menu stick command leaves its menu on the OSD",
              len(shown) >= 12 and not gaps, repr(seen))
    finally:
        stop(proc)
        sock.close()
    proc, sock = start(image, store)
    try:
        time.sleep(2.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("set telemetry_1_protocol = HOTT", "set telemetry_1_uart = UART3")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("HoTT menu checks have HoTT on UART3",
          "telemetry_1_protocol set to HOTT" in replies[0] and "telemetry_1_uart set to UART3" in replies[1],
          repr(replies))
    if os.path.exists(screen_file):
        os.remove(screen_file)
    proc, sock = start(image, store)
    try:
        time.sleep(3.0)
        link = socket.create_connection(("127.0.0.1", RX_PORT), timeout=1)
        # The accelerometer calibrated, which arming on this store waits for.
        msp(sock, 205)
        _, before = run(1.0)
        first, _ = ask(nil)
        shown, statuses = ask(nil)
        check("a text mode request gets the text screen with its frame and checksum",
              framed(first) and first[1] == 0xE0, repr((len(first), first[:3].hex(), first[-2:].hex())))
        check("a text mode request opens the menu on the text screen",
              not menu_open(before) and titled(shown) and cursor(shown) == 1 and menu_open(statuses),
              repr((before[-1:], rows(shown)[:2], statuses[-1:])))
        ask(increase)
        down, _ = ask(nil)
        ask(decrease)
        up, _ = ask(nil)
        check("the increase and decrease buttons move the cursor down and up",
              cursor(down) == 2 and cursor(up) == 1, repr((cursor(down), cursor(up))))
        ask(increase)
        ask(following)
        edited, _ = ask(nil)
        ask(previous)
        back, _ = ask(nil)
        check("the next and previous buttons edit the line under the cursor",
              line(edited, "THR LIM") == "SCALE" and line(back, "THR LIM") == "OFF",
              repr((line(edited, "THR LIM"), line(back, "THR LIM"))))
        ask(following)
        left, statuses = ask(set_button)
        check("the set button leaves the menu with the screen cleared and its escape byte set",
              framed(left) and left[1] == 0x01 and blank(left) and not menu_open(statuses),
              repr((left[:3].hex(), rows(left)[:2], statuses[-1:])))
        again, statuses = ask(previous)
        check("the previous button opens the menu again after the set button",
              framed(again) and again[1] == 0xE0 and menu_open(statuses), repr((again[:3].hex(), statuses[-1:])))
        ask(increase)
        ask(increase)
        ask(previous)
        lowered, _ = ask(nil)
        check("an edit in the menu opened again shows on the text screen",
              line(lowered, "THR LIM") == "SCALE" and line(lowered, "THR LIM %") == "99",
              repr((line(lowered, "THR LIM"), line(lowered, "THR LIM %"))))
        message, _ = run(1.2, request=bytes([0x80, 0x8E]), want=45)
        _, statuses = run(1.5)
        check("the text mode's end leaves the menu",
              len(message) == 45 and message[0] == 0x7C and not menu_open(statuses),
              repr((len(message), statuses[-1:])))
        # The screen's escape byte is still set here, so a previous button asks for the menu again.
        run(3.0)
        _, statuses = run(4.0, arm_on)
        armed = bool(statuses) and statuses[-1][0]
        reopen, _ = ask(previous, arm_on)
        ask(nil, arm_on)
        refused, statuses = ask(nil, arm_on)
        check("an armed craft gets no menu from a text mode request",
              armed and bool(statuses) and statuses[-1][0] and framed(reopen) and reopen[1] == 0x01
              and blank(reopen) and framed(refused) and refused[1] == 0xE0 and blank(refused),
              repr((armed, statuses[-1:], reopen[:3].hex(), refused[:3].hex(), rows(refused)[:2])))
        _, statuses = run(2.0)
        disarmed = bool(statuses) and not statuses[-1][0]
        ask(nil)
        after, statuses = ask(nil)
        check("a text mode request opens the menu again after a disarm",
              disarmed and titled(after) and menu_open(statuses), repr((disarmed, rows(after)[:2], statuses[-1:])))
        run(1.2, request=bytes([0x80, 0x8E]), want=45)
        _, statuses = run(1.5)
        closed = not menu_open(statuses)
        # The HoTT display is still the menu's current one, so a short stick command opens the menu there with
        # no text mode to show it. A text mode that starts later shows it, and its end leaves it.
        run(0.3, gesture)
        _, statuses = run(1.5)
        stays = menu_open(statuses)
        late, statuses = ask(nil)
        run(1.2, request=bytes([0x80, 0x8E]), want=45)
        _, ended = run(1.5)
        check("a menu that sticks open on the silent HoTT display stays, shows in a later text mode and leaves at "
              "its end",
              closed and stays and not on_osd() and titled(late) and menu_open(statuses) and not menu_open(ended),
              repr((closed, stays, rows(late)[:2], statuses[-1:], ended[-1:])))
        # Held, that stick command moves the menu on to the OSD. No write of the configuration happens on the way.
        if os.path.exists(screen_file):
            os.remove(screen_file)
        written = os.stat(store).st_mtime_ns
        deadline = time.time() + 4.0
        moved = False
        while time.time() < deadline and not moved:
            run(0.1, gesture)
            moved = on_osd()
        _, statuses = run(0.6)
        check("after a text mode session the menu stick command moves the menu to the OSD without a save",
              not menu_open(ended) and moved and menu_open(statuses) and os.stat(store).st_mtime_ns == written,
              repr((ended[-1:], moved, statuses[-1:], os.stat(store).st_mtime_ns - written)))
        _, statuses = ask(set_button)
        check("the set button leaves a menu that shows on the OSD", not menu_open(statuses), repr(statuses[-1:]))
        link.close()
    finally:
        stop(proc)
        sock.close()
    proc, sock = start(image, store)
    try:
        time.sleep(2.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        kind, percent = cli(sock, "get throttle_limit_type"), cli(sock, "get throttle_limit_percent")
    finally:
        stop(proc)
        sock.close()
    check("both ways out of the menu saved their edits",
          "throttle_limit_type = SCALE" in kind and "throttle_limit_percent = 99" in percent,
          repr((kind[:60], percent[:60])))


def menu_live_config_checks(image, work):
    """Configuration writes while a menu is open: with a menu on the OSD, a craft name set over MSP and a setting
    changed in the command line are still there after the menu's next passes, and a save from that command line
    stores both. Over a configuration store of its own."""
    if not built("Menus"):
        return
    store = os.path.join(work, "menu-live-eeprom.bin")
    screen_file = store + ".osd.txt"
    for path in (store, screen_file):
        if os.path.exists(path):
            os.remove(path)
    proc, sock = start(image, store)
    try:
        time.sleep(2.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("feature RX_MSP", "feature OSD", "set osd_displayport_device = MAX7456",
                                                "set vcd_video_system = PAL")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    rest = [1500, 1500, 1000, 1500, 1000, 1000, 1500, 1500]
    gesture = [1500, 2000, 1500, 1000, 1000, 1000, 1500, 1500]

    def stream(sock, channels, seconds):
        deadline = time.time() + seconds
        while time.time() < deadline:
            sock.sendall(msp_frame(200, struct.pack("<8H", *channels)))
            time.sleep(0.02)
        read_all(sock, 0.3)

    proc, sock = start(image, store)
    try:
        time.sleep(3.0)
        stream(sock, rest, 1.0)
        stream(sock, gesture, 0.4)
        stream(sock, rest, 0.6)
        try:
            with open(screen_file) as f:
                screen = f.read()
        except OSError:
            screen = ""
        check("menu write checks have the MSP receiver, an OSD and a menu open on it",
              "RX_MSP" in replies[0] and "osd_displayport_device set to MAX7456" in replies[2]
              and ("-- QUICK --" in screen or "-- MAIN --" in screen), repr((replies, screen[:120])))
        msp(sock, 11, b"LIVENAME")
        time.sleep(0.6)
        name = msp(sock, 10)
        check("a craft name set over MSP stays while a menu is open", name == b"LIVENAME", repr(name))
        sock.sendall(b"#")
        read_all(sock, 0.8)
        cli(sock, "set small_angle = 33")
        time.sleep(0.6)
        angle = cli(sock, "get small_angle")
        check("a command line set stays while a menu is open", "small_angle = 33" in angle, repr(angle[:60]))
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    proc, sock = start(image, store)
    try:
        time.sleep(2.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        angle, name = cli(sock, "get small_angle"), cli(sock, "get craft_name")
    finally:
        stop(proc)
        sock.close()
    check("a save beside an open menu stores both writes",
          "small_angle = 33" in angle and "craft_name = LIVENAME" in name, repr((angle[:60], name[:60])))


class MenuSticks:
    """Sticks as keys for a menu on the OSD chip's screen, which the image writes beside its configuration store."""

    rest = [1500, 1500, 1000, 1500, 1000, 1000, 1500, 1500]
    keys = {"open": [1500, 2000, 1500, 1000, 1000, 1000, 1500, 1500], "down": [1500, 1000] + rest[2:],
            "right": [2000, 1500] + rest[2:], "left": [1000, 1500] + rest[2:]}

    def __init__(self, store):
        self.screen = store + ".osd.txt"

    def rows(self):
        """The OSD screen's rows, read again if the file is only partly written."""
        for _ in range(5):
            try:
                with open(self.screen) as f:
                    found = f.read().splitlines()
                if len(found) == 16:
                    return found
            except OSError:
                pass
            time.sleep(0.05)
        return []

    def press(self, sock, key):
        """One key for 160 ms, inside the menu's 250 ms repeat time."""
        for _ in range(8):
            sock.sendall(msp_frame(200, struct.pack("<8H", *self.keys[key])))
            time.sleep(0.02)
        rc_stream(sock, self.rest, 20)

    def choose(self, sock, label, key="right"):
        """Moves the cursor to the line with that whole label and presses a key there, right unless another is named.
        False if no line has that label."""
        for _ in range(14):
            if any(re.search(r">\s*" + re.escape(label) + r"(\s\s|\s*$)", row) for row in self.rows()):
                self.press(sock, key)
                return True
            self.press(sock, "down")
        return False

    def open(self, sock):
        """Opens the menu and returns its first page's title, or an empty text if none shows within about 4 s."""
        rc_stream(sock, self.rest, 50)
        self.press(sock, "open")
        for _ in range(10):
            for row in self.rows():
                if "-- QUICK --" in row or "-- MAIN --" in row:
                    return row.strip()
            rc_stream(sock, self.rest, 5)
        return ""

    def open_page(self, sock, *labels):
        path = (("MAIN",) if self.open(sock) == "-- QUICK --" else ()) + labels
        return all([self.choose(sock, label) for label in path])

    def value(self, label):
        found = [row.split(label, 1)[1].strip(" >") for row in self.rows() if label in row]
        return found[0] if found else None


def menu_storage_checks(image, work):
    """The on-screen menu's Blackbox and calibration pages, with sticks for keys. A flash chip that has 64 KB of data
    shows as ready with that much used, an erase from its page empties the chip, and mass storage mode starts from its
    page. An SD card shows as ready with its size, a log that starts after an erase has its header, and a barometer
    calibration starts again from its line. Over a configuration store of its own."""
    if not all([built(feature) for feature in ("Menus", "SD_Card", "Mass_Storage")]):
        return
    store = os.path.join(work, "menu-storage-eeprom.bin")
    chip, card = os.path.join(work, "menu-flash.img"), os.path.join(work, "menu-card.img")
    request = os.path.join(work, "menu-msc-request.txt")
    for path in (store, store + ".osd.txt", request):
        if os.path.exists(path):
            os.remove(path)
    size, used = 16 * 1024 * 1024, 64 * 1024
    with open(chip, "wb") as f:
        f.write(b"\x55" * used + b"\xff" * (size - used))
    fat16_image(card, 40960)
    sticks = MenuSticks(store)
    open_page, choose, value, rows = sticks.open_page, sticks.choose, sticks.value, sticks.rows

    def configure(*lines):
        proc, sock = start(image, store)
        try:
            time.sleep(2.0)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            replies = [cli(sock, line) for line in lines]
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        return replies

    replies = configure("feature RX_MSP", "feature OSD", "set osd_displayport_device = MAX7456",
                        "set vcd_video_system = PAL", "set blackbox_device = SPIFLASH",
                        "set acc_calibration = 0,0,0,1", "beeper -ALL", "beeper ON_USB",
                        "beeper BLACKBOX_ERASE")
    beeps = store + ".beeper.txt"
    if os.path.exists(beeps):
        os.remove(beeps)

    def beeped():
        return os.path.exists(beeps) and os.path.getsize(beeps) > 0

    check("menu storage checks have the MSP receiver, an OSD and a flash chip's log",
          "RX_MSP" in replies[0] and "osd_displayport_device set to MAX7456" in replies[2]
          and "blackbox_device set to SPIFLASH" in replies[4] and "acc_calibration set to 0,0,0,1" in replies[5],
          repr(replies))
    extra = {"ADAFLIGHT_FLASH_IMAGE": chip, "ADAFLIGHT_MASS_STORAGE_REQUEST": request}
    proc, sock = start(image, store, extra)
    try:
        time.sleep(3.0)
        reached = open_page(sock, "FEATURES", "BLACKBOX")
        shown = [value(label) for label in ("(STATUS)", "(USED)", "(FREE)")]
        check("the Blackbox page shows a flash chip ready with its used and free space",
              reached and shown == ["READY", "64KB", "16320KB"], repr((reached, shown, rows())))
        early = beeped()
        erased = choose(sock, "ERASE FLASH") and choose(sock, "YES")
        deadline = time.time() + 8.0
        left = None
        while time.time() < deadline:
            summary = msp(sock, 70)
            left = int.from_bytes(summary[9:13], "little") if summary and len(summary) == 13 else None
            if left == 0 and summary[0] & 1:
                break
            time.sleep(0.3)
        shown = value("(USED)")
        with open(chip, "rb") as f:
            head = f.read(used)
        check("a flash erase from the menu empties the chip", erased and left == 0 and head == b"\xff" * used,
              repr((erased, left, head[:16].hex())))
        check("the Blackbox page shows no space used after its erase", shown == "0KB", repr((shown, rows())))
        check("a beep follows the menu's flash erase", not early and until(beeped, bool, 3.0)[0], repr(early))
        asked = choose(sock, "USB MASS STORAGE")
        try:
            asked = asked and choose(sock, "YES")
        except OSError:
            pass    # The image can restart into mass storage mode during the key press.
        try:
            code = proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            code = None
        check("the menu restarts into mass storage mode", asked and code == 3 and os.path.exists(request),
              repr((asked, code, rows())))
    finally:
        stop(proc)
        sock.close()
    configure("set blackbox_device = SDCARD", "set pid_process_denom = 4")
    proc, sock = start(image, store, {"ADAFLIGHT_SD_IMAGE": card})
    try:
        time.sleep(3.0)
        reached = open_page(sock, "FEATURES", "BLACKBOX")
        shown = [value(label) for label in ("(STATUS)", "(USED)", "(FREE)")]
        check("the Blackbox page shows an SD card ready with its space",
              reached and shown[0] == "READY" and all(re.fullmatch(r"\d+MB", text or "") for text in shown[1:])
              and int(shown[2][:-2]) > 0 and sum(int(text[:-2]) for text in shown[1:]) in (19, 20),
              repr((reached, shown, rows())))
        check("the Blackbox page shows the PID loop's frequency, a quarter of the gyro's with a PID divider of 4",
              value("(PID FREQ)") == "250HZ", repr((value("(PID FREQ)"), rows())))
    finally:
        stop(proc)
        sock.close()
    configure("set blackbox_device = SPIFLASH", "set blackbox_mode = ALWAYS")
    proc, sock = start(image, store, extra)
    try:
        time.sleep(3.0)
        erased = open_page(sock, "FEATURES", "BLACKBOX") and choose(sock, "ERASE FLASH") and choose(sock, "YES")
        time.sleep(2.0)
    finally:
        stop(proc)
        sock.close()
    with open(chip, "rb") as f:
        head = f.read(16384)
    check("a log that starts after the menu's erase begins with its header",
          erased and head.startswith(b"H Product:"), repr((erased, head[:10])))
    times = [line for line in head.split(b"\n") if line.startswith((b"H looptime:", b"H pid_process_denom:"))]
    check("the log header names the gyro's sample time beside a PID divider of 4",
          times[:2] == [b"H looptime:1000", b"H pid_process_denom:4"], repr(times[:4]))
    if not contains("Barometer"):
        return
    proc, sock = start(image, store)
    try:
        time.sleep(6.0)
        reached = open_page(sock, "FC&FIRMWARE", "CALIBRATE")
        before = value("BARO")
        pressed = choose(sock, "BARO")
        seen = [value("BARO")]
        deadline = time.time() + 8.0
        while time.time() < deadline and "OK" not in (seen[-1] or ""):
            time.sleep(0.1)
            seen.append(value("BARO"))
        check("a barometer calibration from the menu starts again and ends",
              reached and before == "OK" and pressed and "WAIT" in seen and seen[-1] == "OK",
              repr((reached, before, pressed, sorted(set(map(str, seen))), rows())))
    finally:
        stop(proc)
        sock.close()


def menu_transmitter_checks(image, work):
    """The on-screen menu's SmartAudio and LED strip pages, with sticks for keys. A transmitter's channel shows on its
    page, and a new one goes to the transmitter and into the stored settings. A menu that opens during the start-up
    screen keeps its text. An LED strip that its page turns off goes dark and stays so, and lights again once its page
    turns it on. Over a configuration store of its own."""
    if not all([built(feature) for feature in ("Menus", "LED_Strip")]):
        return
    store = os.path.join(work, "menu-transmitter.bin")
    for path in (store, store + ".osd.txt", store + ".led.txt"):
        if os.path.exists(path):
            os.remove(path)
    sticks = MenuSticks(store)
    lines = ("feature RX_MSP", "feature OSD", "set osd_displayport_device = MAX7456", "set vcd_video_system = PAL",
             "set acc_calibration = 0,0,0,1", "beeper -ALL", "feature LED_STRIP", "led 0 0,0::C:2",
             "vtxtable bands 1", "vtxtable channels 8",
             "vtxtable band 1 RACEBAND R FACTORY 5658 5695 5732 5769 5806 5843 5880 5917",
             "vtxtable powerlevels 2", "vtxtable powervalues 0 1", "vtxtable powerlabels 25 200",
             "set vtx_uart = UART6", "set vtx_type = SMARTAUDIO", "set vtx_band = 1", "set vtx_channel = 1",
             "set vtx_power = 1")
    proc, sock = start(image, store)
    try:
        time.sleep(2.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in lines]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("menu transmitter checks have the MSP receiver, an OSD and a SmartAudio transmitter",
          "RX_MSP" in replies[0] and "osd_displayport_device set to MAX7456" in replies[2]
          and "vtx_type set to SMARTAUDIO" in replies[15], repr(replies))
    vtx = SmartAudio()
    proc, sock = start(image, store)
    vtx.start()
    try:
        answered = until(lambda: any(c == 1 for c, _ in vtx.commands), bool, 10.0)[0]
        time.sleep(1.5)
        reached = answered and sticks.open_page(sock, "FEATURES", "VTX")
        shown = [sticks.value(label) for label in ("BAND", "CHAN", "(FREQ)")]
        check("the SmartAudio page shows the transmitter's band, channel and frequency",
              reached and shown == ["RACEBAND", "1", "5658"], repr((answered, reached, shown, sticks.rows())))
        before = len(vtx.commands)
        saved = sticks.choose(sock, "CHAN") and sticks.choose(sock, "SAVE&EXIT") and sticks.choose(sock, "YES")
        sent = until(lambda: (3, 1) in vtx.commands[before:], bool, 6.0)[0]
        check("a channel saved on the SmartAudio page reaches the transmitter", saved and sent,
              repr((saved, vtx.commands[before:][-8:], sticks.rows())))
    finally:
        vtx.stop.set()
        stop(proc)
        sock.close()
    proc, sock = start(image, store)
    try:
        time.sleep(3.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        channel = cli(sock, "get vtx_channel")
        check("a channel saved on the SmartAudio page is stored", "vtx_channel = 2" in channel, repr(channel[:80]))
    finally:
        stop(proc)
        sock.close()

    def led():
        return ([line[2] for line in led_lines(store) if line[1] == "0"] or [None])[-1]

    proc, sock = start(image, store)
    try:
        splash = until(lambda: any("MENU:THR MID" in row for row in sticks.rows()), bool, 8.0)[0]
        title = sticks.open(sock)
        rc_stream(sock, sticks.rest, 250)
        check("a menu opened during the start-up screen keeps its text",
              splash and title and any(title in row for row in sticks.rows()), repr((splash, title, sticks.rows())))
        lit = until(led, lambda color: color == "FF0000", 8.0)
        path = (("MAIN",) if title == "-- QUICK --" else ()) + ("FEATURES", "LED STRIP")
        off = all([sticks.choose(sock, label) for label in path]) and sticks.choose(sock, "ENABLED", "left")
        off = off and sticks.value("ENABLED") == "NO" and sticks.choose(sock, "BACK")
        dark = until(led, lambda color: color == "000000", 4.0)
        rc_stream(sock, sticks.rest, 150)
        check("an LED strip that its menu page turns off goes dark and stays dark",
              lit[0] and off and dark[0] and led() == "000000", repr((lit, off, dark, led(), sticks.rows())))
        on = sticks.choose(sock, "LED STRIP") and sticks.value("ENABLED") == "NO"
        on = on and sticks.choose(sock, "ENABLED") and sticks.choose(sock, "BACK")
        again = until(led, lambda color: color == "FF0000", 6.0)
        check("an LED strip that its menu page turns on lights again", on and again[0],
              repr((on, again, sticks.rows())))
    finally:
        stop(proc)
        sock.close()


def menu_device_page_checks(image, work):
    """The on-screen menu's RTC6705 and MSP transmitter pages, with sticks for keys. Pit mode is set on an RTC6705's
    page and the menu is left with HoTT's set button: that transmitter loses power with pit mode on, and has it again
    with pit mode off. An MSP transmitter's page shows that transmitter's band, channel and frequency in its status
    line. Each over a configuration store of its own."""
    if not all([built(feature) for feature in ("Menus", "HoTT_Telemetry")]):
        return
    common = ("feature RX_MSP", "feature OSD", "set osd_displayport_device = MAX7456", "set vcd_video_system = PAL",
              "set acc_calibration = 0,0,0,1", "beeper -ALL")

    def configure(store, lines):
        for path in (store, store + ".osd.txt"):
            if os.path.exists(path):
                os.remove(path)
        proc, sock = start(image, store)
        try:
            time.sleep(2.0)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            replies = [cli(sock, line) for line in common + lines]
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
            return replies
        finally:
            stop(proc)
            sock.close()

    store = os.path.join(work, "menu-pit.bin")
    log = os.path.join(work, "menu-pit-pins.txt")
    if os.path.exists(log):
        os.remove(log)
    sticks = MenuSticks(store)
    replies = configure(store, ("feature TELEMETRY", "set telemetry_1_protocol = HOTT", "set telemetry_1_uart = UART3",
                                "resource VTX_CS 1 C13", "resource VTX_CLK 1 C14", "resource VTX_DATA 1 C15",
                                "resource VTX_POWER 1 B11", "vtxtable bands 1", "vtxtable channels 8",
                                "vtxtable band 1 RACEBAND R CUSTOM 5658 5695 5732 5769 5806 5843 5880 5917",
                                "vtxtable powerlevels 2", "vtxtable powervalues 1 2", "vtxtable powerlabels 25 200",
                                "set vtx_band = 1", "set vtx_channel = 1", "set vtx_power = 1"))
    check("menu pit mode checks have the MSP receiver, HoTT on UART3 and an RTC6705's pins",
          "RX_MSP" in replies[0] and "telemetry_1_protocol set to HOTT" in replies[7]
          and "Resource is set to B11" in replies[12], repr(replies))

    def powered():
        """Whether the transmitter's power pin was last driven low, which gives it power. None before any level."""
        try:
            with open(log) as f:
                levels = [line.split() for line in f.read().splitlines()]
        except OSError:
            levels = []
        levels = [line[3] for line in levels if len(line) == 4 and line[1] == "pin" and line[2] == "B11"]
        return levels[-1] == "0" if levels else None

    def set_pit(sock, link, key, shows):
        """Opens the transmitter's page, changes pit mode with that key, and leaves the menu with HoTT's set button.
        Returns whether each step was seen, and the pit mode line's value before that exit."""
        reached = sticks.open_page(sock, "FEATURES", "VTX") and any("--- VTX ---" in row for row in sticks.rows())
        turned = reached and sticks.choose(sock, "PIT", key)
        value = sticks.value("PIT")
        link.sendall(bytes([0x7F, 0xE9]))
        rc_stream(sock, sticks.rest, 25)
        closed = until(lambda: not any("--" in row for row in sticks.rows()), bool, 3.0)[0]
        return reached and turned and value == shows and closed, value

    proc, sock = start(image, store, extra={"ADAFLIGHT_PIN_LOG": log, "ADAFLIGHT_PIN_LOG_PINS": "B11"})
    link = None
    try:
        began = until(powered, bool, 8.0)[0]
        time.sleep(1.0)
        link = socket.create_connection(("127.0.0.1", RX_PORT), timeout=1)
        on = set_pit(sock, link, "right", "ON")
        dark = until(powered, lambda level: level is False, 4.0)
        check("an RTC6705 loses power after pit mode on and a menu exit with HoTT's set button",
              began and on[0] and dark[0], repr((began, on, dark, sticks.rows())))
        off = set_pit(sock, link, "left", "OFF")
        again = until(powered, bool, 4.0)
        check("an RTC6705 has power again after pit mode off and a menu exit with HoTT's set button",
              dark[0] and off[0] and again[0], repr((dark, off, again, sticks.rows())))
    finally:
        if link is not None:
            link.close()
        stop(proc)
        sock.close()

    store = os.path.join(work, "menu-msp-vtx.bin")
    sticks = MenuSticks(store)
    replies = configure(store, ("set vtx_type = MSP", "set vtx_uart = UART3", "vtxtable bands 1",
                                "vtxtable channels 8",
                                "vtxtable band 1 BOSCAM_A A FACTORY 5865 5845 5825 5805 5785 5765 5745 5725",
                                "vtxtable powerlevels 2", "vtxtable powervalues 25 200", "vtxtable powerlabels 25 200",
                                "set vtx_band = 1", "set vtx_channel = 1", "set vtx_power = 1"))
    check("menu transmitter status checks have an MSP transmitter on UART3",
          "vtx_type set to MSP" in replies[6] and "vtx_uart set to UART3" in replies[7], repr(replies))
    proc, sock = start(image, store)
    goggle = None
    try:
        time.sleep(3.0)
        goggle = socket.create_connection(("127.0.0.1", RX_PORT), timeout=1)
        goggle.settimeout(0.3)
        goggle.sendall(b"$M<\x00\x58\x58")
        answer = read_all(goggle, 0.6)
        reached = sticks.open_page(sock, "FEATURES", "VTX")
        rc_stream(sock, sticks.rest, 25)
        rows = sticks.rows()
        title = [k for k, row in enumerate(rows) if "- MSP -" in row]
        status = rows[title[0] + 1].strip() if title and title[0] + 1 < len(rows) else None
        check("an MSP transmitter's page shows its band, channel and frequency in its status line",
              reached and status is not None and "A1 5865" in status, repr((answer[:12], reached, status, rows)))
    finally:
        if goggle is not None:
            goggle.close()
        stop(proc)
        sock.close()


GYRO_CHIPS = (("MPU6000", 0x68, 8000, "8 kHz"), ("LSM6DSK320X", None, 8000, "8 kHz"), ("LSM6DSV32X", None, 8000, "8 kHz"),
              ("ICM20689", 0x98, 8000, "8 kHz"), ("ICM20602", 0x12, 8000, "8 kHz"), ("MPU9250", 0x71, 8000, "8 kHz"),
              ("BMI270", None, 3200, "3.2 kHz"), ("ICM42688P", 0x47, 8000, "8 kHz"), ("IIM42653", 0x56, 8000, "8 kHz"),
              ("ICM45686", 0xE9, 6400, "6.4 kHz"), ("LSM6DSO", None, 6664, "6.66 kHz"))


def gyro_chip_checks(image, work, chips=GYRO_CHIPS, turn=lambda v: v):
    """The board's gyro code over the host's gyro models, an MPU6000, an LSM6DSK320X, an LSM6DSV32X, an
    ICM-20689, an ICM-20602, an MPU9250, a BMI270, an ICM-42688-P, an IIM-42653, an ICM-45686 and an LSM6DSO in turn. The LSM6DSV family's two probes
    come first, and its start reads back every register it writes. The ICM-20689 driver finds both of its chips, and the
    MPU6500 driver then starts the ICM-20602 and the MPU9250, as the gyro detection's hardware code says. Each chip is found with
    its accelerometer, a register dump reads its identity where the dump's
    register holds one, the gyro task runs at the chip's rate, and the raw IMU reply reads the model's
    acceleration and, 8 s after the start, its rates. The attitude reply shows that acceleration's tilt. A
    model's data registers read zeros until the start wakes its sensors, which for the BMI270 takes its select
    pin's rise after a reset and its whole configuration file. The IIM-42653 and the LSM6DSV32X count 1024 for
    one g where the others count 2048, and the raw IMU reply reads each chip's own counts, so the same tilt
    shows from both. A chip's run is repeated once when its gyro task's rate is outside its band, since an
    image short of processor time runs that task slower. A board's gyro alignment turns the expected readings,
    and the tilt follows the turned acceleration. Over configuration stores of their own."""

    def near(values, wanted):
        return values is not None and all(abs(a - b) <= 2 for a, b in zip(values, wanted))

    rates_wanted = turn((164, 328, -492))

    for chip, identity, rate_hz, rate_text in chips:
        one_g = 1024 if chip in ("IIM42653", "LSM6DSV32X") else 2048
        acc_wanted = turn((one_g // 16, -(one_g // 8), one_g - one_g // 256))
        tilt_wanted = (round(10 * math.degrees(math.atan2(acc_wanted[1], acc_wanted[2]))),
                       round(-10 * math.degrees(math.atan2(acc_wanted[0], math.hypot(acc_wanted[1], acc_wanted[2])))))
        store = os.path.join(work, f"gyro-chip-{chip.lower()}-eeprom.bin")

        def run():
            """One start over the chip's model: its readings, its replies and its gyro task's rate."""
            if os.path.exists(store):
                os.remove(store)
            began = time.time()
            proc, sock = start(image, store, {"ADAFLIGHT_GYRO_CHIP": chip})

            def raw_imu():
                reply = msp(sock, 102)
                return struct.unpack("<9h", reply) if reply is not None and len(reply) == 18 else None

            try:
                time.sleep(max(0.0, began + 4.0 - time.time()))
                still = raw_imu()
                reply = msp(sock, 108)
                tilt = struct.unpack("<3h", reply)[:2] if reply is not None and len(reply) == 6 else None
                time.sleep(max(0.0, began + 10.5 - time.time()))
                turning = raw_imu()
                sock.sendall(b"#")
                read_all(sock, 0.8)
                status = cli(sock, "status")
                registers = cli(sock, "gyroregisters", wait=1.5)
                tasks = cli(sock, "tasks", wait=1.5)
            finally:
                stop(proc)
                sock.close()
            found = re.search(r"\(\s*GYRO\)\s+(\d+)", tasks)
            return still, tilt, turning, status, registers, tasks, int(found.group(1)) if found else None

        def in_band(value):
            return value is not None and 0.9 * rate_hz <= value <= 1.1 * rate_hz

        # An image short of processor time runs its gyro task below the chip's rate, so a rate outside its band
        # gets the run once more, and a rate that stays outside fails.
        readings = run()
        rates = [readings[6]]
        if not in_band(rates[0]):
            readings = run()
            rates.append(readings[6])
        still, tilt, turning, status, registers, tasks, _ = readings
        check(f"the board's gyro code finds the model's {chip} and its accelerometer",
              f"GYRO: (1) {chip} enabled" in status and f"ACC: {chip}" in status, repr(status[:400]))
        if identity is not None:
            check(f"a register dump reads the {chip}'s identity",
                  re.search(rf"WHO_AM_I\s+0x{identity:x}\b", registers, re.I) is not None, repr(registers[:200]))
        if chip == "ICM45686":
            check(f"a register dump reads the {chip} by its own register map",
                  "PWR_MGMT0" in registers and "(0x72)" in registers, repr(registers[:200]))
        if chip in ("MPU6000", "ICM20689", "ICM20602", "MPU9250"):
            check(f"its start writes the gyro's range to the {chip}",
                  re.search(r"GYRO_CONFIG\s+0x18\b", registers) is not None, repr(registers[:200]))
        check(f"the gyro task runs at the {chip}'s {rate_text}", in_band(rates[-1]), repr((rates, tasks[:200])))
        check(f"the raw IMU reply reads the {chip} model's acceleration with no rates at first",
              still is not None and near(still[:3], acc_wanted) and near(still[3:6], (0, 0, 0)), repr(still))
        check(f"the attitude reply shows the tilt of the {chip} model's acceleration",
              tilt is not None and all(abs(a - b) <= 4 for a, b in zip(tilt, tilt_wanted)), repr(tilt))
        check(f"the raw IMU reply reads the {chip} model's rates after their step",
              turning is not None and near(turning[:3], acc_wanted) and near(turning[3:6], rates_wanted),
              repr(turning))


def arming_flags(sock):
    """The arming disable flags of the MSP status reply, none without a whole reply."""
    status = msp(sock, 150)
    if status is None or len(status) < 21 + status[15]:
        return None
    at = 16 + status[15]
    return int.from_bytes(status[at + 1:at + 5], "little")


def wired_receiver_run(image, store, setup, env):
    """A wired receiver's run over its own store: the setup lines saved, then a start with the input's
    environment that reads the first eight RC channels, the RC reply's length and the arming disable flags 3 s and
    9 s in. Returns the setup replies and both readings."""
    if os.path.exists(store):
        os.remove(store)
    proc, sock = start(image, store)
    try:
        time.sleep(2.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in setup]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    proc, sock = start(image, store, env)
    readings = []
    try:
        began = time.time()
        for when in (3.0, 9.0):
            time.sleep(max(0.0, began + when - time.time()))
            rc = msp(sock, 105)
            readings.append(([rc[i] | rc[i + 1] << 8 for i in range(0, 16, 2)] if rc and len(rc) >= 16 else None,
                             arming_flags(sock), len(rc) if rc is not None else None))
    finally:
        stop(proc)
        sock.close()
    return replies, readings


def ppm_checks(image, work):
    """A PPM receiver over the host's PPM train: the receiver feature and a PPM pin saved, then a start whose
    train of eight channels stops after 6 s. While it runs the RC reply reads its pulse widths in the channel
    map's order and arming has no receiver loss; after it stops the RC reply reads the failsafe values, the aux
    channels held, and the status names the receiver loss. Over a store of its own."""
    pulses = [1100, 1200, 1300, 1400, 1500, 1600, 1700, 1800]
    replies, readings = wired_receiver_run(
        image, os.path.join(work, "ppm-eeprom.bin"), ("feature RX_PPM", "resource PPM 1 B14"),
        {"ADAFLIGHT_PPM": ",".join(map(str, pulses)), "ADAFLIGHT_PPM_STOP_MS": "6000"})
    check("PPM checks have the PPM receiver feature and a PPM pin",
          "Enabled RX_PPM" in replies[0] and "Resource is set to B14" in replies[1], repr(replies))
    rxloss = 1 << 2
    check("the RC reply holds the twelve channels of a PPM receiver", readings[0][2] == 24, repr(readings[0]))
    check("the RC reply reads the PPM train's pulse widths in the channel map's order",
          readings[0][0] == [1100, 1200, 1400, 1300, 1500, 1600, 1700, 1800], repr(readings[0]))
    check("arming has no receiver loss while the PPM train runs",
          readings[0][1] is not None and readings[0][1] & rxloss == 0, repr(readings[0]))
    check("after the PPM train stops the RC reply reads the failsafe values with the aux channels held",
          readings[1][0] == [1500, 1500, 1500, 885, 1500, 1600, 1700, 1800], repr(readings[1]))
    check("after the PPM train stops arming names the receiver loss",
          readings[1][1] is not None and readings[1][1] & rxloss != 0, repr(readings[1]))


def pwm_checks(image, work):
    """A parallel PWM receiver over the host's PWM pulses: the serial receiver feature off, the parallel PWM one on
    and eight PWM pins saved, then a start whose pulses stop after 6 s. While they run the RC reply reads their
    widths in the channel map's order and arming has no receiver loss; after they stop the RC reply reads the
    failsafe values, the aux channels held, and the status names the receiver loss. Over a store of its own."""
    pins = ["A08", "B06", "B14", "B15", "C06", "C07", "C08", "C09"]
    widths = [1100, 1200, 1300, 1400, 1500, 1600, 1700, 1800]
    replies, readings = wired_receiver_run(
        image, os.path.join(work, "pwm-eeprom.bin"),
        ["feature -RX_SERIAL", "feature RX_PARALLEL_PWM"] + [f"resource PWM {n} {pin}" for n, pin in enumerate(pins, 1)],
        {"ADAFLIGHT_PWM_INPUT": ",".join(map(str, widths)), "ADAFLIGHT_PWM_STOP_MS": "6000"})
    check("PWM checks have the parallel PWM receiver feature in place of the serial one and eight PWM pins",
          "Disabled RX_SERIAL" in replies[0] and "Enabled RX_PARALLEL_PWM" in replies[1]
          and all(f"Resource is set to {pin}" in reply for reply, pin in zip(replies[2:], pins)), repr(replies))
    rxloss = 1 << 2
    check("the RC reply holds the eight channels of a parallel PWM receiver", readings[0][2] == 16, repr(readings[0]))
    check("the RC reply reads the PWM pulse widths in the channel map's order",
          readings[0][0] == [1100, 1200, 1400, 1300, 1500, 1600, 1700, 1800], repr(readings[0]))
    check("arming has no receiver loss while the PWM pulses run",
          readings[0][1] is not None and readings[0][1] & rxloss == 0, repr(readings[0]))
    check("after the PWM pulses stop the RC reply reads the failsafe values with the aux channels held",
          readings[1][0] == [1500, 1500, 1500, 885, 1500, 1600, 1700, 1800], repr(readings[1]))
    check("after the PWM pulses stop arming names the receiver loss",
          readings[1][1] is not None and readings[1][1] & rxloss != 0, repr(readings[1]))


def board_gyro_checks(image, work):
    """The board's gyro as a fresh configuration has it: the SPI bus and the select and interrupt pins of the
    board the host stands in for, and its alignment, which is the first standard one where a board names none."""
    store = os.path.join(work, "board-gyro-eeprom.bin")
    if os.path.exists(store):
        os.remove(store)
    proc, sock = start(image, store, {"ADAFLIGHT_GYRO_CHIP": "MPU6000"})
    try:
        time.sleep(2.5)
        aligned = msp(sock, 126)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        settings = cli(sock, "get gyro_1")
        pins = cli(sock, "resource")
    finally:
        stop(proc)
        sock.close()
    check("a fresh configuration has the board's gyro on its SPI bus",
          "gyro_1_bustype = SPI" in settings and "gyro_1_spibus = 1" in settings, repr(settings[-200:]))
    check("resource lists the board's gyro select and interrupt pins",
          "resource GYRO_EXTI 1 C04" in pins and "resource GYRO_CS 1 A04" in pins, repr(pins[-300:]))
    check("the sensor alignment reply gives the first standard alignment for a board that names none",
          aligned is not None and len(aligned) >= 2 and aligned[0] == 1 and aligned[1] == 1,
          repr(aligned[:5] if aligned else aligned))


def acc_zero_restart_checks(image, work):
    """An accelerometer calibration over the MPU6000 model, whose resting counts lean, levels the raw IMU reply,
    and the stored zero keeps it level after a restart."""
    store = os.path.join(work, "acc-zero-eeprom.bin")
    if os.path.exists(store):
        os.remove(store)

    def acc(sock):
        reply = msp(sock, 102)
        return [int.from_bytes(reply[i:i + 2], "little", signed=True) for i in range(0, 6, 2)] if reply else None
    proc, sock = start(image, store, {"ADAFLIGHT_GYRO_CHIP": "MPU6000"})
    try:
        time.sleep(4.0)
        before = acc(sock)
        msp(sock, 205)
        time.sleep(3.0)
        calibrated = acc(sock)
    finally:
        stop(proc)
        sock.close()
    proc, sock = start(image, store, {"ADAFLIGHT_GYRO_CHIP": "MPU6000"})
    try:
        time.sleep(4.0)
        restarted = acc(sock)
    finally:
        stop(proc)
        sock.close()
    level = lambda v: v is not None and abs(v[0]) <= 4 and abs(v[1]) <= 4 and abs(v[2] - 2048) <= 4
    check("accelerometer calibration levels the MPU6000 model's leaning counts",
          before is not None and abs(before[0]) > 64 and level(calibrated), repr((before, calibrated)))
    check("stored accelerometer zero keeps the reading level after a restart", level(restarted), repr(restarted))


def gyro_calibration_end_checks(image, work):
    """A gyro calibration's end on the image, with gyro_cal_on_first_arm on and a CRSF receiver on UART3, over a store
    of its own. The gyro task's run time total in the task list starts again. A calibration by the sticks beeps at its
    end before a first arming calibration was started. After one it stays silent while an MSP link keeps arming off, and
    beeps once that link allows arming again. The arming checks run after a restart, since a command line session
    keeps arming off until one."""
    store = os.path.join(work, "gyro-calibration-end.bin")
    if os.path.exists(store):
        os.remove(store)
    rest = [992, 992, 172, 992]
    proc, sock = start(image, store)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0",
                                                "set gyro_cal_on_first_arm = ON")]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("gyro calibration end checks have a receiver port, an arm switch and the first arming calibration",
          "rx_uart set to UART3" in replies[0] and "aux 0 0 0 1700" in replies[1]
          and "gyro_cal_on_first_arm set to ON" in replies[2], repr(replies))

    def beeps():
        """The times of the beeper's on calls so far, in milliseconds."""
        try:
            with open(store + ".beeper.txt") as f:
                lines = [line.split(",") for line in f.read().split()]
        except OSError:
            lines = []
        return [int(l[0]) for l in lines if len(l) == 2 and l[1] == "1"]

    def gyro_total(sock):
        """The gyro task's run time total in the task list, in milliseconds, from a command line session that ends
        without a restart."""
        sock.sendall(b"#")
        read_all(sock, 0.8)
        text = cli(sock, "tasks", 1.5)
        cli(sock, "exit noreboot")
        found = re.search(r"\(\s*GYRO\)(?:\s+\S+){5}\s+(\d+)", text)
        return int(found.group(1)) if found else None

    def armed(sock):
        status = msp(sock, 150)
        return None if status is None or len(status) < 7 else status[6] & 1

    def calibrate(sock, receiver):
        """Throttle low with yaw left and pitch down until the calibrating reason shows, then the sticks at rest until
        it has gone and a beep of three pulses has had its time. Returns whether that reason showed and went, and the
        beeper's on calls since the sticks moved."""
        before = len(beeps())
        receiver.set(992, 172, 172, 172)
        showed, _ = until(lambda: arming_reasons(sock), lambda r: r is not None and r & 0x1000 != 0, wait=6.0)
        receiver.set(992, 992, 172, 992)
        went, _ = until(lambda: arming_reasons(sock), lambda r: r is not None and r & 0x1000 == 0, wait=10.0)
        time.sleep(1.2)
        return showed and went, beeps()[before:]

    # Gyro runs start at one place within a microsecond. A virtual gyro's run is shorter than that and may measure 0
    # every time, so a chip model runs in its place.
    proc, sock = start(image, store, {"ADAFLIGHT_GYRO_CHIP": "MPU6000"})
    receiver = Receiver()
    receiver.start()
    try:
        time.sleep(10.0)
        ends, totals = [], []
        for _ in range(4):
            _, total = until(lambda: gyro_total(sock), lambda t: t is not None and t >= 2, wait=30.0)
            ends.append(calibrate(sock, receiver))
            totals.append((total, gyro_total(sock)))
            if None not in totals[-1] and totals[-1][1] < totals[-1][0]:
                break
        calibrated, first = ends[0]
        check("gyro calibration by the sticks beeps at its end before a first arming calibration",
              calibrated and len(first) >= 1, repr((calibrated, first)))
        check("gyro task's run time total starts again at a gyro calibration's end",
              None not in totals[-1] and totals[-1][1] < totals[-1][0], repr(totals))
    finally:
        receiver.stop.set()
        stop(proc)
        sock.close()

    proc, sock = start(image, store)
    receiver = Receiver()
    receiver.start()
    try:
        time.sleep(10.0)
        free, reasons = arming_free(sock)
        receiver.channels = rest + [1811] + [992] * 11
        rose, _ = until(lambda: armed(sock), lambda a: a == 1, wait=10.0)
        receiver.channels = rest + [992] * 12
        fell, _ = until(lambda: armed(sock), lambda a: a == 0, wait=5.0)
        check("first arming calibrates the gyro and arms, and the lowered switch disarms", free and rose and fell,
              repr((free, reasons, rose, fell)))
        time.sleep(2.0)
        msp(sock, 99, bytes([1, 0]))
        held = arming_reasons(sock)
        calibrated, silent = calibrate(sock, receiver)
        check("gyro calibration after a first arming calibration stays silent while an MSP link keeps arming off",
              bool(held) and calibrated and silent == [], repr((held, calibrated, silent)))
        msp(sock, 99, bytes([0, 0]))
        free, reasons = arming_free(sock)
        calibrated, last = calibrate(sock, receiver)
        check("gyro calibration after a first arming calibration beeps once nothing else keeps arming off",
              free and calibrated and len(last) >= 1, repr((free, reasons, calibrated, last)))
    finally:
        receiver.stop.set()
        stop(proc)
        sock.close()


def display_input_checks(image, work):
    """Display elements and what the board feeds them, on the analog display over two stores of its own.

    The first flight has DShot motors, a CRSF receiver and ESC telemetry that reports turning motors. It reads motor
    bars over the motors' own output range, the barometer's altitude and climb rate without a GPS, the stick overlay,
    the channel values, and the anti gravity element during throttle steps.

    The second flight is over the simulator link with a virtual GPS and a launch switch. It reads the pre-arm page with
    the RPM limit, the satellite count under the rescue's minimum, and the launch warning with the pitch trim. That
    warning blinks from ten percent below the trigger throttle on."""
    bottom, sprite, altitude, climb = 0x88, 0x08, 0x7F, (0x75, 0x76)

    def configure(name, lines, extra=None):
        store = os.path.join(work, name)
        if os.path.exists(store):
            os.remove(store)
        proc, sock = start(image, store, extra=extra)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            replies = [cli(sock, line) for line in lines]
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        check(f"display input checks have their settings in {name}",
              all(("Enabled" if line.startswith("feature ") else line[4:].replace(" = ", " set to ")
                   if line.startswith("set ") else line) in reply for line, reply in zip(lines, replies)), repr(replies))
        return store

    def codes(store):
        """The display's characters as numbers, sixteen rows of thirty."""
        try:
            with open(store + ".osd.txt.codes") as f:
                rows = [[int(v) for v in line.split()] for line in f.read().splitlines()]
        except OSError:
            rows = []
        return rows if len(rows) == 16 else [[0] * 30] * 16

    def shows(store, text):
        return any(text in "".join(chr(v) for v in row) for row in codes(store))

    def share(store, text, seconds=3.0):
        """How often a text is on the screen over that time, from 0 to 1."""
        seen = []
        end = time.time() + seconds
        while time.time() < end:
            seen.append(shows(store, text))
            time.sleep(0.03)
        return sum(seen) / len(seen)

    store = configure("display-inputs.bin",
                      ("feature ESC_SENSOR", "feature ANTI_GRAVITY", "set esc_sensor_uart = UART6",
                       "set rx_uart = UART3", "set motor_pwm_protocol = DSHOT600",
                       "set osd_displayport_device = MAX7456", "set vcd_video_system = PAL",
                       "set osd_motor_diag_pos = 2177", "set osd_anti_gravity_pos = 2209", "set osd_altitude_pos = 2241",
                       "set osd_nvario_pos = 2273", "set osd_stick_overlay_left_pos = 2306", "set osd_rcchannels_pos = 2318",
                       "set osd_rcchannels = 0,1,2,3", "aux 0 0 0 1700 2100 0 0"))

    def bars():
        return codes(store)[4][1:5]

    def cursor():
        """The stick overlay's cursor: its row and column in the overlay and its third of a character's height."""
        return [(r, c, v - sprite) for r, row in enumerate(codes(store)[8:13]) for c, v in enumerate(row[2:9])
                if sprite <= v < sprite + 3]

    def channels():
        return [bytes(row[14:19]).decode("latin-1").strip() for row in codes(store)[8:12]]

    esc = ESC()
    receiver = Receiver()
    proc, sock = start(image, store)
    esc.start()
    receiver.start()
    try:
        free, reasons = arming_free(sock)
        idle, resting = until(bars, lambda c: c == [bottom] * 4)
        check("motor diagnostics bars are at the bottom while the motors are stopped", free and idle,
              repr((free, reasons, resting)))
        if built("Barometer"):
            found, row = until(lambda: codes(store)[6][1:9],
                               lambda c: c[0] == altitude and any(48 <= v < 58 for v in c[1:]), wait=5.0)
            check("altitude element shows the barometer's altitude without a GPS", found, repr(row))
            found, row = until(lambda: codes(store)[7][1:9],
                               lambda c: c[0] in climb and any(48 <= v < 58 for v in c[1:]), wait=5.0)
            check("climb rate element shows the barometer's climb rate without a GPS", found, repr(row))
        places = [until(cursor, lambda c: c == [(4, 3, 2)], wait=5.0), until(channels, lambda c: c[3] == "-1024", wait=5.0)]
        receiver.set(1811, 172, 992, 1811)
        places += [until(cursor, lambda c: c == [(2, 6, 1)], wait=5.0),
                   until(channels, lambda c: c == ["1024", "-1024", "1024", "0"], wait=5.0)]
        receiver.set(992, 992, 172, 992)
        check("stick overlay and channel elements follow the receiver", all(ok for ok, _ in places),
              repr([seen for _, seen in places]))
        time.sleep(0.5)
        receiver.channels[4] = 172
        time.sleep(0.5)
        free, reasons = arming_free(sock)
        receiver.channels[4] = 1811
        armed, _ = arm_flag(sock)
        time.sleep(3.0)
        readings = []
        for throttle, level, off in ((172, 0, 0), (992, 4, 1), (1811, 8, 2)):
            receiver.channels[2] = throttle
            readings.append(until(bars, lambda c: all(abs(bottom - v - level) <= off for v in c), wait=8.0))
        check("motor diagnostics bars follow the throttle over the motors' own output range",
              armed and all(ok for ok, _ in readings), repr((free, reasons, armed, readings)))
        receiver.channels[2] = 992
        time.sleep(2.0)
        steady = share(store, "AG", 1.0)
        stepped = []
        for _ in range(16):
            receiver.channels[2] = 1700 if receiver.channels[2] < 992 else 300
            stepped.append(share(store, "AG", 0.5))
        check("anti gravity element shows during throttle steps and not at steady throttle",
              steady == 0 and any(stepped), repr((steady, stepped)))
    finally:
        receiver.stop.set()
        esc.stop.set()
        stop(proc)
        sock.close()

    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
    store = configure("display-launch.bin",
                      ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0", "aux 1 49 1 1700 2100 0 0",
                       "aux 2 46 3 1700 2100 0 0", "feature GPS", "feature ESC_SENSOR", "set esc_sensor_uart = UART6",
                       "set gps_provider = VIRTUAL", "set gps_rescue_min_sats = 50",
                       "set gps_rescue_allow_arming_without_fix = ON", "set acc_trim_pitch = -200",
                       "set launch_trigger_throttle_percent = 60", "set motor_pwm_protocol = DSHOT600",
                       "set dshot_bidir = ON", "set rpm_limit = ON", "set osd_show_spec_prearm = ON",
                       "set osd_displayport_device = MAX7456", "set vcd_video_system = PAL",
                       "set osd_gps_sats_pos = 2177", "set osd_warnings_pos = 2314"), sim_link)
    feed = RateFeed()
    feed.place = (-105.25, 40.0, 1600.0)
    esc = ESC()
    receiver = Receiver()
    proc, sock = start(image, store, extra=sim_link)
    for thread in (feed, esc, receiver):
        thread.start()
    try:
        limit, _ = until(lambda: shows(store, "RPM LIMIT ON"), bool, wait=15.0)
        check("pre-arm page shows the RPM limit with bidirectional DShot", limit,
              repr([bytes(row).decode("latin-1") for row in codes(store)[4:10]]))
        free, reasons = arming_free(sock)
        sats = share(store, "12")
        check("satellite count blinks under the rescue's minimum", 0.1 < sats < 0.9, repr(sats))
        rescue = msp(sock, 135) or bytes(16)
        taken = msp(sock, 225, rescue[:15] + bytes([5]) + rescue[16:]) == b""
        solid, sats = until(lambda: share(store, "12"), lambda v: v == 1, wait=8.0)
        check("satellite count stops blinking after a lower rescue minimum over MSP", taken and solid,
              repr((rescue, taken, sats)))
        msp(sock, 225, rescue)
        receiver.channels[5] = 1811
        time.sleep(0.5)
        receiver.channels[4] = 1811
        armed, _ = arm_flag(sock)
        texts = set()

        def warning():
            texts.add(bytes(codes(store)[8]).decode("latin-1").strip())
            return texts

        shown, _ = until(warning, lambda seen: "LAUNCH 20" in seen, wait=8.0)
        steady = share(store, "LAUNCH")
        receiver.channels[2] = 1107
        time.sleep(1.0)
        blinking = share(store, "LAUNCH")
        check("launch warning counts pitch from the trim", armed and shown,
              repr((free, reasons, armed, sorted(texts))))
        check("launch warning blinks from ten percent below the trigger throttle on",
              steady == 1 and 0.1 < blinking < 0.9, repr((steady, blinking)))
    finally:
        for thread in (feed, esc, receiver):
            thread.stop.set()
        stop(proc)
        sock.close()


def rescue_warning_checks(image, work):
    """An armed craft with GPS rescue on a switch and no GPS fix, over two stores of its own.

    With the OSD feature off, the MSP warnings reply is RESCUE N/A for five seconds, then HEADING N/A. With a
    five-second arming screen, the display shows RESCUE N/A once that screen ends."""

    def configure(name, *lines):
        store = os.path.join(work, name)
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in lines + ("feature GPS", "set gps_provider = VIRTUAL", "set rx_uart = UART3",
                                 "set gps_rescue_allow_arming_without_fix = ON", "aux 0 0 0 1700 2100 0 0",
                                 "aux 1 46 1 1700 2100 0 0", "set osd_warn_bitmask = 3072"):
                text = cli(sock, line)
            check(f"only RESCUE N/A and HEADING N/A warnings are on in {name}",
                  "osd_warn_bitmask set to 3072" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        return store

    store = configure("rescue-warning.bin", "feature -OSD")
    receiver = Receiver()
    proc, sock = start(image, store)
    receiver.start()
    try:
        time.sleep(2.5)
        # Arming with a rescue on a switch waits for a calibrated accelerometer.
        msp(sock, 205)
        free, reasons = arming_free(sock)
        receiver.channels[4] = 1811
        named, first = until(lambda: msp2(sock, 0x3005), lambda r: r == b"\x82\x0aRESCUE N/A", wait=8.0)
        check("MSP OSD warnings reply is RESCUE N/A after arming with the OSD feature off",
              free and named, repr((reasons, first)))
        ended, last = until(lambda: msp2(sock, 0x3005), lambda r: r == b"\x82\x0bHEADING N/A", wait=15.0)
        check("MSP OSD warnings reply is HEADING N/A five seconds later", ended, repr(last))
    finally:
        receiver.stop.set()
        stop(proc)
        sock.close()

    store = configure("rescue-screen.bin", "set osd_displayport_device = MAX7456", "set vcd_video_system = PAL",
                      "set osd_warnings_pos = 2314", "set osd_logo_on_arming = ON",
                      "set osd_logo_on_arming_duration = 50")
    seen = []

    def screen():
        """Each of the arming screen and both warnings, in the order the display first shows them."""
        try:
            with open(store + ".osd.txt", encoding="latin-1") as f:
                text = f.read()
        except OSError:
            text = ""
        seen.extend(word for word in ("ARMED", "RESCUE N/A", "HEADING N/A") if word in text and word not in seen)
        return seen

    receiver = Receiver()
    proc, sock = start(image, store)
    receiver.start()
    try:
        time.sleep(2.5)
        msp(sock, 205)
        free, reasons = arming_free(sock)
        receiver.channels[4] = 1811
        order, _ = until(screen, lambda s: s == ["ARMED", "RESCUE N/A", "HEADING N/A"], wait=25.0)
        check("display shows RESCUE N/A after a five-second arming screen, then HEADING N/A", free and order,
              repr((reasons, seen)))
    finally:
        receiver.stop.set()
        stop(proc)
        sock.close()


def post_flight_page_checks(image, work):
    """The statistics page after a flight, on the analog display over a store of its own for each log device.

    Each flight runs over the simulator link with a virtual GPS and a virtual current meter. An ESC sensor on UART6
    gives the battery's voltage, and MSP sets the clock. The board's gyro code reads an MPU6000 with a 2 kHz loop, which
    the dynamic notch needs.

    With a flash chip a quarter full, the page shows the date, both timers, the flown distance, the current drawn, the
    chip's use and the dynamic notch's peak. A second flight at low throttle has no peak. With a card the page shows the
    log's number."""
    clock = 1772600767
    chip = os.path.join(work, "page-flash.img")
    with open(chip, "wb") as f:
        f.write(b"\x55" * (4 << 20) + b"\xff" * (12 << 20))
    card = os.path.join(work, "page-card.img")
    fat16_image(card, 40960)
    shown = sum(1 << stat for stat in (0, 1, 2, 9, 10, 12, 13, 18, 19, 24))
    gyro = {"ADAFLIGHT_GYRO_CHIP": "MPU6000"}

    def configure(name, device):
        store = os.path.join(work, name)
        if os.path.exists(store):
            os.remove(store)
        lines = ("rx_uart = UART3", "gps_provider = VIRTUAL", "current_meter = VIRTUAL", "ibatv_offset = 1000",
                 "battery_meter = ESC", "esc_sensor_uart = UART6", "pid_process_denom = 4",
                 "osd_displayport_device = MAX7456", "vcd_video_system = PAL", f"osd_stat_bitmask = {shown}",
                 f"blackbox_device = {device}")
        proc, sock = start(image, store, extra=gyro)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            replies = [cli(sock, "feature ESC_SENSOR"), cli(sock, "aux 0 0 0 1700 2100 0 0"), cli(sock, "feature GPS")]
            replies += [cli(sock, f"set {line}") for line in lines]
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        check(f"post-flight page checks have their settings in {name}",
              all(line.replace(" = ", " set to ") in reply for line, reply in zip(lines, replies[3:])), repr(replies))
        return store

    def page(store):
        """The statistics page: each label with its value, and the date line under its own name."""
        try:
            with open(store + ".osd.txt", encoding="latin-1") as screen:
                rows = [row.ljust(30) for row in screen.read().splitlines()]
        except OSError:
            rows = []
        found = {row[2:17].strip(): row[22:].strip() for row in rows if row[20:21] == ":"}
        found.update({"DATE": row[2:].strip() for row in rows if row[2:5] == "202"})
        return found if any("STATS" in row for row in rows) else {}

    def seconds(value):
        minutes, _, rest = value.partition(":")
        return int(minutes) * 60 + int(rest) if minutes.isdigit() and rest.isdigit() else -1

    def flights(store, extra, *throttles):
        """Flies each list of throttle steps, 1.5 s for each step. Gives for each flight whether it armed, its
        time, the page after it and what kept arming off before it."""
        feed = RateFeed()
        feed.north, feed.place = 10.0, (-105.25, 40.0, 1600.0)
        receiver = Receiver()
        esc = ESC()
        proc, sock = start(image, store, extra={"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1", **gyro, **extra})
        for thread in (feed, receiver, esc):
            thread.start()
        results = []
        try:
            time.sleep(2.5)
            msp(sock, 246, clock.to_bytes(4, "little") + (0).to_bytes(2, "little"))
            until(lambda: msp(sock, 130), lambda b: bool(b) and b[0] == 4, wait=20.0)
            for steps in throttles:
                free, reasons = arming_free(sock)
                receiver.channels[4] = 1811
                armed, _ = arm_flag(sock)
                begun = time.time()
                for throttle in steps:
                    receiver.channels[2] = throttle
                    for _ in range(15):
                        longitude, latitude, altitude = feed.place
                        feed.place = (longitude, latitude + 1.0e-5, altitude)
                        time.sleep(0.1)
                receiver.channels[4], receiver.channels[2] = 172, 172
                flown = time.time() - begun
                _, last = until(lambda: page(store), lambda p: len(p) >= 9, wait=8.0)
                results.append((armed, flown, last, reasons))
                time.sleep(1.0)
        finally:
            for thread in (feed, receiver, esc):
                thread.stop.set()
            stop(proc)
            sock.close()
        return results

    if built("Flash_Chip"):
        first, second = flights(configure("page-flash.bin", "SPIFLASH"), {"ADAFLIGHT_FLASH_IMAGE": chip},
                                (172, 1811, 992, 172), (172, 172))
        armed, flown, seen, _ = first
        check("post-flight page shows the date and both timers",
              armed and seen.get("DATE", "").startswith("2026-03-04 05:0")
              and seconds(seen.get("ON TIME", "")) > seconds(seen.get("TOTAL ARM", "")) >= flown - 2.0, repr(first))
        check("post-flight page shows the flown distance and the current",
              seen.get("FLIGHT DISTANCE", "0")[:1] in "123456789" and seen.get("MAX CURRENT", "").startswith("10.00")
              and seen.get("USED MAH", "0")[:1] in "123456789" and "USED WATT HOURS" in seen, repr(first))
        check("post-flight page shows the flash chip's use",
              seen.get("BLACKBOX") in ("25%", "26%") and "BB LOG NUM" not in seen, repr(first))
        check("post-flight page shows the dynamic notch's peak", seen.get("PEAK FFT", "").endswith("HZ"), repr(first))
        check("arming resets the dynamic notch's peak", second[0] and second[2].get("PEAK FFT") == "THRT<20%",
              repr(second))
    if built("SD_Card"):
        (armed, _, seen, reasons), = flights(configure("page-card.bin", "SDCARD"), {"ADAFLIGHT_SD_IMAGE": card},
                                             (172, 992))
        check("post-flight page shows the card's use and the log's number",
              armed and seen.get("BLACKBOX", "").endswith("%") and seen.get("BB LOG NUM") == "1",
              repr((armed, reasons, seen)))


def display_profile_checks(image, work):
    """OSD profiles on the analog display, over a store of its own. Each profile shows its name and a text of its own.

    The display starts with the stored profile. MSP changes it, then the menu, then a switch on AUX2 while AUX3 is
    high. A profile set on the command line shows from the next start. The menu also changes a timer."""
    store = os.path.join(work, "display-profile.bin")
    texts = ("ALPHA", "BRAVO", "DISARMED")

    def configure(sock, proc, *lines):
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in lines]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
        check(f"{lines[-1]} saved for the OSD profile checks",
              all((line[4:].replace(" = ", " set to ") if line.startswith("set ") else line) in reply
                  for line, reply in zip(lines, replies)), repr(replies))

    def screen():
        try:
            with open(store + ".osd.txt", encoding="latin-1") as f:
                return f.read()
        except OSError:
            return ""

    def shown():
        """The profiles whose text is on the display, and those whose name is."""
        now = screen()
        return ([profile for profile, text in enumerate(texts, 1) if text in now],
                [profile for profile in (1, 2, 3) if f"OSD_{profile}" in now])

    def follows(profile):
        return until(shown, lambda s: s == ([profile], [profile]), wait=8.0)

    def aux_value():
        found = re.search(r"A(\d+)", screen())
        return int(found.group(1)) if found else None

    def timer():
        """The timer element's time, blank without one."""
        found = re.search(r"\d\d:\d\d", (screen().splitlines() + [""] * 10)[9])
        return found.group(0) if found else ""

    def cursor():
        """The menu line with the cursor, blank without a menu."""
        rows = [row.strip(" .") for row in screen().splitlines()]
        return next((row[1:].strip() for row in rows if row.startswith(">")), "")

    def press(roll, pitch, yaw, done):
        """Short stick deflections until the screen is as wanted. Each one waits for the screen to change, then half a
        second more. The menu ignores keys for at most that time after a key."""
        for _ in range(24):
            if done():
                break
            before = screen()
            receiver.set(roll, pitch, 172, yaw)
            time.sleep(0.15)
            receiver.set(992, 992, 172, 992)
            until(screen, lambda now, old=before: now != old, wait=2.0)
            time.sleep(0.5)
        return done()

    def change_in_menu():
        """Select the last profile, then armed time for a timer, in the OSD menu by sticks. A craft without an
        accelerometer calibration has a setup menu before it. Returns the last step with its verdict."""
        down, right, back, leave = (992, 172, 992), (1811, 992, 992), (992, 992, 172), (992, 992, 1811)
        steps = [("menu", stick_gesture(receiver, screen, lambda s: "-- QUICK --" in s, 3.0)[0])]
        for name, sticks, done in (
                ("to MAIN", down, lambda: cursor().startswith("MAIN")),
                ("into SETUP", right, lambda: "-- SETUP MENU --" in screen()),
                ("to its EXIT", down, lambda: cursor().startswith("EXIT")),
                ("into MAIN", right, lambda: "-- MAIN --" in screen()),
                ("to OSD", down, lambda: cursor().startswith("OSD")),
                ("into OSD", right, lambda: "---OSD---" in screen()),
                ("to OSD PROFILE", down, lambda: cursor().startswith("OSD PROFILE")),
                ("last profile", right, lambda: re.fullmatch(r"OSD PROFILE +3", cursor()) is not None),
                ("back to MAIN", back, lambda: "-- MAIN --" in screen()),
                ("to OSD again", down, lambda: cursor().startswith("OSD")),
                ("into OSD again", right, lambda: "---OSD---" in screen()),
                ("to TIMERS", down, lambda: cursor().startswith("TIMERS")),
                ("into TIMERS", right, lambda: "--- TIMERS ---" in screen()),
                ("armed time", right, lambda: re.fullmatch(r"1 SRC +TOTAL ARM", cursor()) is not None),
                ("back to OSD", back, lambda: "---OSD---" in screen()),
                ("to SAVE/EXIT", leave, lambda: "SAVE&" in screen()),
                ("to EXIT", down, lambda: cursor().startswith("EXIT")),
                ("out", right, lambda: cursor() == "")):
            if steps[-1][1]:
                steps.append((name, press(*sticks, done)))
        return steps[-1]

    proc, sock = start(image, store)
    try:
        configure(sock, proc, "set rx_uart = UART3", "set osd_displayport_device = MAX7456",
                  "set vcd_video_system = PAL", "set craft_name = ALPHA", "set pilot_name = BRAVO",
                  "set osd_craft_name_pos = 2177", "set osd_pilot_name_pos = 4257", "set osd_disarmed_pos = 8385",
                  "set osd_profile_name_pos = 14561", "set osd_aux_pos = 4353", "set osd_tim_1_pos = 14625",
                  "adjrange 0 0 2 1700 2100 29 1 0 0",
                  "set osd_profile = 3")
    finally:
        stop(proc)
        sock.close()
    receiver = Receiver()
    proc, sock = start(image, store)
    receiver.start()
    try:
        ok, last = follows(3)
        check("display starts with the stored OSD profile", ok, repr(last))
        settings = bytes([0xFF, 1, 1, 20, 0x98, 0x08, 0, 0, 100, 0]) + bytes(6)
        accepted = msp(sock, 85, settings + bytes([2])) == b""
        ok, last = follows(2)
        check("OSD profile set over MSP shows its own elements alone", accepted and ok, repr((accepted, last)))
        ok, last = until(aux_value, lambda v: v == 100, wait=4.0)
        check("aux value element reads its channel in a profile set over MSP", ok, repr(last))
        if built("Menus"):
            counts, before = until(timer, lambda t: t > "00:00", wait=4.0)
            step = change_in_menu()
            ok, last = follows(3)
            check("OSD profile set in the menu shows its own elements alone", step[1] and ok,
                  repr((step, last, cursor())))
            ok, last = until(timer, lambda t: t == "00:00", wait=4.0)
            check("OSD timer element shows armed time after a menu change", step[1] and counts and ok,
                  repr((step, before, last)))
        receiver.channels[5], receiver.channels[6] = 172, 1811
        seen = [follows(1)]
        for level, profile in ((992, 2), (1811, 3)):
            receiver.channels[5] = level
            seen.append(follows(profile))
        check("OSD profile follows a switch", all(ok for ok, _ in seen), repr(seen))
        receiver.channels[6] = 172
        configure(sock, proc, "set osd_profile = 1")
    finally:
        receiver.stop.set()
        stop(proc)
        sock.close()
    proc, sock = start(image, store)
    try:
        ok, last = follows(1)
        check("OSD profile set on the command line shows after a restart", ok, repr(last))
        text = msp2(sock, 0x3010, b"osd_profile_1_name = CHARLIE")
        ok, last = until(screen, lambda now: "CHARLIE" in now, wait=4.0)
        check("OSD profile name set by its setting's name over MSP shows", bool(text) and ok, repr((text, last)))
    finally:
        stop(proc)
        sock.close()


def display_size_checks(image, work):
    """The navigation map, the pre-arm page and the arming screen on an MSP display in HD on UART4, over a store of its
    own, with a virtual GPS over the simulator link. The display has the stored canvas size from its start, 53 columns
    by 20 rows. A canvas written over MSP counts from the next start. The pre-arm page shows the motor limit of a PID
    profile that MSP copies onto the selected one, and its default after MSP resets that profile."""
    store = os.path.join(work, "display-size.bin")
    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
    lines = ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0", "feature GPS", "set gps_provider = VIRTUAL",
             "set osd_displayport_device = MSP", "set osd_uart = UART4", "set vcd_video_system = HD",
             "set osd_nav_map_pos = 2146", "set osd_show_spec_prearm = ON", "profile 1", "set motor_output_limit = 80",
             "profile 0")
    proc, sock = start(image, store, extra=sim_link)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        replies = [cli(sock, line) for line in lines]
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("display size checks have their settings",
          all(("Enabled" if line.startswith("feature ") else line[4:].replace(" = ", " set to ")
               if line.startswith("set ") else line) in reply for line, reply in zip(lines, replies)), repr(replies))
    feed = RateFeed()
    feed.place = (-105.25, 40.0, 1600.0)
    receiver = Receiver()
    display = None

    def written(seconds):
        """Each text that goes to the display over that time, with its row and its column."""
        return [(p[1], p[2], p[4:].strip()) for p in msp_pushes(read_all(display, seconds), 182)
                if len(p) > 4 and p[0] == 3]

    def map_rows():
        return {row for row, column, _ in written(1.0) if column == 2}

    def motor_limit():
        return {place for place in written(1.0) if place[2].startswith(b"MOTOR LIMIT")}

    proc, sock = start(image, store, extra=sim_link)
    feed.start()
    receiver.start()
    try:
        display = socket.create_connection(("127.0.0.1", GPS_PORT), timeout=1)
        display.settimeout(0.3)
        drawn, rows = until(map_rows, lambda r: r == set(range(3, 11)), wait=15.0)
        check("map element draws its eight rows on an MSP display", drawn, repr(sorted(rows)))
        first = until(motor_limit, lambda m: m == {(9, 19, b"MOTOR LIMIT 100")}, wait=5.0)
        copied = msp(sock, 183, bytes([0, 0, 1])) == b""
        second = until(motor_limit, lambda m: m == {(9, 19, b"MOTOR LIMIT 80")}, wait=5.0)
        check("pre-arm page shows the motor limit of a PID profile copied over MSP", first[0] and copied and second[0],
              repr((first, copied, second)))
        reset = msp(sock, 219) == b""
        third = until(motor_limit, lambda m: m == {(9, 19, b"MOTOR LIMIT 100")}, wait=5.0)
        check("pre-arm page shows the default motor limit of a PID profile reset over MSP", reset and third[0],
              repr((reset, third)))
        canvas = msp(sock, 189)
        taken = msp(sock, 188, bytes([60, 22])) == b"" and msp(sock, 189) == bytes([60, 22])
        time.sleep(1.0)
        written(0.5)
        kept = motor_limit()
        free, reasons = arming_free(sock)
        written(0.2)
        receiver.channels[4] = 1811
        armed = {(row, column) for row, column, text in written(4.0) if text == b"ARMED"}
        check("pre-arm page and arming screen keep to the display's size after a canvas written over MSP",
              canvas == bytes([53, 20]) and taken and kept == third[1] and armed == {(10, 24)},
              repr((canvas, taken, kept, free, reasons, armed)))
    finally:
        feed.stop.set()
        receiver.stop.set()
        stop(proc)
        sock.close()
        if display is not None:
            display.close()


def gyro_clock_checks(image, work):
    """The gyro clock input over the host's ICM426xx models, with the clock's start and each register write of a
    model in one log. Without a clock pin no clock starts and an ICM-42688-P keeps its own oscillator. With the
    pin on a timer channel, the start takes that channel for the gyro clock input, counts the timer's 84 MHz
    over 2625 for 32 kHz with half of it high, and only then has the chip take pin 9 as its clock and turn its
    external clock on, which the later start's write to that register keeps. An ICM-42605 gets no clock, and a
    pin without a timer channel starts none. Over a configuration store of its own."""
    store = os.path.join(work, "gyro-clock-eeprom.bin")
    log = os.path.join(work, "gyro-clock.txt")
    if os.path.exists(store):
        os.remove(store)

    def run(chip, lines=()):
        """One start over a model: the log's lines, the timer listing and the replies to the lines, which a save
        follows when there are any."""
        if os.path.exists(log):
            os.remove(log)
        proc, sock = start(image, store, {"ADAFLIGHT_GYRO_CHIP": chip, "ADAFLIGHT_GYRO_CLOCK_LOG": log})
        replies = []
        try:
            time.sleep(3.0)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            status = cli(sock, "status")
            timers = cli(sock, "timer show", wait=1.5)
            for line in lines:
                replies.append(cli(sock, line))
            if lines:
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        try:
            with open(log) as f:
                written = f.read().splitlines()
        except OSError:
            written = []
        return written, status, timers, replies

    def clocks(written):
        return [line for line in written if line.startswith("clock")]

    pin_writes = ("write 1 123 4", "write 0 77 4")
    written, status, timers, replies = run("ICM42688P", ("resource BEEPER 1 NONE", "resource GYRO_CLKIN 1 B04"))
    check("without a clock pin no gyro clock starts",
          "GYRO: (1) ICM42688P enabled" in status and len(written) > 10 and clocks(written) == []
          and "GYRO_CLKIN" not in timers, repr((clocks(written), written[:4])))
    check("without a clock an ICM-42688-P keeps its own oscillator",
          not any(line in written for line in pin_writes) and "write 0 77 64" in written, repr(written))
    check("the clock pin goes to a timer pin that the beeper gave up",
          len(replies) == 2 and "Resource is freed" in replies[0] and "Resource is set to B04" in replies[1],
          repr(replies))
    written, status, timers, _ = run("ICM42688P")
    check("a clock pin starts the gyro clock on its timer channel at 32 kHz with half of its period high",
          clocks(written) == ["clock 1 4 TIM3 1 84000000 2625 1312"], repr(clocks(written)))
    listed = re.search(r"TIM3:\s+CH1\s*: GYRO_CLKIN 1\b", timers)
    check("the timer listing shows that channel held for the gyro clock input", listed is not None,
          repr(timers[timers.find("TIM3"):][:80]))
    at = written.index(clocks(written)[0]) if clocks(written) else -1
    after = written[at + 1:at + 5] if at >= 0 else []
    check("the chip takes pin 9 as its clock and turns its external clock on once the clock runs",
          "GYRO: (1) ICM42688P enabled" in status
          and after == ["write 0 118 1", "write 1 123 4", "write 1 118 0", "write 0 77 4"], repr(after))
    check("the gyro's start keeps the external clock on",
          "write 0 77 68" in written[at + 5:] and "write 0 77 64" not in written, repr(written[at + 5:]))
    written, status, timers, _ = run("ICM42605", ("resource GYRO_CLKIN 1 C13",))
    check("an ICM-42605 gets no gyro clock",
          "GYRO: (1) ICM42605 enabled" in status and len(written) > 10 and clocks(written) == []
          and not any(line in written for line in pin_writes) and "GYRO_CLKIN" not in timers,
          repr((status[:200], clocks(written))))
    written, status, timers, _ = run("ICM42688P")
    check("a clock pin without a timer channel starts no clock and leaves the chip on its own oscillator",
          "GYRO: (1) ICM42688P enabled" in status and len(written) > 10 and clocks(written) == []
          and not any(line in written for line in pin_writes) and "GYRO_CLKIN" not in timers,
          repr((clocks(written), written[:6])))


def baro_chip_checks(image, work):
    """The board's barometer code over the host's I2C models, a BMP280, a DPS310, an SPL07-003, an MS5611, a
    BMP388, an LPS22DF, a QMP6988 and a BMP085 in turn. The BMP085 and the MS5611 drivers probe first, at an
    address they share, then the DPS310 and the BMP388 drivers, so the BMP280 run also shows a chip the drivers
    before its own refuse going on
    to the next, and the DPS310 driver finds the SPL07-003, which the host build names SPA06-003. The BMP388
    model gives its readings only after the forced measurement the driver starts. The LPS22DF and the QMP6988
    answer at addresses of their own with no chip at the first one. Each chip gives its name in the
    status and its model's pressure and
    temperature in the barometer's debug values. Over a configuration store of its own."""
    if not built("Barometer"):
        return
    store = os.path.join(work, "baro-chip-eeprom.bin")
    if os.path.exists(store):
        os.remove(store)
    proc, sock = start(image, store)
    try:
        time.sleep(2.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        reply = cli(sock, "set debug_mode = BARO")
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("barometer chip checks have the barometer's debug mode", "debug_mode set to BARO" in reply, repr(reply[-80:]))
    for chip, extra, hectopascal, centidegrees in (("BMP280", {}, 1007, 2508),
                                                   ("DPS310", {"ADAFLIGHT_BARO_CHIP": "DPS310"}, 1010, 2600),
                                                   ("SPA06_003", {"ADAFLIGHT_BARO_CHIP": "SPL07"}, 1010, 2600),
                                                   ("MS5611", {"ADAFLIGHT_BARO_CHIP": "MS5611"}, 1000, 2007),
                                                   ("BMP388", {"ADAFLIGHT_BARO_CHIP": "BMP388"}, 1013, 2499),
                                                   ("LPS22DF", {"ADAFLIGHT_BARO_CHIP": "LPS22DF"}, 1013, 2500),
                                                   ("QMP6988", {"ADAFLIGHT_BARO_CHIP": "QMP6988"}, 1013, 2546),
                                                   ("BMP085", {"ADAFLIGHT_BARO_CHIP": "BMP085"}, 700, 1500)):
        proc, sock = start(image, store, extra)
        try:
            time.sleep(5.0)
            values = debug_values(sock)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            status = cli(sock, "status")
            tasks = cli(sock, "tasks", wait=1.5)
        finally:
            stop(proc)
            sock.close()
        rate = re.search(r"BARO\)\s+(\d+)", tasks)
        low, high = (70, 90) if chip == "LPS22DF" else (10, 45)
        check(f"the task list counts one run for each of the {chip}'s cycles",
              rate is not None and low <= int(rate.group(1)) <= high, repr(rate and rate.group(0)))
        check(f"the board's barometer code finds the model's {chip}", f"BARO: {chip}" in status, repr(status[:400]))
        check(f"the {chip} model's pressure and temperature reach the barometer",
              values[1:3] == [hectopascal, centidegrees], repr(values))


def compass_rate_checks(image, work):
    """The compass task over the host's compass models on the first I2C bus. A run starts a read and a later one takes
    it, and the task list counts a cycle once. An HMC5883's cycle takes 11.7 ms, which makes 86 per second. The other
    three chips measure 100 times per second. Their cycle takes 8.5 ms, which makes 117. The AK9916 model has no data
    until its driver has set the chip's mode again."""
    if not built("Compass"):
        return
    store = os.path.join(work, "compass-rate-eeprom.bin")
    proc, sock = start(image, store)
    try:
        time.sleep(2.0)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        reply = cli(sock, "set mag_i2c_device = 1")
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    check("compass checks have a compass bus", "mag_i2c_device set to 1" in reply, repr(reply[-80:]))
    for chip, expected, slowest, fastest in (
            ("HMC5883", [95, 210, 430], 60, 95), ("AK9916", [96, 210, 429], 80, 120),
            ("MMC560X", [95, 210, 430], 80, 120), ("BMM350", [95, 210, 430], 80, 120)):
        proc, sock = start(image, store, {"ADAFLIGHT_MAG_CHIP": chip})
        try:
            time.sleep(4.0)
            imu = msp(sock, 102)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            status = cli(sock, "status")
            tasks = cli(sock, "tasks", wait=1.5)
        finally:
            stop(proc)
            sock.close()
        field = struct.unpack("<9h", imu[:18])[6:] if imu and len(imu) >= 18 else ()
        check(f"the compass code finds the model's {chip}", chip in status, repr(status[:400]))
        check(f"the {chip} model's field reaches the IMU reply", sorted(map(abs, field)) == expected, repr(field))
        rate = re.search(r"COMPASS\)\s+(\d+)", tasks)
        check(f"the task list counts one run for each {chip} read",
              rate is not None and slowest <= int(rate.group(1)) <= fastest, repr(rate and rate.group(0)))


def bus_pin_checks(image, work):
    """An I2C bus that shares its clock pin B06 with other functions. The status names a barometer on that bus when the
    bus gets the pin, and none when another function gets it. Over a configuration store of its own."""
    store = os.path.join(work, "bus-pin-eeprom.bin")

    def barometer(*lines):
        """Whether the status names a barometer at the start after these lines and a save."""
        for change in (lines, None):
            proc, sock = start(image, store)
            try:
                time.sleep(3.0)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                if change is None:
                    status = cli(sock, "status")
                    return "BARO: BMP280" in status, status[:400]
                replies = [cli(sock, line) for line in change]
                bad = [reply for reply in replies if "ERROR" in reply or "Invalid" in reply]
                check("I2C pin checks have their settings", not bad, repr(bad))
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()

    for name, expected, lines in (
            ("starts with an LED strip on its pin and no LED set up", True,
             ("resource LED_STRIP 1 B06", "feature LED_STRIP")),
            ("stays off with an LED strip on its pin and an LED set up", False, ("led 0 0,0::C:2",)),
            ("starts with a GPS port on its pin and the GPS feature off", True,
             ("resource LED_STRIP 1 NONE", "resource SOFTSERIAL_RX 1 B06", "feature SOFTSERIAL", "feature -GPS",
              "set gps_uart = SOFT1")),
            ("stays off with a GPS port on its pin and the GPS feature on", False, ("feature GPS",)),
            ("stays off with a motor on its pin", False,
             ("feature -GPS", "resource SOFTSERIAL_RX 1 NONE", "resource MOTOR 1 B06")),
            ("starts with an unused motor on its pin", True, ("resource MOTOR 1 B00", "resource MOTOR 5 B06")),
            ("stays off with a servo on its pin", False, ("resource MOTOR 5 NONE", "resource SERVO 1 B06")),
            ("stays off with a PWM receiver on its pin", False,
             ("resource SERVO 1 NONE", "feature -RX_SERIAL", "feature RX_PARALLEL_PWM", "resource PWM 2 B06"))):
        found, status = barometer(*lines)
        check("I2C bus " + name, found == expected, repr(status))


def older_i2c_group(store):
    """Rewrites the store's I2C group to an older image's form: version 1 and no pins."""
    with open(store, "rb") as f:
        data = bytearray(f.read())
    at, found = 2, False
    while size := int.from_bytes(data[at:at + 2], "little"):
        if int.from_bytes(data[at + 2:at + 4], "little") == 518:
            check("stored I2C group has the board's pins", (data[at + 4], data[at + 6], data[at + 7]) == (2, 38, 39),
                  repr(bytes(data[at:at + size])))
            data[at + 4] = 1
            for bus in range(3):
                data[at + 6 + 5 * bus] = data[at + 7 + 5 * bus] = 0
            found = True
        at += size
    check("store has an I2C group", found, "none")
    data[at + 2:at + 4] = (binascii.crc_hqx(bytes(data[:at + 2]), 0xFFFF) ^ 0xFFFF).to_bytes(2, "big")
    with open(store, "wb") as f:
        f.write(data)


def pin_setting_checks(image, work):
    """Pull resistors and I2C speeds from the settings, over a configuration store of its own. The image logs each
    pull resistor of the named pins, each I2C bus start with its speed and pins, and each UART start with its pins."""
    store = os.path.join(work, "pin-setting-eeprom.bin")
    log = os.path.join(work, "pin-setting-log.txt")

    def logged(*lines, kinds=("pull", "i2c")):
        """Lines of these kinds in a start's log, without their times, after these lines and a save."""
        for change in (lines, None):
            proc, sock = start(image, store, {"ADAFLIGHT_PIN_LOG": log, "ADAFLIGHT_PIN_LOG_PINS": "E07,E08,E09"})
            try:
                time.sleep(3.0)
                if change is None:
                    with open(log, encoding="ascii") as text:
                        return [line.split()[1:] for line in text if line.split()[1] in kinds]
                sock.sendall(b"#")
                read_all(sock, 0.8)
                replies = [cli(sock, line) for line in change]
                bad = [reply for reply in replies if "ERROR" in reply or "Invalid" in reply]
                check("pin setting checks have their settings", not bad, repr(bad))
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()

    found = logged("set i2c1_clockspeed_khz = 800")
    check("I2C bus runs at 400 kHz with a faster setting", found == [["i2c", "1", "400", "B06", "B07"]], repr(found))
    found = logged("set i2c1_clockspeed_khz = 100", "resource PULLUP 1 E07", "resource PULLDOWN 4 E08")
    check("I2C bus runs at a slower setting", ["i2c", "1", "100", "B06", "B07"] in found, repr(found))
    check("pull resistors of pins follow their settings",
          sorted(line for line in found if line[0] == "pull") == [["pull", "E07", "up"], ["pull", "E08", "down"]],
          repr(found))
    os.remove(store)
    found = logged("resource I2C_SCL 1 B08", "resource I2C_SDA 1 B09", "resource I2C_SCL 2 B10",
                   "resource I2C_SDA 2 B11")
    check("I2C bus does not start on the camera control pin", found == [["i2c", "2", "400", "B10", "B11"]], repr(found))
    found = logged("resource CAMERA_CONTROL 1 NONE")
    check("I2C buses start on stored pins",
          found == [["i2c", "1", "400", "B08", "B09"], ["i2c", "2", "400", "B10", "B11"]], repr(found))
    found = logged("resource I2C_SCL 1 E07", "resource I2C_SDA 2 NONE")
    check("I2C bus does not start on another pin or on none", found == [], repr(found))
    found = logged("resource I2C_SCL 1 B06", "resource I2C_SDA 1 B07", "resource BEEPER 1 B07")
    check("I2C bus does not start on the beeper's pin", found == [], repr(found))
    found = logged("resource BEEPER 1 NONE", "resource LED 1 B07")
    check("I2C bus does not start on a status LED's pin", found == [], repr(found))
    found = logged("resource LED 1 NONE", "resource OSD_CS 1 B06")
    check("I2C bus does not start on the OSD chip's select pin", found == [], repr(found))
    os.remove(store)

    def receiver_port(*lines):
        """UART3's start line in the log after these lines."""
        return [line for line in logged(*lines, kinds=("uart",)) if line[1] == "3"]

    found = receiver_port("feature RX_SERIAL", "set serialrx_provider = CRSF", "set rx_uart = UART3")
    check("receiver port starts on its board's pins", found == [["uart", "3", "B10", "B11"]], repr(found))
    found = receiver_port("resource SERIAL_TX 3 C10", "resource SERIAL_RX 3 C11")
    check("receiver port starts on stored pins", found == [["uart", "3", "C10", "C11"]], repr(found))
    found = receiver_port("resource SERIAL_TX 3 E07")
    check("receiver port leaves a pin of no UART alone", found == [["uart", "3", "NONE", "C11"]], repr(found))
    found = receiver_port("resource SERIAL_RX 3 NONE")
    check("receiver port without a usable pin does not start", found == [], repr(found))
    logged("resource SERIAL_TX 3 NONE", "set rx_uart = NONE", "set msp_3_uart = UART3")
    proc, sock = start(image, store)
    try:
        time.sleep(3.0)
        listed = msp(sock, 54)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        text = cli(sock, "peripherals", 1.5)
    finally:
        stop(proc)
        sock.close()
    check("peripheral list names a UART without pins and opens no MSP line on it",
          "serial UART3 (no pins): msp_3\r\n" in text, text[-400:])
    check("MSP's port list leaves out a UART without pins",
          bool(listed) and 51 in listed[::7] and 53 not in listed[::7], repr(listed))
    os.remove(store)
    logged("set i2c1_clockspeed_khz = 100", "set small_angle = 33")
    older_i2c_group(store)
    proc, sock = start(image, store, {"ADAFLIGHT_PIN_LOG": log, "ADAFLIGHT_PIN_LOG_PINS": "E07"})
    try:
        time.sleep(3.0)
        with open(log, encoding="ascii") as text:
            found = [line.split()[1:] for line in text if line.split()[1] == "i2c"]
        sock.sendall(b"#")
        read_all(sock, 0.8)
        angle = cli(sock, "get small_angle")
    finally:
        stop(proc)
        sock.close()
    check("I2C bus of an older configuration starts on its board's pins",
          found == [["i2c", "1", "400", "B06", "B07"]], repr(found))
    check("other settings of an older configuration stay", "small_angle = 33" in angle, repr(angle))


def rtc6705_checks(image, work):
    """An RTC6705 video transmitter on four pins of the host board, then on an SPI bus, over a configuration store
    of its own. The image logs those pins' levels and that bus's transfers, and the checks read the register writes
    out of that log."""
    store = os.path.join(work, "rtc6705-eeprom.bin")
    log = os.path.join(work, "rtc6705-pins.txt")
    select, clock, data, power = "C13", "C14", "C15", "B11"
    logging = {"ADAFLIGHT_PIN_LOG": log, "ADAFLIGHT_PIN_LOG_PINS": ",".join((select, clock, data, power))}
    low_power, full_power = 0x407D, 0x4FBD
    order, selects = [], []
    if os.path.exists(store):
        os.remove(store)

    def configure(*lines):
        proc, sock = start(image, store)
        try:
            time.sleep(2.0)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            replies = [cli(sock, line) for line in lines]
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
            return replies
        finally:
            stop(proc)
            sock.close()

    def frequency(mhz):
        """The two register writes of a frequency: the reference divider, then the steps of 40 kHz split by 64."""
        steps = mhz * 1000 // 40
        return [(0, 400), (1, (steps // 64) << 7 | steps % 64)]

    def activity():
        """The log so far as power changes (ms, on) and register writes (ms, address, value, bits). A software SPI
        write is the data pin's level at each rise of the clock while the select pin is low, lowest bit first. A
        bus write is four bytes, each sent highest bit first."""
        try:
            with open(log) as f:
                lines = [line.split() for line in f.read().splitlines()]
        except OSError:
            lines = []
        level = {select: 1, clock: 1, data: 1, power: 1}
        powers, writes, bits, began, idle = [], [], [], 0, False
        order.clear()
        selects.clear()
        for line in lines:
            if len(line) == 4 and line[1] == "pin":
                at, pin, value = int(line[0]), line[2], int(line[3])
                level[pin] = value
                if pin == power:
                    powers.append((at, value == 0))
                    order.append("on" if value == 0 else "off")
                elif pin == select and value == 0:
                    bits, began, idle = [], at, level[clock] == 0
                elif pin == select and bits:
                    word = sum(bit << k for k, bit in enumerate(bits))
                    writes.append((began, word & 0xF, word >> 5, len(bits), word >> 4 & 1))
                    order.append("write")
                    selects.append(at - began < 50 and idle and level[clock] == 0)
                    bits = []
                elif pin == clock and value == 1 and level[select] == 0:
                    bits.append(level[data])
            elif len(line) == 4 and line[1] == "spi" and len(line[3]) == 8:
                sent = bytes.fromhex(line[3])
                word = sum(int(f"{b:08b}"[::-1], 2) << 8 * k for k, b in enumerate(sent))
                writes.append((int(line[0]), word & 0xF, word >> 5 & 0xFFFFF, 32 if word >> 25 == 0 else 0,
                               word >> 4 & 1))
                order.append("write")
                selects.append(level[select] == 0)
        return powers, writes

    def registers(writes):
        return [(address, value) for _, address, value, _, _ in writes]

    def started(name):
        """A start's activity: the power register written once before the transmitter has power, as the control
        layer's first pass leaves it, then power, a wait of 350 ms or more, and the stored power and frequency."""
        powers, writes = activity()
        waited = writes[1][0] - powers[0][0] if len(writes) > 1 and powers else -1
        check(f"{name} gets power once after a start, between two writes of its power register",
              order[:3] == ["write", "on", "write"] and order.count("on") == 1 and "off" not in order, repr(order))
        check(f"{name}'s writes after its power come 350 ms or more later", 350 <= waited < 1500,
              f"{waited} {powers} {writes[:2]}")
        check(f"{name}'s writes at a start are its power register twice, then its frequency registers",
              registers(writes) == [(7, low_power)] * 2 + frequency(5658), repr(registers(writes)))
        check(f"{name}'s select pin is low at each write and for no longer, with a clock that rests low",
              len(selects) == len(writes) and all(selects), repr(selects))
        return writes

    # Bands that are not from a factory reach a transmitter as frequencies, the one thing an RTC6705 takes.
    table = ("vtxtable bands 5", "vtxtable channels 8",
             "vtxtable band 1 BOSCAM_A A CUSTOM 5865 5845 5825 5805 5785 5765 5745 5725",
             "vtxtable band 2 BOSCAM_B B CUSTOM 5733 5752 5771 5790 5809 5828 5847 5866",
             "vtxtable band 3 BOSCAM_E E CUSTOM 5705 5685 5665 5645 5885 5905 5925 5945",
             "vtxtable band 4 FATSHARK F CUSTOM 5740 5760 5780 5800 5820 5840 5860 5880",
             "vtxtable band 5 RACEBAND R CUSTOM 5658 5695 5732 5769 5806 5843 5880 5917",
             "vtxtable powerlevels 3", "vtxtable powervalues 1 2 3", "vtxtable powerlabels 25 200 500")
    replies = configure(f"resource VTX_CS 1 {select}", f"resource VTX_CLK 1 {clock}", f"resource VTX_DATA 1 {data}",
                        f"resource VTX_POWER 1 {power}", *table)
    check("RTC6705 pins are set as resources", all(f"Resource is set to {pin}" in text for pin, text
                                                    in zip((select, clock, data, power), replies)), repr(replies[:4]))
    configure("set vtx_band = 5", "set vtx_channel = 1", "set vtx_power = 1")
    # A start: power on, the boot wait without a stop of the task loop, then the stored power and frequency.
    proc, sock = start(image, store, logging)
    try:
        time.sleep(4.0)
        writes = started("RTC6705")
        check("each RTC6705 write has 25 bits with its write bit set",
              bool(writes) and all(count == 25 and flag == 1 for _, _, _, count, flag in writes), repr(writes))
        config = msp(sock, 88)
        check("MSP VTX config names a ready RTC6705 on its stored channel",
              config is not None and len(config) >= 8 and config[0] == 1 and config[1:3] == bytes([5, 1])
              and config[5:7] == (5658).to_bytes(2, "little") and config[7] == 1, repr(config))
        status = msp2(sock, 0x3004)
        check("MSP device status names a ready RTC6705 with its power index and frequency, out of pit mode",
              status == bytes([1, 1, 1, 0, 0, 1, 1, 1]) + (5658).to_bytes(2, "little") + bytes([1, 0, 0, 0, 0, 0, 0]),
              repr(status))
        sock.sendall(b"#")
        read_all(sock, 0.8)
        text = cli(sock, "tasks", 1.5)
        row = [line.split(")")[-1].split() for line in text.splitlines() if "VTXCTRL" in line]
        longest = int(row[0][1]) if row and len(row[0]) > 1 and row[0][1].isdigit() else -1
        check("VTX task takes no boot wait's time", 0 <= longest < 100_000, f"{longest} {row}")
        cli(sock, "exit", 1.0)
    finally:
        stop(proc)
        sock.close()
    # A channel and a power from an MSP write while the image runs, then pit mode on and off.
    if os.path.exists(log):
        os.remove(log)
    proc, sock = start(image, store, logging)
    try:
        time.sleep(4.0)
        _, start_writes = activity()
        ack = msp(sock, 89, (1).to_bytes(2, "little") + bytes([3, 0]))
        found, seen = until(lambda: registers(activity()[1])[len(start_writes):],
                            lambda new: len(new) >= 3, wait=5.0)
        check("an MSP write moves an RTC6705 to its channel and power",
              ack == b"" and sorted(seen) == sorted([(7, full_power)] + frequency(5845)), f"{ack!r} {seen}")
        count = len(activity()[1])
        msp(sock, 89, (1).to_bytes(2, "little") + bytes([3, 1]))
        found, seen = until(lambda: activity()[0], lambda p: [on for _, on in p] == [True, False], wait=5.0)
        check("pit mode takes an RTC6705's power", found and len(activity()[1]) == count, f"{seen} {count}")
        status = msp2(sock, 0x3004)
        check("MSP device status names an RTC6705 in pit mode on its new channel",
              status == bytes([1, 1, 1, 0, 0, 1, 3, 1]) + (5845).to_bytes(2, "little") + bytes([1, 1, 0, 0, 0, 0, 0]),
              repr(status))
        msp(sock, 89, (1).to_bytes(2, "little") + bytes([3, 0]))
        found, seen = until(lambda: activity(), lambda a: len(a[1]) >= count + 3, wait=5.0)
        powers, writes = activity()
        waited = writes[count][0] - powers[-1][0] if found and powers else -1
        check("leaving pit mode powers an RTC6705, waits and writes its power and frequency",
              found and [on for _, on in powers] == [True, False, True] and 350 <= waited < 1500
              and registers(writes[count:]) == [(7, full_power)] + frequency(5845),
              f"{powers} {waited} {registers(writes[count:])}")
    finally:
        stop(proc)
        sock.close()
    # A serial transmitter that is configured takes the RTC6705's place, and its power stays off. The device
    # status reply names that transmitter's kind.
    for kind, code in (("SMARTAUDIO", 3), ("MSP", 5)):
        configure("set vtx_uart = UART6", f"set vtx_type = {kind}")
        if os.path.exists(log):
            os.remove(log)
        proc, sock = start(image, store, logging)
        try:
            time.sleep(4.0)
            config = msp(sock, 88)
            status = msp2(sock, 0x3004)
            powers, writes = activity()
            check(f"a configured {kind} transmitter takes an RTC6705's place, in MSP device status too",
                  config is not None and config[:1] == bytes([code]) and powers == [] and writes == []
                  and status is not None and status[:1] == bytes([code]), f"{config!r} {status!r} {powers} {writes}")
        finally:
            stop(proc)
            sock.close()
    # The same transmitter on an SPI bus in place of its clock and data pins.
    configure("set vtx_type = NONE", "set vtx_uart = NONE", "set vtx_spi_bus = 1", "set vtx_band = 5",
              "set vtx_channel = 1", "set vtx_power = 1")
    if os.path.exists(log):
        os.remove(log)
    proc, sock = start(image, store, dict(logging, ADAFLIGHT_PIN_LOG_SPI="1"))
    try:
        time.sleep(4.0)
        writes = started("an RTC6705 on an SPI bus")
        check("each bus write has its 25 bits in four bytes with its write bit set",
              bool(writes) and all(count == 32 and flag == 1 for _, _, _, count, flag in writes), repr(writes))
    finally:
        stop(proc)
        sock.close()
    # Without a select pin, or with neither a bus nor both software SPI pins, there is no transmitter.
    for lines, name in ((("resource VTX_CS 1 NONE",), "a select pin"),
                        ((f"resource VTX_CS 1 {select}", "set vtx_spi_bus = 0", "resource VTX_CLK 1 NONE"),
                         "a bus or a clock pin")):
        configure(*lines)
        if os.path.exists(log):
            os.remove(log)
        proc, sock = start(image, store, logging)
        try:
            time.sleep(3.0)
            config = msp(sock, 88)
            powers, writes = activity()
            check(f"an RTC6705 without {name} is no transmitter",
                  config is not None and len(config) >= 1 and config[0] == 0xFF and writes == []
                  and all(not on for _, on in powers), f"{config!r} {powers} {writes}")
        finally:
            stop(proc)
            sock.close()


def stop(proc):
    """The image killed, and its exit waited for, so the next start cannot reach its ports."""
    if proc.poll() is None:
        proc.kill()
    proc.wait(timeout=10)


def start(image, store, extra=None, port=PORT):
    env = dict(os.environ, ADAFLIGHT_EEPROM=store, ADAFLIGHT_OSD_SCREEN=store + ".osd.txt",
               ADAFLIGHT_DSHOT_LOG=store + ".dshot.txt", ADAFLIGHT_SERVO_LOG=store + ".servo.txt",
               ADAFLIGHT_PWM_LOG=store + ".pwm.txt", ADAFLIGHT_LED_LOG=store + ".led.txt",
               ADAFLIGHT_CAMERA_LOG=store + ".camera.txt", ADAFLIGHT_BEEPER_LOG=store + ".beeper.txt",
               ADAFLIGHT_ARMING_LOG=store + ".arming.txt",
               **(extra or {}))
    proc = subprocess.Popen([image], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if port is None:
        return proc, None
    deadline = time.time() + 15
    while time.time() < deadline:
        try:
            sock = socket.create_connection(("127.0.0.1", port), timeout=1)
            sock.settimeout(0.3)
            return proc, sock
        except OSError:
            if proc.poll() is not None:
                break
            time.sleep(0.1)
    proc.kill()
    raise SystemExit(f"host: the image did not open its port {port}")


def arming_events(store):
    """The image's arm and disarm events since its store was made: uptime in milliseconds, and a disarm's reason."""
    try:
        with open(store + ".arming.txt") as f:
            return f.read().splitlines()
    except OSError:
        return []


def read_all(sock, wait):
    data = b""
    deadline = time.time() + wait
    while time.time() < deadline:
        try:
            chunk = sock.recv(8192)
        except socket.timeout:
            continue
        except OSError:
            break
        if not chunk:
            break
        data += chunk
    return data


def whole_reply(data, cmd):
    """Whether the bytes have a whole answer to an MSP command, and its payload, None for a refusal. An answer to an
    earlier command is passed over."""
    at = data.find(b"$")
    while at >= 0:
        frame = data[at:]
        if frame[1:3] in (b"M>", b"M!"):
            jumbo = frame[3:4] == b"\xff"
            head = 7 if jumbo else 5
            if len(frame) <= head:
                return False, None
            code, size = frame[4], frame[5] | frame[6] << 8 if jumbo else frame[3]
        elif frame[1:3] in (b"X>", b"X!"):
            head = 8
            if len(frame) <= head:
                return False, None
            code, size = frame[4] | frame[5] << 8, frame[6] | frame[7] << 8
        else:
            at = data.find(b"$", at + 1)
            continue
        if len(frame) <= head + size:
            return False, None
        if code == cmd:
            return True, frame[head:head + size] if frame[2:3] == b">" else None
        at = data.find(b"$", at + head + size + 1)
    return False, None


def msp_answer(sock, cmd, late=3.0):
    """The payload of the answer to an MSP command, None for a refusal or no answer. Checks pace themselves by the half
    second that is read first. An image short of processor time can answer later, so a missing answer gets more time."""
    data = read_all(sock, 0.5)
    found, payload = whole_reply(data, cmd)
    if not found:
        began = time.time()
        while not found and time.time() < began + late:
            more = read_all(sock, 0.1)
            if not more:
                time.sleep(0.02)
            data += more
            found, payload = whole_reply(data, cmd)
        print(f"late: MSP {cmd} " + (f"answered {0.5 + time.time() - began:.1f} s after it" if found else "got no answer"),
              flush=True)
    return payload


def msp(sock, cmd, payload=b""):
    check = len(payload) ^ cmd
    for b in payload:
        check ^= b
    sock.sendall(b"$M<" + bytes([len(payload), cmd]) + payload + bytes([check]))
    return msp_answer(sock, cmd)


def msp2(sock, cmd, payload=b""):
    body = bytes([0]) + cmd.to_bytes(2, "little") + len(payload).to_bytes(2, "little") + payload
    sock.sendall(b"$X<" + body + bytes([crc8(body)]))
    return msp_answer(sock, cmd)


def until(probe, ok, wait=10.0):
    """Reads the probe until ok accepts its value or the wait runs out, and returns the verdict with the last
    value, so a check keeps reading while a loaded host slows the image down."""
    deadline = time.time() + wait
    value = probe()
    while not ok(value) and time.time() < deadline:
        time.sleep(0.25)
        value = probe()
    return ok(value), value


def arming_reasons(sock):
    """The reasons against arming in the status reply, a bit each, or None without a whole reply."""
    status = msp(sock, 150)
    if status is None or len(status) < 16 or len(status) < 21 + status[15]:
        return None
    return int.from_bytes(status[17 + status[15]:21 + status[15]], "little")


def arming_free(sock, wait=20.0):
    """Waits until nothing keeps the craft from arming, for a check that raises the arm switch next. A switch that rises
    while a reason is left becomes one itself, and the craft then stays disarmed until it falls again."""
    return until(lambda: arming_reasons(sock), lambda r: r == 0, wait)


def arm_flag(sock, wait=8.0):
    """Waits until the status reply names the craft armed, and returns the verdict with that reply."""
    return until(lambda: msp(sock, 150), lambda s: bool(s and len(s) > 6 and s[6] & 1), wait)


def stick_gesture(receiver, probe, ok, wait, tries=3):
    """The menu's stick gesture, pitch up with yaw left for 0.3 s and the sticks back at rest, repeated while the
    probe's value does not satisfy ok within the wait: an image short of processor time can miss one gesture.
    Returns the verdict with the last value."""
    for _ in range(tries):
        receiver.set(992, 1811, 992, 172)
        time.sleep(0.3)
        receiver.set(992, 992, 172, 992)
        found = until(probe, ok, wait=wait)
        if found[0]:
            break
    return found


def collect(sock, want, wait):
    """The bytes a socket gives until they hold the wanted text or the wait runs out."""
    data = b""
    deadline = time.time() + wait
    while want not in data and time.time() < deadline:
        data += read_all(sock, 0.2)
    return data


def rc_values(sock):
    """The first four channels of the MSP RC reply, none without a reply."""
    rc = msp(sock, 105)
    return [rc[i] | rc[i + 1] << 8 for i in range(0, 8, 2)] if rc and len(rc) >= 8 else []


def msp_frame(cmd, payload=b""):
    check = len(payload) ^ cmd
    for b in payload:
        check ^= b
    return b"$M<" + bytes([len(payload), cmd]) + payload + bytes([check])


def rc_stream(sock, channels, count):
    """Sends an MSP raw RC frame of the channels at 50 Hz with an RC read after each tenth one, and returns
    the first eight channels of each RC reply."""
    payload = struct.pack(f"<{len(channels)}H", *channels)
    for k in range(count):
        sock.sendall(msp_frame(200, payload))
        if k % 10 == 9:
            sock.sendall(msp_frame(105))
        time.sleep(0.02)
    data = read_all(sock, 0.3)
    seen = []
    i = data.find(b"$M>")
    while 0 <= i and i + 6 <= len(data):
        size, cmd = data[i + 3], data[i + 4]
        body = data[i + 5:i + 5 + size]
        if cmd == 105 and len(body) >= 16:
            seen.append([body[k] | body[k + 1] << 8 for k in range(0, 16, 2)])
        i = data.find(b"$M>", i + 5 + size)
    return seen


def debug_values(sock):
    """The eight debug values of the MSP debug reply, none without a reply."""
    reply = msp(sock, 254)
    return list(struct.unpack("<8h", reply[:16])) if reply and len(reply) >= 16 else []


def dshot_frames(store, wait):
    """The DShot command frames the image logged, as (motor, value, request) lines, once they stop
    changing or the wait runs out."""
    lines = []
    deadline = time.time() + wait
    while time.time() < deadline:
        time.sleep(0.3)
        try:
            with open(store + ".dshot.txt") as log:
                now = [tuple(int(f) for f in line.split(",")) for line in log.read().split()]
        except OSError:
            now = []
        if now and now == lines:
            break
        lines = now
    return lines


def servo_lines(store):
    """The setup and pulse lines of the image's servo log, as lists of their fields."""
    try:
        with open(store + ".servo.txt") as log:
            return [line.split(",") for line in log.read().split()]
    except OSError:
        return []


def pwm_lines(store):
    """The setup and pulse lines of the image's analog motor log, as lists of their fields."""
    try:
        with open(store + ".pwm.txt") as log:
            return [line.split(",") for line in log.read().split()]
    except OSError:
        return []


def camera_lines(store):
    """The setup, key and idle lines of the image's camera control log, as lists of their fields."""
    try:
        with open(store + ".camera.txt") as log:
            return [line.split(",") for line in log.read().split()]
    except OSError:
        return []


def led_lines(store):
    """The color lines of the image's LED strip log, as lists of their fields."""
    try:
        with open(store + ".led.txt") as log:
            return [line.split(",") for line in log.read().split()]
    except OSError:
        return []


def servo_values(sock):
    """The eight servo values of the MSP servo reply, none without a reply."""
    reply = msp(sock, 103)
    return [reply[i] | reply[i + 1] << 8 for i in range(0, 16, 2)] if reply and len(reply) >= 16 else []


def cli(sock, line, wait=0.8):
    sock.sendall(line.encode() + b"\r\n")
    return read_all(sock, wait).decode(errors="replace")


def overlay_led_checks(image, work):
    """An LED with a VTX overlay on a black color, with a SmartAudio transmitter set to 5769 MHz by frequency and then
    with one on a race band channel that reports no pit mode. The LED reaches that frequency's green and stays lit."""
    store = os.path.join(work, "overlay.bin")

    def lit():
        return [line[2] for line in led_lines(store) if line[1] == "0"]

    for version, what, lines in (
            (2, "set by frequency",
             ("feature LED_STRIP", "led 0 0,0::CV:0", "vtxtable bands 1", "vtxtable channels 8",
              "vtxtable band 1 RACEBAND R FACTORY 5658 5695 5732 5769 5806 5843 5880 5917",
              "vtxtable powerlevels 2", "vtxtable powervalues 7 16", "vtxtable powerlabels 25 200",
              "set vtx_uart = UART6", "set vtx_type = SMARTAUDIO", "set vtx_band = 0", "set vtx_channel = 0",
              "set vtx_freq = 5769")),
            (1, "that reports no pit mode", ("set vtx_band = 1", "set vtx_channel = 4", "set vtx_power = 1"))):
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in lines:
                text = cli(sock, line, 0.4)
            last = lines[-1].split()
            check(f"overlay LED's transmitter {what}: {last[1]}", f"{last[1]} set to {last[3]}" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        before = len(lit())
        vtx = SmartAudio(version=version)
        proc, sock = start(image, store)
        vtx.start()
        try:
            reached, colors = until(lambda: lit()[before:], lambda c: c[-1:] == ["00FF6A"], wait=15.0)
            check(f"an overlay LED shows the frequency of a transmitter {what}", reached,
                  repr((colors[-6:], vtx.commands[-4:])))
            time.sleep(1.5)
            check(f"an overlay LED stays lit with a transmitter {what}", reached and lit()[before:] == colors,
                  repr(lit()[before:][-6:]))
        finally:
            vtx.stop.set()
            stop(proc)
            sock.close()


def strip_change_checks(image, work):
    """Two LEDs with fixed colors: the LED low switch darkens both and lights them again. An LED taken out of the layout
    goes dark, and the other one stays lit."""
    store = os.path.join(work, "stripchange.bin")

    def shown():
        colors = {}
        for line in led_lines(store):
            colors[line[1]] = line[2]
        return colors.get("0"), colors.get("1")

    proc, sock = start(image, store)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        for line in ("feature -RX_SERIAL", "feature RX_MSP", "feature LED_STRIP", "led 0 0,0::C:2", "led 1 1,0::C:1",
                     "aux 0 15 0 1700 2100 0 0"):
            text = cli(sock, line)
        check("LED low is on AUX1 for the strip change checks", "aux 0 15 0 1700 2100 0 0" in text, repr(text))
        cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        stop(proc)
        sock.close()
    proc, sock = start(image, store)
    try:
        for switch, colors, what in ((1000, ("FF0000", "FFFFFF"), "light in their colors"),
                                     (2000, ("000000", "000000"), "go dark with LED low"),
                                     (1000, ("FF0000", "FFFFFF"), "light again after LED low")):
            def seen(switch=switch):
                rc_stream(sock, [1500, 1500, 1000, 1500, switch, 1000, 1500, 1500], 25)
                return shown()
            done, last = until(seen, lambda s, colors=colors: s == colors, wait=8.0)
            check(f"both LEDs {what}", done, repr(last))
        sock.sendall(b"#")
        read_all(sock, 0.8)
        cli(sock, "led 1 0,0::C:0")
        done, last = until(shown, lambda s: s == ("FF0000", "000000"), wait=8.0)
        check("an LED taken out of the layout goes dark and the other one stays lit", done, repr(last))
    finally:
        stop(proc)
        sock.close()


def check_unavailable(sock, *names):
    """Checks that the command line lists each named feature as unavailable, enables none of them, and still enables
    another one."""
    lines = {line.split(":")[0]: line.split(":")[1].split() for line in cli(sock, "feature").splitlines()
             if line.startswith(("Enabled:", "Available:", "Unavailable:"))}
    check("feature command lists its three kinds there", len(lines) == 3, repr(lines))
    for name in names:
        listed = [kind for kind, features in lines.items() if name in features]
        check(f"feature {name} is listed as unavailable there", listed == ["Unavailable"], repr(listed))
        text = cli(sock, f"feature {name}")
        check(f"feature {name} cannot be enabled there", f"Unavailable {name}" in text, text[-120:])
    text = cli(sock, "feature MOTOR_STOP")
    check("feature MOTOR_STOP can still be enabled there", "Enabled MOTOR_STOP" in text, text[-120:])
    cli(sock, "feature -MOTOR_STOP")


def simulator_pair_checks(image, work):
    """Simulator packets that a busy host delivers in pairs: two packets 0.3 ms apart look like a simulator more than
    thirty times as fast as real time. The image's clock follows real time after one pair, and with a pair every 60 ms
    it does not run ahead."""
    proc, sock = start(image, os.path.join(work, "simpair.bin"), extra={"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"})
    out = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    done = threading.Event()
    stamp = 0.0

    def pair():
        nonlocal stamp
        for _ in range(2):
            out.sendto(struct.pack("<18d", stamp, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, *[0.0] * 10),
                       ("127.0.0.1", 9003))
            stamp += 0.01
            until_time = time.perf_counter() + 0.0003
            while time.perf_counter() < until_time:
                pass

    def feed():
        while not done.is_set():
            pair()
            time.sleep(0.06)

    def uptime():
        asked = time.monotonic()
        found = re.search(r"System Uptime: (\d+)", cli(sock, "status", wait=1.0))
        return (int(found.group(1)) if found else None), asked

    def growth(act, seconds):
        """How far the image's uptime and real time go on over an act and that many seconds."""
        first, started = uptime()
        act()
        time.sleep(seconds)
        second, ended = uptime()
        return (None if first is None or second is None else second - first), round(ended - started, 2)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        read_all(sock, 0.8)
        grown, real = growth(pair, 3.0)
        check("one pair of simulator packets leaves the image's clock at real time",
              grown is not None and abs(grown - real) <= 2.0, repr((grown, real)))
        grown, real = growth(threading.Thread(target=feed, daemon=True).start, 5.0)
        check("simulator packets in pairs do not drive the image's clock ahead",
              grown is not None and grown <= 1.5 * real + 1.0, repr((grown, real)))
    finally:
        done.set()
        stop(proc)
        sock.close()
        out.close()


def restore_ends(client, work):
    """The MSP client's restore of one line against boards that end it in different ways, side by side. Each board
    answers a line with its echo and a prompt. Gives each check's name with the future of its verdict and of what
    came out."""
    lines = os.path.join(work, "one.txt")
    with open(lines, "w") as out:
        out.write("set p_roll = 51\n")

    def restore(target, opened, answer, stays):
        # A board on a port that opened gives once the client runs. Its answer to the save is none where it closes
        # that port before one, and it stays for the client's next line or closes at once.
        done = subprocess.Popen([client, "restore", target, lines], stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                text=True)
        port = opened()

        def received():
            return os.read(port, 256) if select.select([port], [], [], 40)[0] else b""
        last = received()
        while last not in (b"save\n", b""):
            os.write(port, last + b"\r\n# ")
            if answer is None and last.startswith(b"set"):
                break
            last = received()
        else:
            os.write(port, answer)
        if stays:
            last = received()
        os.close(port)
        said, errors = done.communicate(timeout=60)
        return done.returncode, last, said, errors

    def over_tcp(answer, stays):
        with socket.create_server(("127.0.0.1", 0)) as server:
            server.settimeout(10)
            return restore(f"tcp:127.0.0.1:{server.getsockname()[1]}", lambda: server.accept()[0].detach(), answer, stays)

    def over_serial(answer, stays):
        port, device = pty.openpty()
        try:
            tty.setraw(device)
            return restore(os.ttyname(device), lambda: port, answer, stays)
        finally:
            os.close(device)

    def judged(link, answer, stays, wanted, reason):
        seen = link(answer, stays)
        return seen[:3] == wanted and reason in seen[3] and (reason != "" or seen[3] == ""), repr(seen)
    refused = b"save\r\n###ERROR IN save: PLEASE FIX ERRORS THEN 'SAVE'###\r\n"
    gone = "restored 1 lines; the port closed after save\n"
    cases = (
        ("reports a save that its board refused", over_tcp, refused + b"# ", True, (1, b"exit\n", ""),
         "the board did not save"),
        ("reports a refused save whose port closes before a prompt", over_tcp, refused, False, (1, b"save\n", ""),
         "the board did not save"),
        ("reports a port that closes before its save", over_tcp, None, False, (1, b"set p_roll = 51\n", ""),
         "the port closed before save"),
        ("reports a board that gives no answer to its save", over_tcp, b"", True, (1, b"exit\n", ""),
         "no answer to save"),
        ("says that a port closed with no answer to its save", over_tcp, b"", False, (0, b"save\n", gone), ""),
        ("says that a serial device went away with no answer to its save", over_serial, b"", False,
         (0, b"save\n", gone), ""))
    pool = concurrent.futures.ThreadPoolExecutor(len(cases))
    return [("MSP client's restore " + name, pool.submit(judged, *case)) for name, *case in cases]


class Checks:
    """The smoke's checks in runs that each take the image and a work directory for their files. The runs on the
    first store share its configuration from one to the next, so they go in one part and in their order; every
    other run starts from stores of its own."""

    @staticmethod
    def first_store(image, work):
        store = os.path.join(work, "eeprom.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            api = msp(sock, 1)
            check("MSP API version 1.x", api is not None and len(api) == 3 and api[1] == 1)
            # The default camera control: hardware PWM on the board's camera pin, ENTER at 63 of 128 (1.61 V of
            # 3.3 V through 4.5 k over 4.7 k), a key past the five ignored.
            enter = msp(sock, 98, bytes([0]))
            keys = [line for line in camera_lines(store) if line[0] == "key"]
            check("camera control ENTER key sets the hardware PWM duty while disarmed",
                  enter == b"" and len(keys) == 1 and keys[0][1:5] == ["0", "0", "63", "0"], repr(keys))
            past = msp(sock, 98, bytes([7]))
            check("camera control ignores a key past the five",
                  past == b"" and len([line for line in camera_lines(store) if line[0] == "key"]) == 1)
            variant = msp(sock, 2)
            check("MSP firmware variant ADFL", variant == b"ADFL", repr(variant))
            info = msp(sock, 4) or b""
            check("board information names the USB serial port, the software serial ports and the receiver's bind",
                  len(info) > 7 and info[7] == 0x43, repr(info[:9]))
            active = msp2(sock, 0x300A) or b""
            check("active sensors name the BMP280 and no compass, rangefinder, optical flow or pitot found",
                  active[2:] == bytes([4, 1, 0, 0, 1]), active.hex())
            sonar = msp(sock, 58)
            check("sonar altitude reads zero with no rangefinder found", sonar == bytes(4), repr(sonar))
            taken = msp(sock, 186, bytes([200]))
            analog = msp(sock, 110)
            link = msp(sock, 187)
            check("an RSSI over MSP becomes the RSSI source while no receiver gives one",
                  taken == b"" and link is not None and len(link) == 2 and link[0] == 4, repr(link))
            check("an RSSI over MSP stays in the analog reply past the RSSI updates that follow",
                  analog is not None and len(analog) >= 5 and analog[3] | analog[4] << 8 == 800, repr(analog))
            time.sleep(1.2)
            analog = msp(sock, 110)
            check("an RSSI over MSP reads zero once its timeout passes",
                  analog is not None and len(analog) >= 5 and analog[3] | analog[4] << 8 == 0, repr(analog))
            log_rates = msp(sock, 80)
            check("MSP blackbox reply says whether the build contains a recorder",
                  log_rates is not None and len(log_rates) >= 7 and log_rates[0] == int(contains("Blackbox")),
                  repr(log_rates))
            if contains("Blackbox"):
                check("MSP blackbox reply gives the log's delta frame interval and its intra frame ratio",
                      log_rates is not None and len(log_rates) >= 7 and log_rates[3] == 1 << log_rates[6]
                      and int.from_bytes(log_rates[4:6], "little") == 32 // log_rates[3], repr(log_rates))
            answered = {name: msp(sock, code) is not None
                        for name, code in (("GPS", 132), ("Compass", 133), ("Servos", 120), ("LED_Strip", 48))}
            check("MSP replies of the GPS, the compass, the servos and the LED strip exist where the build contains them",
                  all(answered[name] == contains(name) for name in answered), repr(answered))
            sliders = msp(sock, 140)
            gains = msp(sock, 112)
            raised = bytearray(sliders or bytes(53))
            raised[1] = 120
            stored = msp(sock, 141, bytes(raised))
            tuned = msp(sock, 112)
            check("MSP simplified tuning write stores a slider set and applies it",
                  stored == b"" and msp(sock, 140) == bytes(raised) and gains is not None and tuned is not None
                  and tuned[0] == round(gains[0] * 1.2) and msp(sock, 145) == bytes([1, 1, 1]),
                  f"{stored!r} {gains!r} {tuned!r}")
            refused = msp(sock, 141, bytes([3]) + bytes(raised[1:]))
            check("MSP simplified tuning write refuses a mode past the three",
                  refused is None and msp(sock, 140) == bytes(raised), repr(refused))
            restored = msp(sock, 141, sliders or b"")
            check("MSP simplified tuning write of the first slider set brings the gains back",
                  restored == b"" and msp(sock, 112) == gains, repr(restored))
            info = msp(sock, 5)
            options = [int.from_bytes(info[i:i + 2], "little") for i in range(26, len(info) - 1, 2)] if info else []
            check("MSP build info lists the GPS and the DShot protocol", {16412, 8231} <= set(options), repr(options))
            status = msp(sock, 101)
            if contains("Barometer"):
                check("MSP status with the barometer", status is not None and len(status) > 5
                      and (status[4] | status[5] << 8) & 0x02 != 0)
            time.sleep(1.5)
            altitude = msp(sock, 109)
            check("MSP altitude near the calibrated ground",
                  altitude is not None and len(altitude) >= 4
                  and abs(int.from_bytes(altitude[0:4], "little", signed=True)) < 2000, repr(altitude))
            status = msp(sock, 101)
            vcp = socket.create_connection(("127.0.0.1", VCP_PORT), timeout=1)
            vcp.settimeout(0.3)
            time.sleep(0.2)
            vcp_api = msp(vcp, 1)
            check("MSP over the USB serial port", vcp_api is not None and len(vcp_api) == 3 and vcp_api[1] == 1,
                  repr(vcp_api))
            vcp.close()
            check("MSP status with the gyro", status is not None and len(status) > 5
                  and (status[4] | status[5] << 8) & 0x20 != 0)
            names = msp(sock, 116)
            ids = msp(sock, 119)
            more = msp(sock, 119, bytes([1]))
            check("MSP box names and ids list the boxes the image offers, thirty-two to a page",
                  names is not None and bytes(names).startswith(b"ARM;ANGLE;HORIZON;ALTHOLD;HEADFREE;")
                  and b"AIR MODE" not in names and ids is not None and len(ids) == 32
                  and list(ids[:4]) == [0, 1, 2, 3] and more is not None and list(more) == [54, 57],
                  repr((names, ids, more)))
            motors = msp(sock, 131)
            check("MSP motor configuration counts the mixer's four motors", motors is not None and len(motors) >= 7
                  and motors[6] == 4, repr(motors))
            check("MSP motor configuration shows no DShot telemetry in use", motors is not None and len(motors) >= 9
                  and motors[8] == 0, repr(motors))
            outputs = msp(sock, 104)
            check("MSP motor reply holds the DShot stop while disarmed",
                  outputs is not None and len(outputs) == 16 and outputs == (1000).to_bytes(2, "little") * 4 + bytes(8),
                  repr(outputs))
            ack = msp(sock, 214, b"".join(v.to_bytes(2, "little") for v in [1100, 1200, 1300, 1400] + [1000] * 4))
            check("MSP motor test write accepted", ack == b"", repr(ack))
            time.sleep(0.3)
            outputs = msp(sock, 104)
            values = [int.from_bytes(outputs[i:i + 2], "little") for i in range(0, 8, 2)] if outputs else []
            check("motor test values reach the motors while disarmed",
                  len(values) == 4 and all(abs(v - w) <= 1 for v, w in zip(values, [1100, 1200, 1300, 1400])),
                  repr(values))
            ack = msp(sock, 214, (1000).to_bytes(2, "little") * 8)
            check("motor test stopped", ack == b"", repr(ack))
            ack = msp2(sock, 0x3003, bytes([0, 255, 1, 1]))
            check("MSP DShot beacon queued", ack == b"", repr(ack))
            frames = dshot_frames(store, 5.0)
            check("beacon goes out once to each motor with a telemetry request",
                  sorted(frames) == [(m, 1, 1) for m in range(4)], repr(frames))
            sock.sendall(b"#")
            banner = read_all(sock, 0.8).decode(errors="replace")
            check("command line entered", "Entering CLI Mode" in banner, banner[:80])
            text = cli(sock, "status")
            check("status names the gyro", "GYRO:" in text)
            check("status holds arming in the command line", "CLI" in text.split("Arming disable flags:")[-1])
            check("status keeps the motor protocol reason off with the DShot outputs driven",
                  "Arming disable flags:" in text and "MOTOR_PROTO" not in text.split("Arming disable flags:")[-1],
                  text.split("Arming disable flags:")[-1].strip()[:80])
            text = cli(sock, "tasks")
            check("tasks run the gyro and the PID loop", "GYRO" in text and "PID" in text)
            text = cli(sock, "status")
            if contains("Barometer"):
                check("status names the barometer on its bus", "BARO" in text and "BMP280" in text, text[:200])
            text = cli(sock, "options")
            numbers = {int(w) for w in text.split() if w.isdigit()}
            check("options list the GPS, the OSD chip, the servos and the motor protocols",
                  {16412, 16416, 16420, 8230, 8231, 8232, 8233, 8235} <= numbers, text[-160:])
            check("options list the SRXL2 receiver", 4105 in numbers, text[-160:])
            for feature, number in (("LTM_Telemetry", 12304), ("MAVLink_Telemetry", 12305), ("IBus_Telemetry", 12303),
                                    ("Rangefinder", 16429), ("Jeti_EX_Bus", 4101), ("SUMD", 4106),
                                    ("SUMH", 4107), ("MAVLink_Receiver", 4109), ("Wing", 16424)):
                check(f"options list {feature} as the build contains it", (number in numbers) == contains(feature),
                      f"{number} {'in' if number in numbers else 'not in'} the list")
            text = cli(sock, "dshotprog 0 7")
            check("dshotprog sends its command", "Using output 0." in text and "Command Sent: 7" in text, text[-120:])
            frames = dshot_frames(store, 3.0)
            check("spin direction goes ten times to motor 0 alone", frames[4:] == [(0, 7, 1)] * 10, repr(frames[4:]))
            text = cli(sock, "set gyro_lpf1_static_hz = 321")
            check("set accepted", "gyro_lpf1_static_hz set to 321" in text, text[-120:])
            text = cli(sock, "feature OSD")
            check("OSD feature on", "Enabled" in text, text[-120:])
            text = cli(sock, "set osd_displayport_device = MAX7456")
            check("OSD display device set", "osd_displayport_device set to MAX7456" in text, text[-120:])
            text = cli(sock, "set vcd_video_system = PAL")
            check("analog video system set", "vcd_video_system set to PAL" in text, text[-120:])
            text = cli(sock, "set rx_uart = UART3")
            check("receiver port assigned", "rx_uart set to UART3" in text, text[-120:])
            text = cli(sock, "set gps_provider = NMEA")
            check("GPS provider set", "gps_provider set to NMEA" in text, text[-120:])
            text = cli(sock, "set gps_uart = UART4")
            check("GPS port assigned", "gps_uart set to UART4" in text, text[-120:])
            text = cli(sock, "set altitude_source = GPS_ONLY")
            check("altitude from GPS alone for its checks", "altitude_source set to GPS_ONLY" in text, text[-120:])
            text = cli(sock, "feature GPS")
            check("GPS feature on", "Enabled GPS" in text, text[-120:])
            text = cli(sock, "set failsafe_procedure = GPS-RESCUE")
            check("GPS rescue as the failsafe procedure", "failsafe_procedure set to GPS-RESCUE" in text, text[-120:])
            text = cli(sock, "set blackbox_device = SERIAL")
            check("flight log device set", "blackbox_device set to SERIAL" in text, text[-120:])
            text = cli(sock, "set blackbox_uart = UART6")
            check("flight log port assigned", "blackbox_uart set to UART6" in text, text[-120:])
            text = cli(sock, "set blackbox_mode = ALWAYS")
            check("flight log always on", "blackbox_mode set to ALWAYS" in text, text[-120:])
            text = cli(sock, "set debug_mode = ANGLERATE")
            check("debug mode set to the rate setpoints", "debug_mode set to ANGLERATE" in text, text[-120:])
            text = cli(sock, "adjrange 0 0 0 900 2100 1 0 0 0")
            check("RC rate adjustment on AUX1 set", "adjrange 0 0 0 900 2100 1 0 0 0" in text, text[-120:])
            cli(sock, "set craft_name = ADAHOST")
            text = cli(sock, "set osd_craft_name_pos = 2122")
            check("craft name element placed", "osd_craft_name_pos set to 2122" in text, text[-120:])
            text = cli(sock, "set osd_rtc_date_time_pos = 2177")
            check("clock element placed", "osd_rtc_date_time_pos set to 2177" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
            check("save restarts the image", proc.returncode == 0)
        finally:
            stop(proc)
            sock.close()
        check("configuration store written", os.path.exists(store) and os.path.getsize(store) == 8192)
        proc, sock = start(image, store)
        vcp = None
        log = None
        deadline = time.time() + 5
        while log is None and time.time() < deadline:
            try:
                log = socket.create_connection(("127.0.0.1", LOG_PORT), timeout=1)
                log.settimeout(0.3)
            except OSError:
                time.sleep(0.01)
        check("flight log port opened", log is not None)
        receiver = Receiver()
        receiver.start()
        gps = GPS()
        gps.start()
        try:
            time.sleep(2.5)
            combined = msp(sock, 230, bytes([84]))
            osd = msp(sock, 84)
            check("MSP request for several replies finds the MAX7456 before any single OSD read",
                  combined is not None and len(combined) > 1 and combined[1] & 0x31 == 0x31,
                  repr(combined[:2] if combined else combined))
            check("MSP request for several replies has the single OSD reply after its length",
                  osd is not None and combined == bytes([len(osd)]) + osd, repr((combined, osd)))
            check("MSP OSD flags name the MAX7456 found", osd is not None and len(osd) > 0 and osd[0] & 0x31 == 0x31,
                  repr(osd[:1] if osd else osd))
            check("MSP OSD configuration lists every element in a build with the flight plan",
                  osd is not None and len(osd) > 7 and osd[7] == 99, repr(osd[:8] if osd else osd))
            glyph = msp(sock, 87, bytes([0x41, 0x00]) + bytes(range(64)))
            check("MSP font character written", glyph == b"", repr(glyph))
            time.sleep(2.5)
            rc = msp(sock, 105)
            values = [rc[i] | rc[i + 1] << 8 for i in range(0, 8, 2)] if rc and len(rc) >= 8 else []
            check("receiver channels reach the MSP RC reply",
                  len(values) == 4 and all(abs(v - 1500) <= 2 for v in values[:3]) and values[3] <= 1000, repr(values))
            fallbacks = msp(sock, 77)
            check("MSP failsafe channel reply has an entry for each receiver channel",
                  rc is not None and fallbacks is not None and len(rc) >= 8 and len(fallbacks) == 3 * (len(rc) // 2),
                  f"{len(rc or b'')} {len(fallbacks or b'')}")
            link = msp(sock, 187)
            check("MSP transmitter information names the CRSF protocol as the RSSI source",
                  link is not None and len(link) == 2 and link[0] == 6, repr(link))
            receiver.channels[0] = 1811
            full, fast = until(lambda: debug_values(sock), lambda d: len(d) == 8 and d[0] >= 600)
            rates = msp(sock, 111)
            slower = bytearray(rates or bytes(24))
            slower[2] = 40
            sent = msp(sock, 204, bytes(slower))
            taken, slow = until(lambda: debug_values(sock), lambda d: len(d) == 8 and 380 <= d[0] <= 420, wait=5.0)
            check("a roll rate from the configurator changes the running setpoint without a save",
                  full and sent == b"" and taken, f"{fast} {slow}")
            msp(sock, 204, bytes(rates or b""))
            receiver.channels[0] = 992
            until(lambda: debug_values(sock), lambda d: len(d) == 8 and abs(d[0]) <= 5, wait=5.0)
            raw = msp(sock, 106)
            lat = int.from_bytes(raw[2:6], "little", signed=True) if raw and len(raw) >= 10 else 0
            lon = int.from_bytes(raw[6:10], "little", signed=True) if raw and len(raw) >= 10 else 0
            check("GPS fix reaches the raw GPS reply",
                  raw is not None and len(raw) >= 10 and raw[0] != 0 and raw[1] == 10 and lat == 481173000
                  and abs(lon - 115166667) <= 10, repr(raw[:10] if raw else raw))
            att = msp(sock, 108)
            yaw = int.from_bytes(att[4:6], "little", signed=True) if att and len(att) >= 6 else None
            check("first GPS fix past 1 m/s turns the heading to the 84.4 degree course",
                  yaw is not None and 83 <= yaw <= 85, repr(att))
            gps.altitude = 555.4
            time.sleep(6.0)
            alt = msp(sock, 109)
            estimate = int.from_bytes(alt[0:4], "little", signed=True) if alt and len(alt) >= 6 else None
            check("position estimate follows a 10 m GPS climb in the MSP altitude reply",
                  estimate is not None and 700 <= estimate <= 1300, repr(alt))
            gps.altitude = 545.4
            tuning = msp(sock, 111)
            before = tuning[0] if tuning else None
            receiver.channels[4] = 1811
            time.sleep(2.5)
            receiver.channels[4] = 992
            time.sleep(0.5)
            tuning = msp(sock, 111)
            after = tuning[0] if tuning else None
            check("AUX1 high steps the RC rate up by the adjustment", before is not None and after is not None
                  and 3 <= after - before <= 7, f"{before} {after}")
            data = read_all(log, 4.0) if log is not None else b""
            head = data.split(b"\n")
            check("flight log header starts the log", data.startswith(b"H Product:Blackbox flight data recorder by Nicholas Sherlock\nH Data version:2\n"),
                  repr(data[:80]))
            check("flight log names the firmware", b"H Firmware type:Adaflight\n" in data and b"H Firmware revision:Adaflight 0.1.0 (0000000) STM32F405\n" in data,
                  repr([l for l in head if l.startswith(b"H Firmware")][:2]))
            check("flight log names the craft", b"H Craft name:ADAHOST\n" in data, repr([l for l in head if l.startswith(b"H Craft")]))
            check("flight log lists the fields", b"H Field I name:loopIteration,time,axisP[0]" in data, repr([l for l in head if l.startswith(b"H Field I name")][:1])[:120])
            names = next((l for l in head if l.startswith(b"H Field I name:")), b"")
            check("flight log lists the barometer altitude of the barometer found", b",baroAlt," in names, repr(names[-160:]))
            check("flight log writes frames", len(data) > 4000 and b"\nI" in data[data.find(b"H Craft name:"):], f"{len(data)} bytes")
            now = int(time.time())
            ack = msp(sock, 246, now.to_bytes(4, "little") + (500).to_bytes(2, "little"))
            check("MSP sets the clock", ack == b"", repr(ack))
            clock = msp(sock, 247)
            read = (calendar.timegm((clock[0] | clock[1] << 8, clock[2], clock[3], clock[4], clock[5], clock[6]))
                    if clock is not None and len(clock) == 9 else None)
            check("MSP clock reply holds the date", read is not None and now <= read <= now + 2, repr(clock))
            stamp = time.gmtime(now)
            vcp = socket.create_connection(("127.0.0.1", VCP_PORT), timeout=1)
            vcp.settimeout(0.3)
            time.sleep(0.2)
            vcp.sendall(b"#")
            banner = read_all(vcp, 0.8).decode(errors="replace")
            check("command line over the USB serial port", "Entering CLI Mode" in banner, banner[:80])
            text = cli(vcp, "get gyro_lpf1_static_hz")
            check("setting kept across the restart", "gyro_lpf1_static_hz = 321" in text, text[-160:])
            text = cli(vcp, "status")
            check("status names the MAX7456 display", "OSD: MAX7456 (30 x 16)" in text,
                  text[text.find("OSD:"):][:40])
            text = cli(vcp, "status")
            flags = text.split("Arming disable flags:")[-1]
            check("receiver link clears the signal loss", "RXLOSS" not in flags and "CLI" in flags, flags.strip()[:80])
            check("status shows the GPS connected", "GPS: connected" in text, text[text.find("GPS:"):][:60])
            found = re.search(r"Current Time: (\d+)-(\d+)-(\d+)T(\d+):(\d+):(\d+)", text)
            shown = calendar.timegm(tuple(int(part) for part in found.groups())) if found else None
            check("status shows the clock that MSP set", shown is not None and now <= shown <= now + 30,
                  text[text.find("System Uptime"):][:80])
            text = cli(vcp, "tasks", 1.5)
            for task, name in (("ALTHOLD", "altitude hold task runs on the position estimate's updates"),
                               ("POSHOLD", "position hold task runs on the position estimate's updates"),
                               ("GPS_RESCUE", "GPS rescue task runs with the rescue as the failsafe procedure")):
                line = next((l for l in text.splitlines() if task in l), "")
                fields = line.split(")")[-1].split()
                rate = int(fields[0]) if fields and fields[0].isdigit() else 0
                check(name, 80 <= rate <= 120, line.strip()[:100])
            time.sleep(5.0)
            try:
                with open(store + ".osd.txt") as f:
                    screen = f.read()
            except OSError:
                screen = ""
            check("OSD draws the craft name", "ADAHOST" in screen, repr(screen[:200]))
            check("OSD draws the date", time.strftime("%Y-%m-%d", stamp) in screen, repr(screen[:200]))
            if built("Menus"):
                def osd_screen():
                    try:
                        with open(store + ".osd.txt") as f:
                            return f.read()
                    except OSError:
                        return ""
                _, screen = stick_gesture(receiver, osd_screen, lambda s: "-- QUICK --" in s or "-- MAIN --" in s, 1.5)
                check("stick gesture opens the menu", "-- QUICK --" in screen or "-- MAIN --" in screen,
                      repr(screen[:300]))
                # Throttle low with yaw left and pitch down starts a gyro calibration outside a menu, which shows as
                # the calibrating reason among the arming disable flags.
                def calibrating():
                    status = msp(sock, 150)
                    if status is None or len(status) < 21 + status[15]:
                        return False
                    at = 16 + status[15]
                    return bool(int.from_bytes(status[at + 1:at + 5], "little") & 0x1000)
                receiver.set(992, 172, 172, 172)
                started = False
                deadline = time.time() + 2.0
                while time.time() < deadline:
                    started = started or calibrating()
                receiver.set(992, 992, 172, 992)
                time.sleep(0.3)
                check("stick command with the menu open starts no gyro calibration", not started)
                text = cli(vcp, "status")
                flags = text.split("Arming disable flags:")[-1]
                check("open menu holds arming", "CMS" in flags, flags.strip()[:80])
            frames = dict(receiver.frames)
            check("telemetry frames reach the receiver port",
                  frames.get(0x1E, 0) > 5 and frames.get(0x08, 0) > 5 and frames.get(0x21, 0) > 5
                  and frames.get(0x02, 0) > 5, repr(frames))
        finally:
            receiver.stop.set()
            gps.stop.set()
            stop(proc)
            sock.close()
            if vcp is not None:
                vcp.close()
            if log is not None:
                log.close()
    @staticmethod
    def sensors_and_plans(image, work):
        # Barometer and compass in the arming logic: the calibrating reason lasts through the barometer's
        # calibration after a start, the gyro calibration sticks level its altitude again, and a compass
        # calibration raises that reason.
        def barometer_arming_checks():
            def disable_flags(link):
                status = msp(link, 150)
                if status is None or len(status) < 21 + status[15]:
                    return None
                at = 16 + status[15]
                return int.from_bytes(status[at + 1:at + 5], "little")

            def calibrating_end(store):
                proc, sock = start(image, store)
                began, last = time.monotonic(), None
                try:
                    while time.monotonic() - began < 6.0:
                        value = disable_flags(sock)
                        if value is not None and value & 0x1000:
                            last = time.monotonic() - began
                        time.sleep(0.1)
                finally:
                    stop(proc)
                    sock.close()
                return last
            store = os.path.join(work, "barocal.bin")
            with_baro = calibrating_end(store)
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "set baro_hardware = NONE")
                check("barometer turned off", "baro_hardware set to NONE" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            without = calibrating_end(store)
            check("calibrating reason lasts through the barometer's calibration",
                  with_baro is not None and without is not None and with_baro - without > 0.8,
                  repr((with_baro, without)))
            store = os.path.join(work, "barolevel.bin")
            sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
            proc, sock = start(image, store, extra=sim_link)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                for line in ("rx_uart = UART3", "altitude_source = BARO_ONLY"):
                    text = cli(sock, f"set {line}")
                    check(f"barometer levelling setting {line}", line.replace(" = ", " set to ") in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store, extra=sim_link)
            receiver = Receiver()
            receiver.start()
            sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            sim.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            sim.bind(("127.0.0.1", 9002))
            sim.settimeout(0.5)
            fed = [0]

            def feed_level(seconds):
                # A level craft at rest at 1600 m, in the Gazebo bridge's order.
                for _ in range(int(seconds * 100)):
                    sim.sendto(struct.pack("<18d", fed[0] * 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0,
                                           0.0, 0.0, 0.0, -105.25, 40.0, 1600.0, 0.0), ("127.0.0.1", 9003))
                    fed[0] += 1
                    time.sleep(0.01)

            def altitude_cm():
                reply = msp(sock, 109)
                return int.from_bytes(reply[0:4], "little", signed=True) if reply and len(reply) >= 4 else None
            try:
                time.sleep(2.5)
                receiver.set(992, 992, 172, 992)
                feed_level(7.0)
                level = altitude_cm()
                check("virtual barometer reads a fed 1600 m before the stick command",
                      level is not None and abs(level - 160000) <= 500, repr(level))
                receiver.set(992, 172, 172, 172)
                feed_level(0.6)
                receiver.set(992, 992, 172, 992)
                trace = []
                for _ in range(24):
                    feed_level(0.5)
                    level = altitude_cm()
                    trace.append(level)
                    if level is not None and abs(level) <= 500:
                        break
                check("gyro calibration sticks level the barometer's altitude again",
                      level is not None and abs(level) <= 500, repr(trace))
                if built("Compass"):
                    value = disable_flags(sock)
                    check("no calibrating reason before a compass calibration",
                          value is not None and not value & 0x1000, repr(value))
                    msp(sock, 206)
                    feed_level(1.5)
                    value = disable_flags(sock)
                    check("compass calibration raises the calibrating reason",
                          value is not None and bool(value & 0x1000), repr(value))
            finally:
                receiver.stop.set()
                stop(proc)
                sock.close()
                sim.close()
        if built("Barometer"):
            barometer_arming_checks()
        # GPS satellite count on the beeper: with a fix from the virtual GPS, the count's switch sounds one short
        # beep per satellite, which the host's beeper log shows as a group of pulses.
        def satellite_beep_checks():
            store = os.path.join(work, "beepgps.bin")
            sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
            proc, sock = start(image, store, extra=sim_link)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                for line in ("feature GPS", "set gps_provider = VIRTUAL", "set rx_uart = UART3",
                             "aux 0 37 1 1700 2100 0 0"):
                    cli(sock, line)
                text = cli(sock, "aux")
                check("satellite count switch set on AUX2", "aux 0 37 1 1700 2100 0 0" in text, text[:200])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store, extra=sim_link)
            receiver = Receiver()
            receiver.start()
            sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            sim.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            sim.bind(("127.0.0.1", 9002))
            sim.settimeout(0.5)
            sent = [0]

            def feed_fix(seconds):
                for _ in range(int(seconds * 100)):
                    sim.sendto(struct.pack("<18d", sent[0] * 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0,
                                           0.0, 0.0, 0.0, -105.25, 40.0, 1600.0, 0.0), ("127.0.0.1", 9003))
                    sent[0] += 1
                    time.sleep(0.01)

            def beeper_log():
                try:
                    with open(store + ".beeper.txt") as f:
                        return [tuple(int(v) for v in line.split(",")) for line in f.read().split()]
                except (OSError, ValueError):
                    return []
            try:
                time.sleep(2.5)
                feed_fix(6.0)
                gps = msp(sock, 106)
                sats = gps[1] if gps and len(gps) > 1 else None
                check("virtual GPS gives twelve satellites for the beeper", gps is not None and gps[0] != 0
                      and sats == 12, repr(gps[:2] if gps else gps))
                before = len(beeper_log())
                receiver.channels = [992, 992, 172, 992, 992, 1811] + [992] * 10
                feed_fix(6.0)
                receiver.channels = [992, 992, 172, 992] + [992] * 12
                feed_fix(1.0)
                starts = [ms for ms, on in beeper_log()[before:] if on == 1]
                groups = []
                for ms in starts:
                    if groups and ms - groups[-1][-1] <= 300:
                        groups[-1].append(ms)
                    else:
                        groups.append([ms])
                sizes = [len(g) for g in groups]
                check("satellite count switch sounds one beep per satellite",
                      len(sizes) >= 2 and all(n == 12 for n in sizes[:-1]), repr(sizes))
            finally:
                receiver.stop.set()
                stop(proc)
                sock.close()
                sim.close()
        if built("GPS"):
            satellite_beep_checks()
        # Headfree offset on the beeper: its switch sets the offset and sounds the beeper with the craft
        # within 45 degrees of level, and stays silent with it rolled further. The simulator's direct attitude
        # rolls the craft.
        def headfree_offset_checks():
            store = os.path.join(work, "headadj.bin")
            sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1", "ADAFLIGHT_SIMULATOR_ATTITUDE": "direct"}
            proc, sock = start(image, store, extra=sim_link)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                for line in ("set rx_uart = UART3", "aux 0 7 1 1700 2100 0 0"):
                    cli(sock, line)
                text = cli(sock, "aux")
                check("headfree offset switch set on AUX2", "aux 0 7 1 1700 2100 0 0" in text, text[:200])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store, extra=sim_link)
            receiver = Receiver()
            receiver.start()
            sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            sim.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            sim.bind(("127.0.0.1", 9002))
            sim.settimeout(0.5)
            sent = [0]

            def feed_roll(seconds, degrees):
                half = math.radians(degrees / 2.0)
                for _ in range(int(seconds * 100)):
                    sim.sendto(struct.pack("<18d", sent[0] * 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, math.cos(half),
                                           math.sin(half), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0),
                               ("127.0.0.1", 9003))
                    sent[0] += 1
                    time.sleep(0.01)

            def beeps():
                try:
                    with open(store + ".beeper.txt") as f:
                        return sum(1 for line in f.read().split() if line.endswith(",1"))
                except OSError:
                    return 0

            def roll_deci():
                reply = msp(sock, 108)
                return int.from_bytes(reply[0:2], "little", signed=True) if reply and len(reply) >= 2 else None
            switch_on = [992, 992, 172, 992, 992, 1811] + [992] * 10
            switch_off = [992, 992, 172, 992] + [992] * 12
            try:
                time.sleep(2.5)
                feed_roll(3.0, 60.0)
                roll = roll_deci()
                check("simulator attitude gives sixty degrees of roll", roll is not None and abs(roll - 600) <= 5,
                      repr(roll))
                before = beeps()
                receiver.channels = switch_on
                feed_roll(2.0, 60.0)
                receiver.channels = switch_off
                feed_roll(0.5, 60.0)
                check("headfree offset switch stays silent beyond 45 degrees", beeps() == before,
                      repr((before, beeps())))
                feed_roll(1.0, 0.0)
                before = beeps()
                receiver.channels = switch_on
                feed_roll(2.0, 0.0)
                receiver.channels = switch_off
                check("headfree offset switch sounds the beeper near level", beeps() > before,
                      repr((before, beeps())))
            finally:
                receiver.stop.set()
                stop(proc)
                sock.close()
                sim.close()
        headfree_offset_checks()
        # DShot beacon before arming: while the beeper switch sends beacon commands, the arm switch arms the
        # craft only 1.2 s after the last one, which the DShot log shows as the time to the first spin direction
        # command.
        def beacon_guard_checks():
            store = os.path.join(work, "beacon.bin")
            sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
            proc, sock = start(image, store, extra=sim_link)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                for line in ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0", "aux 1 13 1 1700 2100 0 0",
                             "beacon RX_SET"):
                    cli(sock, line)
                text = cli(sock, "beacon")
                check("beacon set for the beeper switch", "RX_SET" not in text.split("Disabled:")[-1], text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store, extra=sim_link)
            receiver = Receiver()
            receiver.start()
            sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            sim.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            sim.bind(("127.0.0.1", 9002))
            sim.settimeout(0.5)
            done = threading.Event()

            def feed_level():
                tick = 0
                while not done.is_set():
                    sim.sendto(struct.pack("<18d", tick * 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0,
                                           0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0), ("127.0.0.1", 9003))
                    tick += 1
                    time.sleep(0.01)

            def counts():
                # Beacon commands of tone 1 and spin direction commands in the DShot log.
                try:
                    with open(store + ".dshot.txt") as f:
                        values = [line.split(",")[1] for line in f.read().split()]
                except (OSError, IndexError):
                    values = []
                return values.count("1"), values.count("20")
            threading.Thread(target=feed_level, daemon=True).start()
            sticks = [992, 992, 172, 992]
            try:
                time.sleep(8.0)
                arming_free(sock)
                receiver.channels = sticks + [992, 1811] + [992] * 10
                time.sleep(3.0)
                beacons, spins = counts()
                check("beeper switch sends beacon commands", beacons >= 8, repr(beacons))
                last_beacon, switched, first_spin = None, None, None
                began = time.monotonic()
                while time.monotonic() - began < 6.0 and first_spin is None:
                    now_beacons, now_spins = counts()
                    if now_beacons != beacons:
                        beacons = now_beacons
                        last_beacon = time.monotonic()
                    if switched is not None and now_spins != spins:
                        first_spin = time.monotonic()
                    if switched is None and last_beacon is not None and time.monotonic() - began > 1.0 \
                            and time.monotonic() - last_beacon < 0.03:
                        receiver.channels = sticks + [1811, 1811] + [992] * 10
                        switched = time.monotonic()
                    time.sleep(0.005)
                waited = None if first_spin is None or last_beacon is None else first_spin - last_beacon
                check("arming waits 1.2 s after the last beacon", waited is not None and waited > 1.0, repr(waited))
                time.sleep(0.7)
                status = msp(sock, 150)
                check("craft arms after the beacon guard", status is not None and len(status) > 6 and status[6] & 1 == 1,
                      repr(status))
                receiver.channels = sticks + [992] * 12
                time.sleep(1.0)
            finally:
                done.set()
                receiver.stop.set()
                stop(proc)
                sock.close()
                sim.close()
        beacon_guard_checks()
        # A stall at the start: paused 50 ms between its start-up and its first scheduler pass, as a busy
        # host pauses it, the image still runs its gyro task.
        def start_stall_checks():
            store = os.path.join(work, "stall.bin")
            proc, sock = start(image, store, extra={"ADAFLIGHT_START_STALL_MS": "50"})
            try:
                time.sleep(4.0)
                sock.sendall(b"#")
                read_all(sock, 0.8)

                def gyro_runs():
                    text = cli(sock, "tasks", 1.5)
                    line = next((entry for entry in text.splitlines() if "GYRO)" in entry), "")
                    fields = line.split(")")[-1].split()
                    return (int(fields[7]) if len(fields) > 7 and fields[7].isdigit() else None), line
                first, line = gyro_runs()
                time.sleep(1.0)
                second, line = gyro_runs()
                ran = None if first is None or second is None else (second - first if second >= first else second)
                check("gyro task runs after a stall at the start", ran is not None and ran >= 500, line.strip()[:100])
            finally:
                stop(proc)
                sock.close()
        start_stall_checks()
        # Accelerometer need of the OSD: with no accelerometer calibration stored, a visible artificial horizon
        # or the max G force statistic keeps the craft from arming until one is made.
        def osd_accelerometer_checks():
            store = os.path.join(work, "osdacc.bin")

            def reasons_then(lines):
                # The arming disable reasons of this start, then the settings for the next one.
                proc, sock = start(image, store)
                try:
                    time.sleep(5.0)
                    sock.sendall(b"#")
                    read_all(sock, 0.8)
                    text = cli(sock, "status", 1.5)
                    for line in lines:
                        reply = cli(sock, f"set {line}")
                        check(f"OSD accelerometer setting {line}", line.replace(" = ", " set to ") in reply, reply[-120:])
                    if lines:
                        cli(sock, "save", wait=2.0)
                        proc.wait(timeout=10)
                    return text.split("Arming disable flags:")[-1]
                finally:
                    stop(proc)
                    sock.close()
            reasons = reasons_then(["osd_ah_pos = 2177"])
            check("no accelerometer calibration reason on a fresh configuration", "NO_ACC_CAL" not in reasons,
                  reasons.strip()[:80])
            reasons = reasons_then(["osd_ah_pos = 234", "osd_stat_bitmask = 16384"])
            check("visible artificial horizon asks for an accelerometer calibration", "NO_ACC_CAL" in reasons,
                  reasons.strip()[:80])
            reasons = reasons_then(["osd_stat_bitmask = 0"])
            check("max G force statistic asks for an accelerometer calibration", "NO_ACC_CAL" in reasons,
                  reasons.strip()[:80])
            reasons = reasons_then([])
            check("no accelerometer calibration reason without that element and statistic",
                  "NO_ACC_CAL" not in reasons, reasons.strip()[:80])
        osd_accelerometer_checks()
        # OSD warnings from the beeper: its visual mark while the beeper switch beeps and no mark after it, then
        # the beacon notice and the time to arming while the arming guard after a beacon runs.
        def osd_beeper_warning_checks():
            store = os.path.join(work, "osdbeep.bin")
            sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
            proc, sock = start(image, store, extra=sim_link)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                for line in ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0", "aux 1 13 1 1700 2100 0 0",
                             "beacon RX_SET", "set osd_displayport_device = MAX7456", "set vcd_video_system = PAL"):
                    cli(sock, line)
                text = cli(sock, "set osd_warnings_pos = 2314")
                check("warnings line placed on a free row", "osd_warnings_pos set to 2314" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store, extra=sim_link)
            receiver = Receiver()
            receiver.start()
            sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            sim.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            sim.bind(("127.0.0.1", 9002))
            sim.settimeout(0.5)
            done = threading.Event()

            def feed_level():
                tick = 0
                while not done.is_set():
                    sim.sendto(struct.pack("<18d", tick * 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0,
                                           0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0), ("127.0.0.1", 9003))
                    tick += 1
                    time.sleep(0.01)

            def warnings_row():
                try:
                    with open(store + ".osd.txt") as f:
                        lines = f.read().splitlines()
                except OSError:
                    lines = []
                return lines[8].strip() if len(lines) > 8 else ""

            def row_states(seconds):
                seen = []
                end = time.monotonic() + seconds
                while time.monotonic() < end:
                    now = warnings_row()
                    if now and now not in seen:
                        seen.append(now)
                    time.sleep(0.02)
                return seen
            threading.Thread(target=feed_level, daemon=True).start()
            sticks = [992, 992, 172, 992]
            try:
                time.sleep(8.0)
                receiver.channels = sticks + [992, 1811] + [992] * 10
                states = row_states(3.0)
                check("warnings line shows the visual beeper's whole mark", any("* * * *" in s for s in states),
                      repr(states))
                check("screen file never shows a part of that mark", all("* * * *" in s for s in states if "*" in s),
                      repr(states))
                receiver.channels = sticks + [992] * 12
                time.sleep(0.5)
                check("visual beeper's mark clears after the beeps", "*" not in warnings_row(), repr(warnings_row()))
                # A loaded host can starve the image or the stick frames for a moment, which blocks the arming for
                # another reason, so the attempt repeats, up to three times, until both of the guard's lines show.
                for attempt in range(3):
                    arming_free(sock)
                    receiver.channels = sticks + [992, 1811] + [992] * 10
                    time.sleep(2.0)
                    receiver.channels = sticks + [1811, 1811] + [992] * 10
                    states = row_states(2.5)
                    receiver.channels = sticks + [992] * 12
                    time.sleep(1.0)
                    if (any("BEACON ON" in s for s in states)
                            and any(re.search(r"ARM IN 0\.[1-9]", s) for s in states)):
                        break
                check("warnings line shows the beacon notice during the arming guard",
                      any("BEACON ON" in s for s in states), repr(states))
                check("warnings line counts down to arming",
                      any(re.search(r"ARM IN 0\.[1-9]", s) for s in states), repr(states))
            finally:
                done.set()
                receiver.stop.set()
                stop(proc)
                sock.close()
                sim.close()
        osd_beeper_warning_checks()
        # Simulator rate after a gap: fed exactly two flight dynamics packets, the image still answers MSP.
        def simulator_gap_checks():
            store = os.path.join(work, "simgap.bin")
            proc, sock = start(image, store, extra={"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"})
            sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            try:
                time.sleep(2.5)
                for stamp in (0.0, 0.01):
                    sim.sendto(struct.pack("<18d", stamp, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0, 0.0,
                                           0.0, 0.0, 0.0, 0.0, 0.0, 0.0), ("127.0.0.1", 9003))
                    time.sleep(0.01)
                time.sleep(0.3)
                check("image answers MSP after two simulator packets", msp(sock, 108) is not None)
            finally:
                stop(proc)
                sock.close()
                sim.close()
        simulator_gap_checks()
        simulator_pair_checks(image, work)
        # Battery profile on the OSD: the battery profile name element shows the selected profile's number and
        # then its name.
        def osd_battery_profile_checks():
            store = os.path.join(work, "osdbat.bin")

            def element_then(lines):
                # The element's row of this start, then the commands for the next one.
                proc, sock = start(image, store)
                try:
                    time.sleep(5.0)
                    try:
                        with open(store + ".osd.txt") as f:
                            rows = f.read().splitlines()
                    except OSError:
                        rows = []
                    sock.sendall(b"#")
                    read_all(sock, 0.8)
                    for line in lines:
                        cli(sock, line)
                    if lines:
                        cli(sock, "save", wait=2.0)
                        proc.wait(timeout=10)
                    return rows[8].strip() if len(rows) > 8 else ""
                finally:
                    stop(proc)
                    sock.close()
            element_then(["set osd_displayport_device = MAX7456", "set vcd_video_system = PAL",
                          "set osd_battery_profile_name_pos = 2314", "battery_profile 1"])
            shown = element_then(["set battery_profile_name = PACKB"])
            check("battery profile name element shows the second profile's number", shown == "BAT2", repr(shown))
            shown = element_then([])
            check("battery profile name element shows the profile's name", shown == "PACKB", repr(shown))
        osd_battery_profile_checks()
        # Arming disable reasons on the OSD: after a runaway takeoff disarm the warnings line stays in place of
        # the statistics page.
        def osd_runaway_warning_checks():
            store = os.path.join(work, "osdrun.bin")
            sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
            proc, sock = start(image, store, extra=sim_link)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                for line in ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0", "set osd_displayport_device = MAX7456",
                             "set vcd_video_system = PAL", "set osd_warnings_pos = 2314"):
                    cli(sock, line)
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store, extra=sim_link)
            receiver = Receiver()
            receiver.start()
            sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            done = threading.Event()
            roll_rate = [0.0]

            def feed_rate():
                tick = 0
                while not done.is_set():
                    sim.sendto(struct.pack("<18d", tick * 0.01, roll_rate[0], 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0,
                                           0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0), ("127.0.0.1", 9003))
                    tick += 1
                    time.sleep(0.01)

            def armed_and_reasons():
                status = msp(sock, 150)
                if status is None or len(status) < 21 + status[15]:
                    return None, 0
                at = 16 + status[15]
                return status[6] & 1, int.from_bytes(status[at + 1:at + 5], "little")
            threading.Thread(target=feed_rate, daemon=True).start()
            sticks = [992, 992, 172, 992]
            try:
                time.sleep(8.0)
                # A save reads the configuration back, which resets the failsafe: the receiver's next frames hold
                # arming for the half second of its recovery.
                before = armed_and_reasons()[1]
                sock.sendall(b"$M<" + bytes([0, 250, 250]))
                time.sleep(0.15)
                read_all(sock, 0.05)
                held = armed_and_reasons()[1]
                time.sleep(1.0)
                after = armed_and_reasons()[1]
                check("configuration save holds arming for the receiver's recovery",
                      before & 0x4 == 0 and held & 0x4 != 0 and after & 0x4 == 0,
                      repr((hex(before), hex(held), hex(after))))
                arming_free(sock)
                receiver.channels = sticks + [1811] + [992] * 11
                time.sleep(1.0)
                armed, value = until(armed_and_reasons, lambda v: v[0] == 1, wait=8.0)
                check("craft arms before the runaway", armed, repr(value))
                # Ten radians a second of roll with the sticks centred, as a craft that runs away at takeoff. A
                # configurator that keeps arming enabled may pause the check first.
                msp(sock, 99, bytes([0, 1]))
                roll_rate[0] = 10.0
                time.sleep(0.6)
                roll_rate[0] = 0.0
                time.sleep(0.4)
                armed, reasons = armed_and_reasons()
                check("craft with a paused runaway takeoff check stays armed", armed == 1 and reasons & 0x20 == 0,
                      repr((armed, hex(reasons))))
                msp(sock, 99, bytes([0, 0]))
                roll_rate[0] = 10.0
                time.sleep(0.6)
                roll_rate[0] = 0.0
                time.sleep(0.4)
                armed, reasons = armed_and_reasons()
                check("runaway takeoff disarms and keeps arming disabled", armed == 0 and reasons & 0x20 != 0,
                      repr((armed, hex(reasons))))
                time.sleep(2.0)
                try:
                    with open(store + ".osd.txt") as f:
                        lines = [entry.strip() for entry in f.read().splitlines() if entry.strip()]
                except OSError:
                    lines = []
                check("warnings line stays in place of the statistics page after a runaway",
                      lines == ["RUNAWAY"], repr(lines))
                receiver.channels = sticks + [992] * 12
                time.sleep(1.0)
            finally:
                done.set()
                receiver.stop.set()
                stop(proc)
                sock.close()
                sim.close()
        osd_runaway_warning_checks()
        # Barometer over iBus telemetry: the temperature and pressure sensors read the barometer's values, and
        # the altitude sensor its altitude, here the virtual barometer's under a simulator link.
        def ibus_barometer_checks():
            store = os.path.join(work, "ibusbaro.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                for line in ("feature TELEMETRY", "set telemetry_1_protocol = IBUS", "set telemetry_1_uart = UART3"):
                    cli(sock, line)
                text = cli(sock, "set ibus_sensor = 1,65,131,0,0,0,0,0,0,0,0,0,0,0,0")
                check("iBus temperature, pressure and altitude sensors set", "ibus_sensor set to 1,65,131" in text,
                      text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()

            def sensor_value(address):
                line = socket.create_connection(("127.0.0.1", RX_PORT), timeout=1)
                line.settimeout(0.3)
                try:
                    reply = b""
                    for command in (0x80, 0x90, 0xA0):
                        line.sendall(ibus_request(command, address))
                        reply = read_all(line, 0.3)
                        line.sendall(reply)
                        time.sleep(0.05)
                finally:
                    line.close()
                return int.from_bytes(reply[2:-2], "little") if len(reply) >= 6 else None
            proc, sock = start(image, store)
            try:
                time.sleep(6.0)
                # The host's BMP280 reads 25.08 degrees and 100653 Pa; the sensor adds 40 degrees in tenths.
                value = sensor_value(1)
                check("iBus temperature sensor reads the barometer's temperature", value == 651, repr(value))
                value = sensor_value(2)
                check("iBus pressure sensor reads the barometer's pressure with its temperature",
                      value is not None and abs((value & 0x7FFFF) - 100653) <= 5 and value >> 19 == 651, repr(value))
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store, extra={"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"})
            sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            try:
                time.sleep(2.5)
                for i in range(600):
                    sim.sendto(struct.pack("<18d", i * 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0, 0.0,
                                           0.0, 0.0, -105.25, 40.0, 1600.0, 0.0), ("127.0.0.1", 9003))
                    time.sleep(0.01)
                # The first address asked becomes the sensors' base, so the first sensor is asked first.
                sensor_value(1)
                value = sensor_value(3)
                check("iBus altitude sensor reads the virtual barometer's 1600 m",
                      value is not None and abs(value - 160000) <= 500, repr(value))
            finally:
                stop(proc)
                sock.close()
                sim.close()
        if built("IBus_Telemetry") and built("Barometer"):
            ibus_barometer_checks()
        # Flight plan executor: with a stored waypoint the autopilot switch engages the executor with the altitude
        # and position holds, a leg flown to the waypoint completes it with its OSD warning, and the switch's release
        # ends the mode. With the policy that flies a mission on, a lost link leaves the mission flying in the
        # failsafe mode, and its end hands over to the failsafe's procedure, which disarms. The simulator's bridge
        # mirrors a fed position about its first packet, so a falling latitude flies north. Each part starts the
        # image afresh, since the executor's debug values stay as its last update left them. The screen shows the
        # plan's elements: the waypoint's number, the distance and the time to it, the flight mode, and the map with
        # the waypoint's marker and the flown trail. The simulator's direct attitude gives the heading.
        def flight_plan_flight_checks():
            store = os.path.join(work, "planfly.bin")
            sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1", "ADAFLIGHT_SIMULATOR_ATTITUDE": "direct"}
            proc, sock = start(image, store, extra=sim_link)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                if 16427 not in {int(w) for w in cli(sock, "options").split() if w.isdigit()}:
                    print("SKIP the flight plan's flight checks: the build leaves the flight plan out")
                    return
                for line in ("feature -RX_SERIAL", "feature RX_UDP", "set motor_pwm_protocol = PWM",
                             "aux 0 0 0 1700 2100 0 0", "aux 1 56 1 1700 2100 0 0", "feature GPS",
                             "set gps_provider = VIRTUAL", "set altitude_source = BARO_ONLY",
                             "set osd_warn_bitmask = 0", "set debug_mode = FLIGHT_PLAN",
                             "set osd_displayport_device = MAX7456", "set vcd_video_system = PAL",
                             "set osd_wp_number_pos = 2049", "set osd_wp_distance_pos = 2081",
                             "set osd_wp_direction_pos = 2113", "set osd_wp_eta_pos = 2145",
                             "set osd_flymode_pos = 2177", "set osd_nav_map_pos = 2255"):
                    cli(sock, line)
                text = cli(sock, "set ap_rx_loss_policy = CONTINUE")
                check("policy that flies a mission on under a lost link set",
                      "ap_rx_loss_policy set to CONTINUE" in text, text[-120:])
                text = cli(sock, "waypoint insert 0 40.0002000 -105.2500000 162000 500 FLYOVER 0 NONE")
                check("waypoint 22 m north of the start stored", "waypoint insert 0 40.0002000" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()

            # The image started, armed with a raised throttle, and the autopilot switch on; then the part's own
            # checks, which fly the leg in steps of 1.1 m with a matching northward velocity.
            def flown(part, body, settings):
                failed_before = len(failures)
                proc, sock = start(image, settings, extra=sim_link)
                done = threading.Event()
                with_sticks = threading.Event()
                with_sticks.set()
                pulses = [1500, 1500, 1000, 1500] + [1000] * 12
                place = [-105.25, 40.0, 1600.0]
                north = [0.0]
                turn = [1.0, 0.0]

                def feed():
                    out = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                    tick = 0
                    while not done.is_set():
                        out.sendto(struct.pack("<18d", tick * 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, turn[0], 0.0, 0.0,
                                               turn[1], 0.0, north[0], 0.0, place[0], place[1], place[2], 0.0),
                                   ("127.0.0.1", 9003))
                        if tick % 2 == 0 and with_sticks.is_set():
                            out.sendto(struct.pack("<d16H", tick * 0.01, *pulses), ("127.0.0.1", 9004))
                        tick += 1
                        time.sleep(0.01)
                    out.close()

                def state():
                    status = msp(sock, 150)
                    values = msp(sock, 254)
                    if status is None or len(status) < 21 + status[15] or values is None or len(values) < 6:
                        return None
                    at = 16 + status[15]
                    flags = int.from_bytes(status[6:10], "little")
                    flags |= int.from_bytes(status[16:at], "little") << 32
                    return flags, struct.unpack("<3h", values[:6]), int.from_bytes(status[at + 1:at + 5], "little")

                def screen():
                    try:
                        with open(settings + ".osd.txt") as f:
                            return f.read().splitlines()
                    except OSError:
                        return []

                def fly(first, last):
                    north[0] = 3.7
                    for step in range(first, last + 1):
                        place[1] = 40.0 - 0.00001 * step
                        time.sleep(0.3)
                    north[0] = 0.0
                try:
                    time.sleep(2.5)
                    threading.Thread(target=feed, daemon=True).start()
                    time.sleep(7.0)
                    msp(sock, 205)
                    time.sleep(4.0)
                    ids = list(msp(sock, 119) or b"")
                    arm, alt_hold, pos_hold, failsafe, autopilot = (1 << ids.index(i) if i in ids else 0
                                                                    for i in (0, 3, 11, 27, 56))
                    check(f"boxes of arming, both holds, failsafe and the autopilot exist for the {part}",
                          arm and alt_hold and pos_hold and failsafe and autopilot, repr(ids))
                    arming_free(sock)
                    pulses[4] = 1800
                    armed, value = until(state, lambda s: s is not None and s[0] & arm, wait=8.0)
                    check(f"craft arms for the {part}", armed, repr(value))
                    pulses[2] = 1400
                    place[2] += 20.0
                    time.sleep(4.0)
                    pulses[5] = 1800
                    holds = arm | alt_hold | pos_hold | autopilot
                    engaged, value = until(state, lambda s: s is not None and s[0] & holds == holds
                                           and s[1] == (1, 0, 0), wait=5.0)
                    check(f"autopilot switch engages the executor with both holds for the {part}", engaged,
                          repr(value))
                    # A pause of the image, as a busy host gives it: simulator packets queue meanwhile, and the
                    # flight goes on after it.
                    os.kill(proc.pid, signal.SIGSTOP)
                    time.sleep(0.15)
                    os.kill(proc.pid, signal.SIGCONT)
                    body(sock, state, fly, pulses, with_sticks, arm, failsafe, autopilot, holds, place, screen, turn)
                    pulses[4] = 1000
                    time.sleep(1.0)
                finally:
                    if len(failures) > failed_before:
                        print("  arming events: " + "; ".join(arming_events(settings)[-8:]), flush=True)
                    done.set()
                    stop(proc)
                    sock.close()

            def switch_part(sock, state, fly, pulses, with_sticks, arm, failsafe, autopilot, holds, place, screen, turn):
                # The elements' rows: the number at 0, the distance at 1, the direction at 2, the time at 3, the
                # flight mode at 4, and the map from 6 with its inside from column 16.
                def row(n):
                    lines = screen()
                    return lines[n].strip() if len(lines) > n else ""

                def metres():
                    found = re.match(r"(\d+)", row(1))
                    return int(found.group(1)) if found else None
                shown, value = until(lambda: (row(0), metres(), row(4)),
                                     lambda v: v[0] == "WP1/1" and v[1] is not None and 18 <= v[1] <= 24
                                     and v[2] == "POSH", wait=3.0)
                check("screen names the waypoint, its distance of 22 m and the position hold mode", shown, repr(value))
                marked, value = until(lambda: [line[16:28] for line in screen()[7:13]],
                                      lambda rows: any("1" in r for r in rows), wait=3.0)
                check("map marks the plan's waypoint", marked, repr(value))
                frames = set()
                end = time.monotonic() + 2.5
                while time.monotonic() < end:
                    frames.add(any("1" in line[16:28] for line in screen()[7:13]))
                    time.sleep(0.05)
                check("marker of the waypoint under way blinks", frames == {True, False}, repr(frames))
                fly(1, 10)
                value = (metres(), row(2), row(3))
                check("distance, direction and time to the waypoint follow the leg",
                      value[0] is not None and 4 <= value[0] <= 17 and value[1] not in ("", "-")
                      and re.fullmatch(r"\d\d:\d\d", value[2]) is not None, repr(value))

                def craft():
                    for line in screen()[7:13]:
                        for mark in line[16:28]:
                            if mark not in " .+1":
                                return mark
                    return None
                northward = craft()
                fly(11, 20)
                reached, value = until(state, lambda s: s is not None and s[1] == (3, 0, 0), wait=6.0)
                check("leg flown to the waypoint completes the plan", reached, repr(value))
                cleared, value = until(lambda: row(1), lambda r: r == "-", wait=3.0)
                check("screen shows no distance once the plan is complete", cleared, repr(value))
                named, shown = until(lambda: msp2(sock, 0x3005), lambda r: r is not None and b"WP COMPLETE" in r,
                                     wait=4.0)
                check("OSD warning names the completed plan", named, repr(shown))
                value = state()
                check("completed plan leaves the craft armed in the autopilot mode",
                      value is not None and value[0] & holds == holds, repr(value))
                pulses[5] = 1000
                released, value = until(state, lambda s: s is not None and s[0] & arm and not s[0] & autopilot,
                                        wait=3.0)
                check("switch's release ends the autopilot mode", released, repr(value))
                turn[0], turn[1] = 0.7071068, 0.7071068
                for step in range(1, 13):
                    place[0] = -105.25 - 0.0000586 * step
                    time.sleep(0.4)
                trailed, value = until(lambda: screen()[8] if len(screen()) > 8 else "",
                                       lambda r: re.search(r"1\.{3}[^ .] *$", r[16:28]) is not None, wait=4.0)
                check("map draws the trail of a 60 m flight east of the waypoint, up to the craft's mark", trailed,
                      repr(value))
                eastward = craft()
                check("map turns the craft's mark with its heading",
                      northward is not None and eastward is not None and eastward != northward,
                      repr((northward, eastward)))
                pulses[4] = 1000
                until(state, lambda s: s is not None and not s[0] & arm, wait=3.0)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "waypoint status")
                check("waypoint status reports the executor inactive after the switch's release",
                      "Runtime status:" in text and "inactive" in text.split("Runtime status:")[-1], text[-160:])

            def link_part(sock, state, fly, pulses, with_sticks, arm, failsafe, autopilot, holds, place, screen, turn):
                fly(1, 8)
                with_sticks.clear()
                flying = arm | failsafe | autopilot
                kept, value = until(state, lambda s: s is not None and s[0] & flying == flying and s[1] == (1, 0, 0),
                                    wait=5.0)
                check("lost link leaves the mission flying in the failsafe mode", kept, repr(value))
                fly(9, 14)
                value = state()
                check("mission flies on short of its waypoint", value is not None and value[0] & flying == flying,
                      repr(value))
                fly(15, 20)
                dropped, value = until(state, lambda s: s is not None and not s[0] & arm, wait=8.0)
                check("mission's end under a lost link hands over to the failsafe's procedure, which disarms",
                      dropped, repr(value))
                events = arming_events(store)
                check("arming log gives the failsafe as that disarm's reason",
                      bool(events) and events[-1].endswith("disarmed FAILSAFE"), repr(events[-3:]))

            # A second waypoint 22 m past the first: the executor goes on to it, and the screen counts it.
            def advance_part(sock, state, fly, pulses, with_sticks, arm, failsafe, autopilot, holds, place, screen, turn):
                mav = None
                if contains("MAVLink_Telemetry"):
                    mav = socket.create_connection(("127.0.0.1", RX_PORT), timeout=1)
                    mav.settimeout(0.3)
                fly(1, 20)
                advanced, value = until(state, lambda s: s is not None and s[1] == (1, 0, 1), wait=6.0)
                check("executor goes on to the plan's second waypoint", advanced, repr(value))
                counted, value = until(lambda: screen()[0].strip() if screen() else "", lambda r: r == "WP2/2", wait=3.0)
                check("screen counts the second waypoint of two", counted, repr(value))
                if mav is not None:
                    frames = mavlink_exchange(mav, b"", 2.0)
                    mav.close()
                    check("MAVLink reports the first waypoint reached",
                          any(m == 46 and p[0] | p[1] << 8 == 0 for m, p in frames),
                          repr(sorted({m for m, _ in frames})))
                    check("MAVLink mission current names the second waypoint of an active mission",
                          any(m == 42 and p[0] | p[1] << 8 == 1 and p[5] == 1 for m, p in frames),
                          repr([bytes(p[:6]).hex() for m, p in frames if m == 42][-3:]))

            flown("flight plan", switch_part, store)
            flown("mission under a lost link", link_part, store)
            longer = os.path.join(work, "planfly2.bin")
            with open(store, "rb") as saved, open(longer, "wb") as copy:
                copy.write(saved.read())
            proc, sock = start(image, longer, extra=sim_link)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "waypoint insert 1 40.0004000 -105.2500000 162000 500 FLYOVER 0 NONE")
                check("second waypoint 22 m past the first stored", "waypoint insert 1 40.0004000" in text, text[-120:])
                if contains("MAVLink_Telemetry"):
                    for line in ("feature TELEMETRY", "set telemetry_1_protocol = MAVLINK",
                                 "set telemetry_1_uart = UART3"):
                        cli(sock, line)
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            flown("plan of two waypoints", advance_part, longer)
        if built("GPS"):
            flight_plan_flight_checks()
        # Rescue plans: with the GPS rescue as the failsafe procedure, lost stick packets stage a rescue plan that
        # the autopilot flies in the failsafe mode past the landing time, the link's return with centred sticks
        # leaves it flying, and a stick movement ends it. The rescue switch flies a rescue plan without the failsafe
        # mode. No waypoint is stored, so an executor that targets one flies a staged rescue plan, and each part
        # starts the image afresh, since the executor's debug values stay as its last update left them.
        def rescue_plan_checks():
            store = os.path.join(work, "rescueplan.bin")
            sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
            proc, sock = start(image, store, extra=sim_link)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                if 16427 not in {int(w) for w in cli(sock, "options").split() if w.isdigit()}:
                    print("SKIP the rescue plan checks: the build leaves the flight plan out")
                    return
                for line in ("feature -RX_SERIAL", "feature RX_UDP", "set motor_pwm_protocol = PWM",
                             "aux 0 0 0 1700 2100 0 0", "aux 1 46 1 1700 2100 0 0", "feature GPS",
                             "set gps_provider = VIRTUAL", "set altitude_source = BARO_ONLY",
                             "set failsafe_landing_time = 3", "set debug_mode = FLIGHT_PLAN",
                             "set osd_displayport_device = MAX7456", "set vcd_video_system = PAL",
                             "set osd_flymode_pos = 2177"):
                    cli(sock, line)
                text = cli(sock, "set failsafe_procedure = GPS-RESCUE")
                check("GPS rescue set as the failsafe procedure of a build with rescue plans",
                      "failsafe_procedure set to GPS-RESCUE" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()

            # The image started, armed with a raised throttle, at a place 111 m from home and 30 m up, for a rescue
            # that has somewhere to go; then the part's own checks.
            sock_of = [None]
            screen_of = [None]

            def flown(part, body, settings):
                failed_before = len(failures)
                proc, sock = start(image, settings, extra=sim_link)
                sock_of[0] = sock
                screen_of[0] = settings + ".osd.txt"
                done = threading.Event()
                with_sticks = threading.Event()
                with_sticks.set()
                pulses = [1500, 1500, 1000, 1500] + [1000] * 12
                place = [-105.25, 40.0, 1600.0]

                def feed():
                    out = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                    tick = 0
                    while not done.is_set():
                        out.sendto(struct.pack("<18d", tick * 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0,
                                               0.0, 0.0, 0.0, place[0], place[1], place[2], 0.0), ("127.0.0.1", 9003))
                        if tick % 2 == 0 and with_sticks.is_set():
                            out.sendto(struct.pack("<d16H", tick * 0.01, *pulses), ("127.0.0.1", 9004))
                        tick += 1
                        time.sleep(0.01)
                    out.close()

                def state():
                    status = msp(sock, 150)
                    values = msp(sock, 254)
                    if status is None or len(status) < 16 + status[15] or values is None or len(values) < 6:
                        return None
                    flags = int.from_bytes(status[6:10], "little")
                    flags |= int.from_bytes(status[16:16 + status[15]], "little") << 32
                    return flags, struct.unpack("<3h", values[:6])
                try:
                    time.sleep(2.5)
                    threading.Thread(target=feed, daemon=True).start()
                    time.sleep(7.0)
                    msp(sock, 205)
                    time.sleep(4.0)
                    ids = list(msp(sock, 119) or b"")
                    arm, failsafe, rescue, autopilot = (1 << ids.index(i) if i in ids else 0 for i in (0, 27, 46, 56))
                    check(f"boxes of arming, failsafe, GPS rescue and the autopilot exist for the {part}",
                          arm and failsafe and rescue and autopilot, repr(ids))
                    arming_free(sock)
                    pulses[4] = 1800
                    armed, value = until(state, lambda s: s is not None and s[0] & arm, wait=8.0)
                    check(f"craft arms for the {part}", armed, repr(value))
                    pulses[2] = 1400
                    place[1] -= 0.001
                    place[2] += 30.0
                    time.sleep(4.0)
                    value = state()
                    check(f"executor is idle before the {part}",
                          value is not None and value[1] == (0, 0, 0) and not value[0] & autopilot, repr(value))
                    alt_hold = 1 << ids.index(3) if 3 in ids else 0
                    body(state, pulses, with_sticks, place, arm, failsafe, rescue, autopilot, alt_hold)
                    pulses[4] = 1000
                    time.sleep(1.0)
                finally:
                    if len(failures) > failed_before:
                        print("  arming events: " + "; ".join(arming_events(settings)[-8:]), flush=True)
                    done.set()
                    stop(proc)
                    sock.close()

            def failsafe_part(state, pulses, with_sticks, place, arm, failsafe, rescue, autopilot, alt_hold):
                flying = arm | failsafe | autopilot
                with_sticks.clear()
                staged, value = until(state, lambda s: s is not None and s[0] & flying == flying and not s[0] & rescue
                                      and s[1] == (1, 0, 0), wait=5.0)
                check("lost link flies a staged rescue plan in the failsafe mode, without the rescue mode", staged,
                      repr(value))

                def mode_row():
                    try:
                        with open(store + ".osd.txt") as f:
                            lines = f.read().splitlines()
                    except OSError:
                        lines = []
                    return lines[4].strip() if len(lines) > 4 else ""
                named, value = until(mode_row, lambda r: r == "N-RESC", wait=3.0)
                check("screen's flight mode names the rescue plan ahead of the failsafe", named, repr(value))
                time.sleep(4.5)
                value = state()
                check("rescue plan outlasts the failsafe's landing time",
                      value is not None and value[0] & flying == flying, repr(value))
                with_sticks.set()
                time.sleep(2.0)
                value = state()
                check("link's return with centred sticks leaves the rescue plan flying",
                      value is not None and value[0] & autopilot and value[0] & arm, repr(value))
                pulses[0] = 1800
                ended, value = until(state, lambda s: s is not None and s[0] & arm
                                     and not s[0] & (autopilot | failsafe), wait=3.0)
                check("stick movement ends the rescue plan", ended, repr(value))
                pulses[0] = 1500
                time.sleep(0.5)

            def switch_part(state, pulses, with_sticks, place, arm, failsafe, rescue, autopilot, alt_hold):
                pulses[5] = 1800
                switched, value = until(state, lambda s: s is not None and s[0] & arm and s[0] & autopilot
                                        and not s[0] & failsafe and s[1] == (1, 0, 0), wait=4.0)
                check("rescue switch flies a staged rescue plan without the failsafe mode", switched, repr(value))
                pulses[5] = 1000
                released, value = until(state, lambda s: s is not None and s[0] & arm and not s[0] & autopilot,
                                        wait=3.0)
                check("rescue switch's release ends that plan", released, repr(value))

            # A latitude out of range stops the virtual GPS, so the position estimate lapses and the plan aborts.
            # The switch then asks for the descent: the altitude hold alone, with the rescue's failure warning and
            # a throttle below the climb's, which this part reads from the autopilot's altitude debug values.
            def descent_part(state, pulses, with_sticks, place, arm, failsafe, rescue, autopilot, alt_hold):
                pulses[5] = 1800
                switched, value = until(state, lambda s: s is not None and s[0] & autopilot, wait=4.0)
                check("rescue switch flies a rescue plan before the abort", switched, repr(value))
                time.sleep(1.0)
                before = state()
                place[1] = 91.5
                descending, value = until(state, lambda s: s is not None and s[0] & arm and s[0] & alt_hold
                                          and not s[0] & autopilot, wait=8.0)
                check("aborted rescue plan leaves the altitude hold without the autopilot mode", descending,
                      repr(value))
                named, shown = until(lambda: msp2(sock_of[0], 0x3005), lambda r: r is not None and b"RESCUE FAIL" in r,
                                     wait=4.0)
                try:
                    with open(screen_of[0]) as f:
                        rows = [line.rstrip() for line in f.read().splitlines() if line.strip()][:6]
                except OSError:
                    rows = []
                check("OSD warning names the rescue's failure during the descent", named,
                      repr((shown, state(), rows)))
                # The debug values are the throttle, the target and the altitude, in centimetres. The fed altitude
                # never moves, so the target stays where the plan's climb left it, more than a second's descent away,
                # and the descent shows in the throttle.
                lowered, value = until(state, lambda s: s is not None and before is not None
                                       and s[1][0] < before[1][0] - 100 and s[1][1] <= before[1][1], wait=4.0)
                check("altitude hold's throttle falls from the climb's in the rescue descent, its target no higher",
                      lowered, repr((before, value)))
                pulses[5] = 1000
                released, value = until(state, lambda s: s is not None and s[0] & arm and not s[0] & alt_hold,
                                        wait=3.0)
                check("rescue switch's release ends the descent", released, repr(value))

            flown("failsafe's rescue plan", failsafe_part, store)
            flown("rescue switch", switch_part, store)
            altitude_store = os.path.join(work, "rescuedescent.bin")
            with open(store, "rb") as saved, open(altitude_store, "wb") as copy:
                copy.write(saved.read())
            proc, sock = start(image, altitude_store, extra=sim_link)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "set debug_mode = AUTOPILOT_ALTITUDE")
                check("debug mode set to the autopilot's altitude for the descent",
                      "debug_mode set to AUTOPILOT_ALTITUDE" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            flown("rescue descent", descent_part, altitude_store)
        if built("GPS"):
            rescue_plan_checks()
        # Waypoint capture: a short press of its switch stores the GPS position as the plan's next waypoint, a
        # press held past a second and a half deletes the last one, and the OSD warning line shows each message
        # for a while, over MSP and on the screen. A switch that the receiver failsafe substitutes during a lost
        # link edits nothing, and neither does a press while the executor flies the plan.
        def waypoint_capture_checks():
            store = os.path.join(work, "capture.bin")
            sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
            proc, sock = start(image, store, extra=sim_link)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                if 16427 not in {int(w) for w in cli(sock, "options").split() if w.isdigit()}:
                    print("SKIP the waypoint capture checks: the build leaves the flight plan out")
                    return
                for line in ("feature -RX_SERIAL", "feature RX_UDP", "set motor_pwm_protocol = PWM",
                             "aux 0 57 1 1700 2100 0 0", "aux 1 0 0 1700 2100 0 0", "aux 2 56 2 1700 2100 0 0",
                             "feature GPS", "set gps_provider = VIRTUAL", "set altitude_source = BARO_ONLY",
                             "set osd_warn_bitmask = 0", "set osd_displayport_device = MAX7456",
                             "set vcd_video_system = PAL", "set osd_warnings_pos = 2314",
                             "set debug_mode = FLIGHT_PLAN"):
                    cli(sock, line)
                text = cli(sock, "rxfail 5 s 1800")
                check("receiver failsafe set to substitute the capture switch's channel", "rxfail 5 s 1800" in text,
                      text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()

            def flown(body):
                proc, sock = start(image, store, extra=sim_link)
                done = threading.Event()
                with_sticks = threading.Event()
                with_sticks.set()
                pulses = [1500, 1500, 1000, 1500] + [1000] * 12
                place = [-105.25, 40.0, 1600.0]

                def feed():
                    out = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                    tick = 0
                    while not done.is_set():
                        out.sendto(struct.pack("<18d", tick * 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0,
                                               0.0, 0.0, 0.0, place[0], place[1], place[2], 0.0), ("127.0.0.1", 9003))
                        if tick % 2 == 0 and with_sticks.is_set():
                            out.sendto(struct.pack("<d16H", tick * 0.01, *pulses), ("127.0.0.1", 9004))
                        tick += 1
                        time.sleep(0.01)
                    out.close()

                def warning():
                    return msp2(sock, 0x3005)

                def listed():
                    sock.sendall(b"#")
                    read_all(sock, 0.8)
                    return [line for line in cli(sock, "waypoint").splitlines() if line.startswith("waypoint insert")]
                try:
                    time.sleep(2.5)
                    threading.Thread(target=feed, daemon=True).start()
                    time.sleep(7.0)
                    fix = msp(sock, 106)
                    check("virtual GPS has a fix for the capture", fix is not None and fix[0] != 0,
                          repr(fix and fix[:2]))
                    body(sock, pulses, with_sticks, place, warning, listed)
                finally:
                    done.set()
                    stop(proc)
                    sock.close()

            def press(pulses, seconds):
                pulses[5] = 1800
                time.sleep(seconds)
                pulses[5] = 1000

            def gesture_part(sock, pulses, with_sticks, place, warning, listed):
                def screen_row():
                    try:
                        with open(store + ".osd.txt") as f:
                            lines = f.read().splitlines()
                    except OSError:
                        lines = []
                    return lines[8].strip() if len(lines) > 8 else ""
                press(pulses, 0.5)
                drawn, row = until(screen_row, lambda r: "WP1 SET" in r, wait=3.0)
                check("short press of the capture switch stores a waypoint, named on the screen's warnings row", drawn,
                      repr(row))
                shown, text = until(warning, lambda r: r is not None and b"WP1 SET" in r, wait=2.0)
                check("MSP warnings reply names the stored waypoint too", shown, repr(text))
                gone, text = until(warning, lambda r: r is not None and b"WP1 SET" not in r, wait=5.0)
                check("capture's message leaves the OSD after a while", gone, repr(text))
                press(pulses, 0.5)
                shown, text = until(warning, lambda r: r is not None and b"WP2 SET" in r, wait=3.0)
                check("second press stores a second waypoint", shown, repr(text))
                pulses[5] = 1800
                shown, text = until(warning, lambda r: r is not None and b"WP2 DELETED" in r, wait=4.0)
                check("press held past a second and a half deletes the last waypoint", shown, repr(text))
                pulses[5] = 1000
                until(warning, lambda r: r is not None and b"WP" not in r, wait=5.0)
                with_sticks.clear()
                edited, text = until(warning, lambda r: r is not None and b"WP" in r, wait=3.5)
                with_sticks.set()
                time.sleep(1.0)
                check("capture switch substituted during a lost link edits nothing", not edited, repr(text))
                lines = listed()
                check("plan keeps the first captured waypoint at the GPS position as a fly-by",
                      len(lines) == 1 and lines[0].startswith("waypoint insert 0 40.0000000 -105.2500000 160000 0 FLYBY"),
                      repr(lines))
                cli(sock, "save", wait=2.0)

            # The captured waypoint saved by the part before; the craft armed 22 m north of it and 20 m up, with the
            # autopilot on.
            def flying_part(sock, pulses, with_sticks, place, warning, listed):
                def modes():
                    status = msp(sock, 150)
                    if status is None or len(status) < 16 + status[15]:
                        return None
                    return int.from_bytes(status[6:10], "little") | int.from_bytes(status[16:16 + status[15]], "little") << 32
                def executor():
                    values = msp(sock, 254)
                    return struct.unpack("<3h", values[:6]) if values and len(values) >= 6 else None
                msp(sock, 205)
                time.sleep(4.0)
                ids = list(msp(sock, 119) or b"")
                arm, autopilot = (1 << ids.index(i) if i in ids else 0 for i in (0, 56))
                arming_free(sock)
                pulses[4] = 1800
                armed, value = until(modes, lambda m: m is not None and m & arm, wait=8.0)
                check("craft arms for the capture in flight", armed and autopilot, repr((value, ids)))
                pulses[2] = 1400
                place[1] -= 0.0002
                place[2] += 20.0
                time.sleep(4.0)
                pulses[6] = 1800
                engaged, value = until(modes, lambda m: m is not None and m & autopilot, wait=5.0)
                targeting, state = until(executor, lambda e: e == (1, 0, 0), wait=3.0)
                check("autopilot flies the captured plan, saved by the part before", engaged and targeting,
                      repr((value, state)))
                press(pulses, 0.5)
                edited, text = until(warning, lambda r: r is not None and b"SET" in r, wait=2.5)
                check("press while the executor flies the plan edits nothing", not edited, repr(text))
                pulses[6] = 1000
                pulses[4] = 1000
                until(modes, lambda m: m is not None and not m & arm, wait=3.0)
                check("plan still has its one waypoint after that press", len(listed()) == 1, "")

            flown(gesture_part)
            flown(flying_part)
        if built("GPS"):
            waypoint_capture_checks()
        # Flight plan in the build: its boxes, its build option, and its waypoint command in the command line and
        # its help.
        def flight_plan_build_checks():
            store = os.path.join(work, "plan.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                if built("GPS"):
                    ids = (msp(sock, 119) or b"") + (msp(sock, 119, bytes([1])) or b"")
                    check("box ids offer the autopilot", 56 in ids, repr(list(ids)))
                    check("box ids offer waypoint capture", 57 in ids, repr(list(ids)))
                sock.sendall(b"#")
                read_all(sock, 0.8)
                options = {int(w) for w in cli(sock, "options").split() if w.isdigit()}
                check("build options list the flight plan", 16427 in options, repr(sorted(options)))
                text = cli(sock, "waypoint")
                check("command line knows the waypoint command", "UNKNOWN COMMAND" not in text, text[-120:])
                text = cli(sock, "help waypoint")
                check("help lists the waypoint command", "waypoint" in text and "NO MATCHES" not in text, text[-120:])
            finally:
                stop(proc)
                sock.close()
        flight_plan_build_checks()

        # OLED dashboard: with the display feature on and its I2C bus named, the image starts the display, draws
        # the welcome page and goes through its pages every five seconds. The host shows the display's memory in
        # a screen file.
        def dashboard_checks():
            store = os.path.join(work, "dashboard.bin")
            oled = {"ADAFLIGHT_OLED_SCREEN": store + ".oled.txt"}
            proc, sock = start(image, store, extra=oled)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                options = {int(w) for w in cli(sock, "options").split() if w.isdigit()}
                check("build options list the dashboard", 16408 in options, repr(sorted(options)))
                text = cli(sock, "feature DISPLAY")
                check("display feature on for the dashboard", "Enabled" in text, text[-120:])
                text = cli(sock, "set dashboard_i2c_bus = 1")
                check("dashboard's I2C bus named", "dashboard_i2c_bus set to 1" in text, text[-120:])
                cli(sock, "set rx_uart = UART3")

                def setting(name):
                    found = re.search(rf"^{name} = (\d+)", cli(sock, f"get {name}"), re.M)
                    return int(found.group(1)) if found else None
                gains = [setting(name) for name in ("p_roll", "i_roll", "d_roll")]
                rc_rate = setting("roll_rc_rate")
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store, extra=oled)
            try:
                def rows():
                    try:
                        with open(store + ".oled.txt", encoding="utf-8", errors="replace") as f:
                            return f.read().splitlines()
                    except OSError:
                        return []

                def page(title, wait):
                    return until(rows, lambda r: len(r) == 8 and r[0].startswith(title), wait=wait)

                shown, value = page("Adaflight", 6.0)
                check("dashboard draws its welcome page at the start",
                      shown and re.match(r"v\d+\.\d+", value[1]) is not None
                      and re.match(r"\(\w+\)", value[2]) is not None and len(value[3].strip()) > 3, repr(value[:4]))
                check("status corner sits at the end of the welcome page's first row",
                      shown and len(value[0]) >= 21 and value[0][18] != " " and value[0][19] != " ", repr(value[:1]))
                shown, value = page("PROFILE", 8.0)
                found = re.match(r"ROL P: *(\d+) I: *(\d+) D: *(\d+)", value[2]) if shown else None
                check("dashboard goes on to the PID profile page with the roll gains after five seconds",
                      found is not None and None not in gains and [int(g) for g in found.groups()] == gains,
                      repr((value[:4], gains)))
                shown, value = page("RATE PROFILE", 8.0)
                rate = next((r for r in value if r.startswith("RcRate")), "") if shown else ""
                found = re.match(r"RcRate +(\d+)", rate)
                check("rate profile page lists the roll RC rate", found is not None and int(found.group(1)) == rc_rate,
                      repr((value[:5], rc_rate)))
                shown, value = page("RX", 8.0)
                check("receiver page follows the GPS page, which a build without the GPS feature leaves at once",
                      shown, repr(value[:3]))
                shown, value = page("BATTERY", 8.0)
                check("battery page shows the voltage with the cells", shown and value[1].startswith("Volts:"),
                      repr(value[:4]))
                if built("Menus"):
                    # Menu on the dashboard's display, registered after the OSD's: the stick gesture opens the
                    # menu on the OSD, the gesture again moves it to the dashboard's display, where the pages
                    # stop while the menu holds it, and a third gesture moves it on and the pages come back.
                    receiver = Receiver()
                    receiver.start()
                    try:
                        time.sleep(1.5)

                        def menu_on(found):
                            return len(found) == 8 and re.match(r"  -- (QUICK|MAIN) --", found[1]) is not None

                        def menu_holds_arming():
                            status = msp(sock, 150)
                            if status is None or len(status) < 21 + status[15]:
                                return False
                            at = 16 + status[15]
                            return bool(int.from_bytes(status[at + 1:at + 5], "little") & 0x4000)
                        opened, _ = stick_gesture(receiver, menu_holds_arming, lambda held: held, 3.0)
                        check("stick gesture opens the menu away from the dashboard's display, the second one",
                              opened and not menu_on(rows()), repr(rows()[:3]))
                        moved, value = stick_gesture(receiver, rows, menu_on, 4.0)
                        check("second gesture moves the menu to the dashboard's display, title on its second row",
                              moved, repr(value[:4]))
                        check("menu clears the dashboard's page: the first row is empty",
                              moved and value[0].strip() == "", repr(value[:1]))
                        check("menu draws its cursor and the mark of a further page beside its entries",
                              moved and value[2][2:3] == ">" and any(row[1:2] == "v" for row in value), repr(value))
                        time.sleep(6.0)
                        value = rows()
                        check("dashboard draws no page while the menu holds its display",
                              menu_on(value) and menu_holds_arming(), repr(value[:4]))
                        back, value = stick_gesture(receiver, rows, lambda found: len(found) == 8 and not menu_on(found)
                                                    and re.match(r"[A-Z]{2,}", found[0]) is not None, 9.0)
                        check("pages return when the menu leaves the dashboard's display", back, repr(value[:3]))
                    finally:
                        receiver.stop.set()
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "tasks", 1.5)
                check("dashboard task is listed among the tasks", "DASHBOARD" in text, text[-300:])
            finally:
                stop(proc)
                sock.close()
            # GPS page: with a u-blox module on UART4 that falls silent for a while, the page shows the
            # satellites' signals as bars, the packets and the dropped frames counted, the link's timeout from
            # the silence, the interval between solutions and the packet log with the newest packet first.
            store = os.path.join(work, "dashgps.bin")
            oled = {"ADAFLIGHT_OLED_SCREEN": store + ".oled.txt"}
            proc, sock = start(image, store, extra=oled)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                for line in ("feature DISPLAY", "feature GPS", "set dashboard_i2c_bus = 1", "set gps_provider = UBLOX",
                             "set gps_auto_config = OFF", "set gps_uart = UART4"):
                    cli(sock, line)
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store, extra=oled)
            gps = UbloxGPS()
            gps.start()
            try:
                def gps_rows():
                    try:
                        with open(store + ".oled.txt", encoding="utf-8", errors="replace") as f:
                            found = f.read().splitlines()
                    except OSError:
                        return []
                    return found if len(found) == 8 and found[0].startswith("GPS") else []

                def full(r):
                    return bool(r) and r[6].startswith("Dt: 1000 ") and "?IOM?IOM" in r[7]
                shown, value = until(gps_rows, full, wait=24.0)
                check("GPS page comes up with the GPS feature on", bool(value), repr(value[:2]))
                check("GPS page draws the four satellites' signals as bars of rising height",
                      bool(value) and "\u2582\u2584\u2586\u2587\u2581" in value[1], repr(value[1:2]))
                found = re.match(r"RX: (\d+) +ERRs: (\d+) *$", value[5]) if value else None
                counts = [int(g) for g in found.groups()] if found else [0, 0]
                check("GPS page counts three packets that passed their checksums for each frame dropped",
                      counts[1] >= 5 and abs(counts[0] - 3 * counts[1]) <= 3, repr(value[5:6]))
                found = re.match(r"Dt: 1000 +TOs: (\d+) *$", value[6]) if value else None
                check("GPS page shows the interval between solutions and the timeout of the module's silence",
                      found is not None and 1 <= int(found.group(1)) <= 3, repr(value[6:7]))
                check("GPS page's packet log has the newest packet first: dropped frame, satellites, solution, version",
                      shown and re.fullmatch(r"[?IOM]{21}", value[7]) is not None, repr(value[7:8]))
                tickers = set()
                deadline = time.time() + 2.0
                while time.time() < deadline:
                    tickers.update(r[1][:1] for r in (gps_rows(),) if r)
                    time.sleep(0.1)
                check("GPS page's ticker moves with the satellite reports", len(tickers) >= 2, repr(sorted(tickers)))
            finally:
                gps.stop.set()
                stop(proc)
                sock.close()
        if built("Dashboard"):
            dashboard_checks()

        # Race transponder: with its feature on and its pin on the LED strip's timer channel, the image sends the
        # configured code in its provider's coding each time the coding's repeat schedule comes round, and a
        # write of another provider's code over MSP changes the coding at once. The host logs each transmission
        # with its timer values and toggles.
        def transponder_checks():
            store = os.path.join(work, "transponder.bin")
            log = {"ADAFLIGHT_TRANSPONDER_LOG": store + ".transponder.txt"}
            proc, sock = start(image, store, extra=log)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                cli(sock, "resource LED_STRIP 1 NONE")
                cli(sock, "resource MOTOR 5 NONE")
                text = cli(sock, "resource TRANSPONDER 1 B08")
                check("transponder pin assigned", "Resource is set to B08" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()

            def sent():
                try:
                    with open(store + ".transponder.txt") as f:
                        return [line.split(",") for line in f.read().splitlines() if line.startswith("transmit,")]
                except OSError:
                    return []
            proc, sock = start(image, store, extra=log)
            try:
                time.sleep(3.0)
                check("transponder with a pin and its feature off sends nothing", not sent(), str(len(sent())))
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "feature TRANSPONDER")
                check("transponder feature on", "Enabled TRANSPONDER" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store, extra=log)
            try:
                found, lines = until(sent, lambda s: len(s) >= 50, wait=10.0)
                check("transponder transmits with its feature on", found, str(len(lines)))
                providers = msp(sock, 82) or b""
                check("transponder reply lists its three providers with their data lengths",
                      providers[:7] == bytes([3, 1, 6, 2, 9, 3, 1]), repr(providers[:9]))
                first = lines[0] if lines else [""] * 8
                check("ILAP coding counts an 84 MHz timer at prescaler 3 over a period of 45, a toggle at 22",
                      first[2:7] == ["ILAP", "3", "45", "22", "720"], repr(first[:7]))
                check("ILAP transmission spells the stored code",
                      first[7] == ilap_toggles(bytes([0x12, 0x34, 0x56, 0x78, 0x9A, 0xBC])), first[7][:60])
                gaps = sorted(int(b[1]) - int(a[1]) for a, b in zip(lines, lines[1:]))
                check("ILAP transmissions keep 4.5 ms and a jitter apart",
                      bool(gaps) and gaps[0] >= 4 and gaps[len(gaps) // 2] <= 20 and gaps[0] != gaps[-1],
                      repr(gaps[:3] + gaps[-3:]))
                check("ERLT code written over MSP", msp(sock, 83, bytes([3, 0x2A])) == b"")
                changed, lines = until(sent, lambda s: len(s) > 0 and s[-1][2] == "ERLT", wait=5.0)
                last = lines[-1] if lines else [""] * 8
                check("provider written over MSP changes the coding at once: ERLT at prescaler 4, period 442",
                      changed and last[2:6] == ["ERLT", "4", "442", "221"], repr(last[:7]))
                check("ERLT transmission spells the written code",
                      changed and last[7] == erlt_toggles(0x2A) and last[6] == str(len(last[7])), last[7][:80])
                check("ILAP code written over MSP", msp(sock, 83, bytes([1, 1, 2, 3, 4, 5, 6])) == b"")
                changed, lines = until(sent, lambda s: len(s) > 0 and s[-1][2] == "ILAP", wait=5.0)
                last = lines[-1] if lines else [""] * 8
                check("ILAP coding returns with the new code",
                      changed and last[3:7] == ["3", "45", "22", "720"]
                      and last[7] == ilap_toggles(bytes([1, 2, 3, 4, 5, 6])), repr(last[:7]))
                check("no provider written over MSP", msp(sock, 83, bytes([0])) == b"")
                time.sleep(0.3)
                before = len(sent())
                time.sleep(1.0)
                check("transponder with no provider stops sending", len(sent()) == before, f"{before} {len(sent())}")
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "timer show", 1.5)
                check("timer list names the transponder's channel", "TRANSPONDER" in text, text[-200:])
                text = cli(sock, "dma show", 1.5)
                check("DMA list names the transponder's stream, the first option of its timer channel",
                      "DMA1 Stream 7: TRANSPONDER\r\n" in text, text[-300:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store, extra=log)
            try:
                time.sleep(2.5)
                before = len(sent())
                written = msp(sock, 83, bytes([1, 1, 2, 3, 4, 5, 6]))
                time.sleep(1.0)
                check("board started with no provider sends nothing after a code written over MSP, until a restart",
                      written == b"" and len(sent()) == before, f"{written!r} {before} {len(sent())}")
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "timer show", 1.5)
                check("board started with no provider takes no timer channel for the transponder",
                      "CH" in text and "TRANSPONDER" not in text, text[-200:])
                text = cli(sock, "dma show", 1.5)
                check("board started with no provider takes no stream for the transponder",
                      "DMA1 Stream 7: FREE" in text and "TRANSPONDER" not in text, text[-300:])
            finally:
                stop(proc)
                sock.close()
        if built("Transponder"):
            transponder_checks()

        # Software serial: two ports on the timer channels of the pins the configuration assigns them, their
        # lines on the host's TCP ports 5767 and 5768. With the feature on, an NMEA GPS runs on the first port's
        # two pins at 9600 baud and LTM telemetry leaves on the second port's send pin. A SmartAudio transmitter
        # later answers half duplex on that pin. A rate above 19200 and a receive pin without a timer channel
        # open no port, and MSP on a software port resets the serial assignments.
        #
        # Between LTM and SmartAudio, MAVLink telemetry leaves on that pin with every stream at 50 Hz.
        def soft_serial_checks():
            store = os.path.join(work, "softserial.bin")
            first, second = 5767, 5768

            def line_open(port):
                try:
                    socket.create_connection(("127.0.0.1", port), timeout=1).close()
                    return True
                except OSError:
                    return False

            def configure(lines, port=PORT):
                """The lines entered on the command line and saved, with the replies."""
                proc, sock = start(image, store, port=port)
                text = ""
                try:
                    time.sleep(2.5)
                    sock.sendall(b"#")
                    read_all(sock, 0.8)
                    for line in lines:
                        text += cli(sock, line)
                    cli(sock, "save", wait=2.0)
                    proc.wait(timeout=10)
                finally:
                    stop(proc)
                    sock.close()
                return text
            text = configure(("resource MOTOR 4 NONE", "resource LED_STRIP 1 NONE", "resource MOTOR 5 NONE",
                              "resource BEEPER 1 NONE", "resource SOFTSERIAL_TX 1 A02",
                              "resource SOFTSERIAL_RX 1 B08", "resource SOFTSERIAL_TX 2 B04", "feature GPS",
                              "set gps_provider = NMEA", "set gps_baud = 9600", "set gps_uart = SOFT1",
                              "feature TELEMETRY", "set telemetry_1_protocol = LTM", "set telemetry_1_baud = 9600",
                              "set telemetry_1_uart = SOFT2"))
            check("software serial pins assigned",
                  all(f"Resource is set to {pin}" in text for pin in ("A02", "B08", "B04")), text[-300:])
            check("functions assigned to the software serial ports",
                  "gps_uart set to SOFT1" in text and "telemetry_1_uart set to SOFT2" in text, text[-300:])
            proc, sock = start(image, store)
            try:
                time.sleep(3.0)
                check("software serial ports with their feature off open no line",
                      not line_open(first) and not line_open(second))
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "peripherals", 1.5)
                check("peripheral list names the feature a software serial port waits for",
                      "serial SOFT1 (feature SOFTSERIAL off): gps" in text, text[-300:])
                text = cli(sock, "timer show", 1.5)
                check("software serial ports with their feature off take no timer channel",
                      "CH" in text and "SOFTSERIAL" not in text, text[-300:])
                text = cli(sock, "feature SOFTSERIAL")
                check("software serial feature on", "Enabled SOFTSERIAL" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            gps = GPS(port=first)
            proc, sock = start(image, store)
            gps.start()
            try:
                found, raw = until(lambda: msp(sock, 106),
                                   lambda r: r is not None and len(r) >= 2 and r[0] == 2 and r[1] == 10, wait=12.0)
                check("NMEA GPS on a software serial port's two pins gives a fix with ten satellites", found,
                      repr(raw))
                kinds = set()
                size = 0
                try:
                    ltm = socket.create_connection(("127.0.0.1", second), timeout=2)
                    ltm.settimeout(0.5)
                    data = read_all(ltm, 2.5)
                    ltm.close()
                    size = len(data)
                    kinds = {kind for kind, _ in ltm_frames(data)}
                except OSError:
                    pass
                check("LTM frames leave on a software serial port's send pin", kinds >= {"G", "S", "A", "O"},
                      f"{size} {sorted(kinds)}")
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "status", 1.5)
                check("status names the GPS's software serial port at its rate",
                      "GPS: connected, SOFT1 9600 (set to 9600)" in text, text[-400:])
                text = cli(sock, "timer show", 1.5)
                placed = {}
                timer = ""
                for row in text.splitlines():
                    if row.startswith("TIM"):
                        timer = row.split(":")[0]
                    elif "SOFTSERIAL" in row:
                        placed[row.split(":", 1)[1].strip()] = f"{timer} {row.split(':')[0].strip()}"
                check("timer list puts each software serial pin on its pin's channel after the ports open",
                      placed == {"SOFTSERIAL_TX 1": "TIM2 CH3", "SOFTSERIAL_RX 1": "TIM4 CH3",
                                 "SOFTSERIAL_TX 2": "TIM3 CH1"}, repr(placed))
                text = cli(sock, "peripherals", 1.5)
                check("peripheral list names the software serial ports' functions",
                      "serial SOFT1: gps" in text and "serial SOFT2: telemetry_1" in text, text[-300:])
                soft_vtx_lines = ("set gps_baud = 57600", "set telemetry_1_uart = NONE", "set vtx_uart = SOFT2",
                                  "set vtx_type = SMARTAUDIO")
                soft_mavlink_lines = ("set telemetry_1_protocol = MAVLINK",) + tuple(
                    f"set mavlink_{name}_rate = 50"
                    for name in ("ext_status", "rc_chan", "pos", "extra1", "extra2", "extra3"))
                for line in soft_mavlink_lines if built("MAVLink_Telemetry") else soft_vtx_lines:
                    cli(sock, line)
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                gps.stop.set()
                stop(proc)
                sock.close()
            if built("MAVLink_Telemetry"):
                gps = GPS(port=first)
                proc, sock = start(image, store)
                gps.start()
                try:
                    until(lambda: msp(sock, 106),
                          lambda r: r is not None and len(r) >= 2 and r[0] == 2 and r[1] == 10, wait=12.0)
                    data = b""
                    try:
                        mav = socket.create_connection(("127.0.0.1", second), timeout=2)
                        mav.settimeout(0.5)
                        data = read_all(mav, 3.0)
                        mav.close()
                    except OSError:
                        pass
                    walked, left = mavlink_stream_walk(data)
                    ids = [m for m, _, _ in walked]
                    check("MAVLink frames on a software serial port follow one another with good checksums",
                          len(walked) >= 100 and left < 80,
                          f"{len(data)} bytes, {len(walked)} frames, {left} left: {data[len(data) - left:][:14].hex()}")
                    steps = {(b - a) % 256 for (_, a, _), (_, b, _) in zip(walked, walked[1:])}
                    check("MAVLink sequence numbers on a software serial port rise by one", steps == {1},
                          repr(sorted(steps)))
                    status = msp(sock, 101)
                    detected = status[4] if status is not None and len(status) > 5 else 0
                    expected = 35843
                    for sensor, bits in ((2, 8200), (4, 4100), (8, 16416)):
                        expected |= bits if detected & sensor else 0
                    named = []
                    at = len(data) - left - sum(size for _, _, size in walked)
                    for m, _, size in walked:
                        if m == 1:
                            named.append(int.from_bytes(data[at + 10:at + 14], "little"))
                        at += size
                    found = named.index(expected) if expected in named else len(named)
                    check("MAVLink system status names the sensors that MSP status has, a GPS once it is found",
                          len(named) - found >= 10 and set(named[found:]) == {expected}
                          and (detected & 2 != 0 or not contains("Barometer")),
                          f"sensors {detected:#x}, named {named[:3]} to {named[-3:]}, expected {expected} from {found}")
                    starts = [k for k, m in enumerate(ids) if m == 1]
                    passes = [walked[a:b] for a, b in zip(starts, starts[1:])]
                    sizes = [sum(size for _, _, size in group) for group in passes]
                    large = [group for group, size in zip(passes, sizes) if size > 255]
                    check("MAVLink stream passes on a software serial port total more than 255 bytes",
                          len(large) >= 20,
                          f"{len(large)} of {len(sizes)} passes, sizes {sorted(set(sizes))[:8]}, "
                          f"ids {[m for m, _, _ in (large[0] if large else walked[:12])]}")
                    print(f"  MAVLink on a software serial port: {len(walked)} frames, {len(large)} of {len(sizes)} "
                          f"passes over 255 bytes, sizes {sorted(set(sizes))[:8]}", flush=True)
                    check("MAVLink heartbeats arrive among the larger passes on a software serial port",
                          ids.count(0) >= 20, f"{ids.count(0)} of {len(ids)}")
                    sock.sendall(b"#")
                    read_all(sock, 0.8)
                    for line in soft_vtx_lines:
                        cli(sock, line)
                    cli(sock, "save", wait=2.0)
                    proc.wait(timeout=10)
                finally:
                    gps.stop.set()
                    stop(proc)
                    sock.close()
            vtx = SmartAudio(port=second)
            proc, sock = start(image, store)
            vtx.start()
            try:
                time.sleep(4.0)
                check("software serial port asked for a rate above 19200 opens no line", not line_open(first))
                config = msp(sock, 88)
                check("SmartAudio transmitter answers half duplex on a software serial port's send pin",
                      config is not None and len(config) >= 8 and config[0] == 3 and config[7] == 1
                      and any(c == 1 for c, _ in vtx.commands), f"{config!r} {vtx.commands[:6]!r}")
                ack = msp(sock, 89, (5800).to_bytes(2, "little") + bytes([1, 0]))
                found, _ = until(lambda: vtx.commands, lambda c: (4, 5800) in c, wait=5.0)
                check("SmartAudio frequency command leaves on the software serial port", ack == b"" and found,
                      f"{ack!r} {vtx.commands[-8:]!r}")
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "status", 1.5)
                check("status reports the GPS not connected on a software serial port that did not open",
                      "GPS: NOT CONNECTED, SOFT1" in text, text[-400:])
                text = cli(sock, "timer show", 1.5)
                check("software serial port refused for its rate takes no timer channel",
                      "SOFTSERIAL_TX 2" in text and "SOFTSERIAL_TX 1" not in text
                      and "SOFTSERIAL_RX 1" not in text, text[-400:])
                for line in ("set gps_baud = 9600", "resource SOFTSERIAL_RX 1 C00", "resource SOFTSERIAL_TX 2 NONE"):
                    cli(sock, line)
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                vtx.stop.set()
                stop(proc)
                sock.close()
            proc, sock = start(image, store)
            try:
                time.sleep(3.0)
                check("software serial port whose receive pin has no timer channel opens no line",
                      not line_open(first))
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "peripherals", 1.5)
                check("peripheral list names a software serial port without pins while the feature is on",
                      "serial SOFT2 (no pins): vtx" in text, text[-300:])
                text = cli(sock, "set msp_3_uart = SOFT1")
                check("MSP slot takes a software serial port's name", "msp_3_uart set to SOFT1" in text,
                      text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, vcp = start(image, store, port=VCP_PORT)
            try:
                time.sleep(2.5)
                vcp.sendall(b"#")
                read_all(vcp, 0.8)
                text = cli(vcp, "get msp_3_uart") + cli(vcp, "get gps_uart") + cli(vcp, "get vtx_uart")
                check("MSP saved on a software serial port resets the serial assignments",
                      all(f"{name} = NONE" in text for name in ("msp_3_uart", "gps_uart", "vtx_uart")),
                      text[-300:])
            finally:
                stop(proc)
                vcp.close()
        if built("Soft_Serial"):
            soft_serial_checks()
        # The ESC serial link: escprog and the MSP passthrough modes 0 to 4 join the request's port to an ESC's
        # line on a motor pin, the host's TCP port 5769, until the exit request. The host image writes each timer
        # setup, reset, time base, start and handler change of a link to a log. The default board has motors 1
        # and 2 on complementary channels and motors 3 and 4 on TIM2.
        def esc_serial_checks():
            line_port = 5769
            leave = b"$M<\x00\xf4\xf4"
            left = b"$M>\x00\xf4\xf4"
            refusal = "escprog: Error starting ESC connection"
            half = 84000000

            def esc_line():
                deadline = time.time() + 5
                while time.time() < deadline:
                    try:
                        esc = socket.create_connection(("127.0.0.1", line_port), timeout=1)
                        esc.settimeout(0.3)
                        return esc
                    except OSError:
                        time.sleep(0.2)
                return None

            def session(name, setup, steps):
                """An image with the setup lines saved, the steps run on its first UART and the link's log."""
                store = os.path.join(work, name + ".bin")
                log = store + ".escserial.txt"
                extra = {"ADAFLIGHT_ESC_SERIAL_LOG": log}
                if setup:
                    proc, sock = start(image, store, extra)
                    try:
                        time.sleep(2.5)
                        sock.sendall(b"#")
                        read_all(sock, 0.8)
                        for line in setup:
                            cli(sock, line)
                        cli(sock, "save", wait=2.0)
                        proc.wait(timeout=10)
                    finally:
                        stop(proc)
                        sock.close()

                def setups():
                    """The log's lines since the last read: operation, target and two values."""
                    try:
                        with open(log) as f:
                            rows = [tuple(int(v) if v.isdigit() else v for v in row.split(","))
                                    for row in f.read().split()]
                    except OSError:
                        rows = []
                    try:
                        os.remove(log)
                    except OSError:
                        pass
                    return rows
                proc, sock = start(image, store, extra)
                try:
                    time.sleep(2.5)
                    steps(sock, setups)
                finally:
                    stop(proc)
                    sock.close()

            def exchange(sock, esc, out, back):
                """Bytes sent each way on a link: what the ESC got, what came back to the host, and what the host
                got of the ESC's bytes."""
                sock.sendall(out)
                got = collect(esc, out, 3.0)
                echo = read_all(sock, 0.5)
                esc.sendall(back)
                return got, echo, collect(sock, back, 1.5)

            def end(sock):
                sock.sendall(leave)
                return collect(sock, left, 3.0)

            def by_command_line(sock, setups):
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "escprog bl 0", 1.5)
                check("ESC serial link on a complementary timer channel is refused",
                      "Using output 0." in text and refusal in text, text[-120:])
                text = cli(sock, "escprog sk 2", 1.5)
                check("SimonK link without a second timer is refused", refusal in text, text[-120:])
                try:
                    socket.create_connection(("127.0.0.1", line_port), timeout=1).close()
                    listening = True
                except OSError:
                    listening = False
                check("refused links open no ESC line", not listening)
                setups()
                text = cli(sock, "escprog bl 2", 1.5)
                esc = esc_line()
                check("BLHeli link opens on a motor pin whose channel the motor output holds",
                      "Using output 2." in text and refusal not in text and esc is not None, text[-120:])
                if esc is None:
                    return
                try:
                    out, back = b"to the ESC \x00\xff\x55", b"from it \x00\xff\xaa"
                    got, echo, heard = exchange(sock, esc, out, back)
                    check("BLHeli link sends the host's bytes to the ESC and back to the host",
                          got == out and echo == out, repr((got, echo)))
                    check("BLHeli link gives the ESC's bytes to the host", heard == back, repr(heard))
                    sock.sendall(b"$M<\x00\x01\x01")
                    got = collect(esc, b"$M<\x00\x01\x01", 3.0)
                    echo = read_all(sock, 0.5)
                    check("MSP request on a running link goes to the ESC and gets no answer",
                          got == b"$M<\x00\x01\x01" and echo == b"$M<\x00\x01\x01", repr((got, echo)))
                    reply = end(sock)
                    text = cli(sock, "escprog", 1.0)
                    check("exit request ends a link after another MSP request",
                          left in reply and "INVALID ARGUMENT COUNT" in text, repr((reply, text[-80:])))
                    rows = setups()
                    check("BLHeli link on one timer clocks bits at 19200 baud and captures on that time base",
                          rows == [("setup", 2, 65535, 1), ("reset", 2, 0, 0), ("base", 2, half // 19200, half),
                                   ("tick", 2, 1, 0), ("start", 2, 0, 0), ("edge", 2, 1, 0), ("start", 2, 0, 0),
                                   ("edge", 2, 0, 0), ("reset", 2, 0, 0), ("tick", 2, 0, 0), ("reset", 2, 0, 0)],
                          repr(rows))
                    text = cli(sock, "escprog cc 3", 1.5)
                    got, echo, heard = exchange(sock, esc, b"castle", b"creations")
                    reply = end(sock)
                    rows = setups()
                    check("Castle link passes bytes both ways without an echo at 18880 baud",
                          "Using output 3." in text and got == b"castle" and echo == b"" and heard == b"creations"
                          and left in reply and ("base", 3, half // 18880, half) in rows,
                          repr((text[-60:], got, echo, heard, reply, rows)))
                    text = cli(sock, "escprog ki 3", 1.5)
                    got, echo, heard = exchange(sock, esc, b"kiss", b"unheard")
                    reply = end(sock)
                    rows = setups()
                    check("KISS link sends with an echo at 38400 baud and has no receiver",
                          got == b"kiss" and echo == b"kiss" and heard == b"" and left in reply
                          and ("base", 3, half // 38400, half) in rows
                          and not any(r[0] == "edge" and r[2] == 1 for r in rows),
                          repr((text[-60:], got, echo, heard, reply, rows)))
                    text = cli(sock, "escprog ki 255", 1.5)
                    got, echo, heard = exchange(sock, esc, b"every motor", b"unheard")
                    reply = end(sock)
                    check("KISS link on every motor puts each byte on every motor's pin",
                          "Using all outputs." in text and got == b"every motor" and echo == b"every motor"
                          and left in reply, repr((text[-60:], got, echo, reply)))
                    owners = timer_owners(sock)
                    check("links on channels the motor outputs hold leave the timer list as it was",
                          owners.get("TIM2 CH4") == "MOTOR 3" and owners.get("TIM2 CH3") == "MOTOR 4"
                          and "MOTOR" not in owners.values(), repr(owners))
                finally:
                    esc.close()

            def with_send_pin(sock, setups):
                sock.sendall(b"#")
                read_all(sock, 0.8)
                setups()
                text = cli(sock, "escprog sk 2", 1.5)
                esc = esc_line()
                check("SimonK link opens with a send pin on a second timer",
                      "Using output 2." in text and refusal not in text and esc is not None, text[-120:])
                if esc is None:
                    return
                try:
                    out, back = b"to the ESC \x00\xff\x55", b"from it \x00\xff\xaa"
                    got, echo, heard = exchange(sock, esc, out, back)
                    reply = end(sock)
                    rows = setups()
                    check("SimonK link passes bytes both ways in its own framing without an echo",
                          got == out and echo == b"" and heard == back and left in reply,
                          repr((got, echo, heard, reply)))
                    check("SimonK link ticks every 34 microseconds on the send pin's timer and times edges on the "
                          "motor pin's",
                          rows[:10] == [("setup", 2, 65535, 1), ("setup", 8, 65535, 1), ("reset", 8, 0, 0),
                                        ("base", 8, 34, 1000000), ("tick", 8, 1, 0), ("start", 8, 0, 0),
                                        ("reset", 2, 0, 0), ("base", 2, 65535, 1000000), ("edge", 2, 1, 0),
                                        ("start", 2, 0, 0)], repr(rows))
                    owners = timer_owners(sock)
                    check("timer list puts the send pin's channel under the motors without a number",
                          owners.get("TIM3 CH1") == "MOTOR", repr(owners))
                    cli(sock, "escprog bl 2", 1.5)
                    got, echo, heard = exchange(sock, esc, out, back)
                    reply = end(sock)
                    rows = setups()
                    check("BLHeli link with a send pin clocks bits on its timer and captures on the motor pin's",
                          got == out and echo == out and heard == back and left in reply
                          and rows[:10] == [("setup", 2, 65535, 1), ("setup", 8, 65535, 1), ("reset", 8, 0, 0),
                                            ("base", 8, half // 19200, half), ("tick", 8, 1, 0), ("start", 8, 0, 0),
                                            ("reset", 2, 0, 0), ("base", 2, 65535, half), ("edge", 2, 1, 0),
                                            ("start", 2, 0, 0)],
                          repr((got, echo, heard, reply, rows)))
                finally:
                    esc.close()

            def send_pin_on_motor_timer(sock, setups):
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "escprog sk 2", 1.5)
                check("SimonK link with a send pin on the motor pin's timer is refused", refusal in text, text[-120:])
                setups()
                text = cli(sock, "escprog bl 2", 1.5)
                esc = esc_line()
                if esc is None:
                    check("BLHeli link opens with a send pin on the motor pin's timer", False, text[-120:])
                    return
                try:
                    got, echo, heard = exchange(sock, esc, b"one timer", b"shared")
                    reply = end(sock)
                    rows = setups()
                    check("BLHeli link with a send pin on the motor pin's timer keeps one time base",
                          got == b"one timer" and echo == b"one timer" and heard == b"shared" and left in reply
                          and [r for r in rows if r[0] == "base"] == [("base", 8, half // 19200, half)]
                          and ("edge", 2, 1, 0) in rows, repr((got, echo, heard, reply, rows)))
                finally:
                    esc.close()

            def unserved_timer(sock, setups):
                sock.sendall(b"#")
                read_all(sock, 0.8)
                owners = timer_owners(sock)
                text = cli(sock, "escprog bl 2", 1.5)
                check("ESC serial link on a motor pin whose timer runs no bit clock is refused",
                      owners.get("TIM5 CH4") == "MOTOR 3" and refusal in text, repr((owners, text[-120:])))
                text = cli(sock, "escprog ki 255", 1.5)
                check("KISS link on every motor is refused when no motor output runs",
                      "Using all outputs." in text and refusal in text, text[-120:])
                text = cli(sock, "escprog bl 3", 1.5)
                esc = esc_line()
                if esc is None:
                    check("BLHeli link opens on a motor pin with a free channel", False, text[-120:])
                    return
                try:
                    got, echo, heard = exchange(sock, esc, b"free", b"channel")
                    reply = end(sock)
                    after = timer_owners(sock)
                    check("BLHeli link on a motor pin with a free channel takes it under the motors",
                          "TIM2 CH3" not in owners and after.get("TIM2 CH3") == "MOTOR" and got == b"free"
                          and heard == b"channel" and left in reply, repr((owners, after, got, heard, reply)))
                    cli(sock, "escprog bl 3", 1.5)
                    got, echo, heard = exchange(sock, esc, b"again", b"open")
                    reply = end(sock)
                    check("second link on that pin opens before a restart",
                          got == b"again" and heard == b"open" and left in reply, repr((got, heard, reply)))
                finally:
                    esc.close()

            def by_msp(sock, setups):
                pulses = b"".join(v.to_bytes(2, "little") for v in [1100, 1200, 1300, 1400] + [1000] * 4)

                def outputs():
                    msp(sock, 214, pulses)
                    time.sleep(0.3)
                    raw = msp(sock, 104)
                    return [int.from_bytes(raw[i:i + 2], "little") for i in range(0, 8, 2)] if raw else []
                before = outputs()
                refused = msp(sock, 245, bytes([1, 4]))
                api = msp(sock, 1)
                check("MSP passthrough request for a motor past the last one is answered 0 and starts no link",
                      refused == b"\x00" and api is not None and len(api) == 3, repr((refused, api)))
                setups()
                started = msp(sock, 245, bytes([1, 2]))
                esc = esc_line()
                if esc is None:
                    check("MSP passthrough mode 1 opens a BLHeli link", False, repr(started))
                    return
                try:
                    got, echo, heard = exchange(sock, esc, b"by MSP", b"answer")
                    reply = end(sock)
                    api = msp(sock, 1)
                    rows = setups()
                    check("MSP passthrough mode 1 opens a BLHeli link on the request's motor and port until the exit "
                          "request",
                          started == b"\x01" and got == b"by MSP" and echo == b"by MSP" and heard == b"answer"
                          and left in reply and api is not None and len(api) == 3 and ("tick", 2, 1, 0) in rows,
                          repr((started, got, echo, heard, reply, api, rows)))
                    after = outputs()
                    check("motors stay stopped after a link's exit",
                          before == [1100, 1200, 1300, 1400] and after == [0, 0, 0, 0], repr((before, after)))
                    started = msp(sock, 245, bytes([0, 2]))
                    api = msp(sock, 1)
                    check("MSP passthrough request whose link does not open leaves MSP running",
                          started == b"\x01" and api is not None and len(api) == 3, repr((started, api)))
                finally:
                    esc.close()

            def every_motor_by_msp(sock, setups):
                pulses = b"".join(v.to_bytes(2, "little") for v in [1100, 1200, 1300, 1400] + [1000] * 4)

                def outputs():
                    msp(sock, 214, pulses)
                    time.sleep(0.3)
                    raw = msp(sock, 104)
                    return [int.from_bytes(raw[i:i + 2], "little") for i in range(0, 8, 2)] if raw else []
                before = outputs()
                setups()
                started = msp(sock, 245, bytes([3, 0]))
                esc = esc_line()
                if esc is None:
                    check("MSP passthrough mode 3 opens KISS on every motor", False, repr(started))
                    return
                try:
                    sock.sendall(b"every motor")
                    got = collect(esc, b"every motor", 3.0)
                    reply = end(sock)
                    rows = setups()
                    check("MSP passthrough mode 3 opens KISS on every motor at 38400 baud",
                          started == b"\x01" and got == b"every motor" and left in reply
                          and [r for r in rows if r[0] == "base"] == [("base", 3, half // 38400, half)]
                          and [r[1] for r in rows if r[0] == "setup"] == [0, 1, 2, 3],
                          repr((started, got, reply, rows)))
                    after = outputs()
                    check("motors stay stopped after a KISS link on every motor",
                          before == [1100, 1200, 1300, 1400] and after == [0, 0, 0, 0], repr((before, after)))
                finally:
                    esc.close()

            def send_pin_refused(name):
                def steps(sock, setups):
                    sock.sendall(b"#")
                    read_all(sock, 0.8)
                    text = cli(sock, "escprog bl 2", 1.5)
                    check(name, "Using output 2." in text and refusal in text, text[-120:])
                return steps

            session("escserial", (), by_command_line)
            session("escsendpin", ("resource BEEPER 1 NONE", "resource ESCSERIAL 1 B04"), with_send_pin)
            session("escsametimer", ("resource MOTOR 4 NONE", "resource ESCSERIAL 1 A02"), send_pin_on_motor_timer)
            session("esctim5", ("timer A03 AF2",), unserved_timer)
            session("escsendtim5", ("resource MOTOR 4 NONE", "resource ESCSERIAL 1 A02", "timer A02 AF2"),
                    send_pin_refused("ESC serial link with a send pin whose timer runs no bit clock is refused"))
            session("escsendheld", ("resource ESCSERIAL 1 B08",),
                    send_pin_refused("ESC serial link with a send pin whose channel another function holds is refused"))
            session("escmsp", (), by_msp)
            session("escmspall", (), every_motor_by_msp)
        esc_serial_checks()

    @staticmethod
    def first_store_storage(image, work):
        store = os.path.join(work, "eeprom.bin")
        if built("SD_Card"):
            card = os.path.join(work, "sdcard.img")
            fat16_image(card, 40960)
            proc, sock = start(image, store, {"ADAFLIGHT_SD_IMAGE": card})
            try:
                time.sleep(1.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "set blackbox_device = SDCARD")
                check("flight log device set to the card", "blackbox_device set to SDCARD" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store, {"ADAFLIGHT_SD_IMAGE": card})
            try:
                time.sleep(6.0)
                summary = msp(sock, 79)
                check("MSP SD card summary reports the card ready",
                      summary is not None and len(summary) == 11 and summary[0] == 1 and summary[1] == 4, repr(summary))
                total = int.from_bytes(summary[7:11], "little") if summary and len(summary) == 11 else 0
                check("MSP SD card summary sizes the card", total == 20480, str(total))
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "sd_info")
                check("sd_info names the card", "20480kB" in text and "'ADAFL FS: Ready" in text, text[-160:])
                deadline = time.time() + 15
                while time.time() < deadline:
                    data, why = fat16_log(card)
                    if data is not None and data.startswith(b"H Product:"):
                        break
                    time.sleep(0.5)
            finally:
                stop(proc)
                sock.close()
            data, why = fat16_log(card)
            check("card image holds the log file", data is not None, why)
            check("log file on the card starts with the header",
                  data is not None and data.startswith(b"H Product:Blackbox flight data recorder by Nicholas Sherlock\n"),
                  repr(data[:60] if data else data))
            check("log file on the card names the firmware", data is not None and b"H Firmware type:Adaflight\n" in data,
                  repr(data[:200] if data else data))
        chip = os.path.join(work, "flash.img")
        with open(chip, "wb") as f:
            f.write(b"\xff" * (16 * 1024 * 1024))
        proc, sock = start(image, store, {"ADAFLIGHT_FLASH_IMAGE": chip})
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "set blackbox_device = SPIFLASH")
            check("flight log device set to the flash chip", "blackbox_device set to SPIFLASH" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store, {"ADAFLIGHT_FLASH_IMAGE": chip})
        try:
            started = time.time()
            deadline = started + 24.0
            while True:
                summary = msp(sock, 70)
                used = int.from_bytes(summary[9:13], "little") if summary and len(summary) == 13 else 0
                if used >= 2048 or time.time() > deadline:
                    break
                time.sleep(0.5)
            sectors = int.from_bytes(summary[1:5], "little") if summary and len(summary) == 13 else 0
            size = int.from_bytes(summary[5:9], "little") if summary and len(summary) == 13 else 0
            used = int.from_bytes(summary[9:13], "little") if summary and len(summary) == 13 else 0
            check("MSP flash summary reports the chip ready",
                  summary is not None and len(summary) == 13 and summary[0] == 3, repr(summary))
            check("MSP flash summary sizes the chip", sectors == 256 and size == 16 * 1024 * 1024, f"{sectors} {size}")
            waited = time.time() - started
            sock.sendall(b"#")
            read_all(sock, 0.8)
            status = "" if used >= 2048 else cli(sock, "status", 1.5)[-400:]
            check("MSP flash summary counts the log's bytes", 2048 <= used < 16 * 1024 * 1024,
                  f"{used} after {waited:.1f} s {status}")
            text = cli(sock, "flash_info", 1.5)
            check("flash_info names the chip", "sectors=256" in text and "FlashFS size=16777216" in text, text[-200:])
            text = cli(sock, "flash_read 0 60", 1.5)
            check("flash_read shows the header", "H Product:Blackbox flight data recorder" in text, text[-200:])
        finally:
            stop(proc)
            sock.close()
        with open(chip, "rb") as f:
            head = f.read(4096)
        check("flash image starts with the log header",
              head.startswith(b"H Product:Blackbox flight data recorder by Nicholas Sherlock\n"), repr(head[:60]))
        check("flash image names the firmware", b"H Firmware type:Adaflight\n" in head, repr(head[:200]))
        if built("Mass_Storage"):
            mass_storage_checks(image, store, chip, work)
        acro_trainer_checks(image, work)
        horizon_stick_checks(image, work)
        chirp_checks(image, work)
        settings_in_flight_checks(image, work)
        single_frame_checks(image, work)
        saved_settings_checks(image, work)
        if contains("GPS"):
            rescue_settings_checks(image, work)
        if contains("Compass"):
            heading_hold_checks(image, work)
        ez_landing_checks(image, work)
        rangefinder_altitude_checks(image, work)
        optical_flow_velocity_checks(image, work)
        battery_profile_checks(image, work)
        if contains("GPS"):
            arming_request_checks(image, work)
        timer_setting_checks(image, work)
        sim_servo_checks(image, work)
        filter_order_checks(image, work)
        status_request_checks(image, work)
        command_line_fact_checks(image, work)
        gyro_calibration_end_checks(image, work)
        display_input_checks(image, work)
        post_flight_page_checks(image, work)
        rescue_warning_checks(image, work)
        display_profile_checks(image, work)
        if contains("GPS"):
            display_size_checks(image, work)
        activity_led_checks(image, work)
        flash_read_checks(image, store, chip)
        proc, sock = start(image, store, {"ADAFLIGHT_FLASH_IMAGE": chip})
        try:
            def flash_used():
                summary = msp(sock, 70)
                return int.from_bytes(summary[9:13], "little") if summary and len(summary) == 13 else -1
            logged, before = until(flash_used, lambda used: used >= 2048, wait=24.0)
            erase = msp(sock, 72)
            emptied, after = until(flash_used, lambda used: 0 <= used < before, wait=10.0)
            check("MSP flash erase empties the flight log's chip", logged and erase == b"" and emptied,
                  f"{before} {after} {erase!r}")
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "set blackbox_uart = NONE")
            check("flight log port released", "blackbox_uart set to NONE" in text, text[-120:])
            text = cli(sock, "set vtx_uart = UART6")
            check("transmitter port assigned", "vtx_uart set to UART6" in text, text[-120:])
            text = cli(sock, "set vtx_type = SMARTAUDIO")
            check("transmitter type set to SmartAudio", "vtx_type set to SMARTAUDIO" in text, text[-120:])
            text = cli(sock, "aux 0 40 1 1700 2100 0 0")
            check("USER1 range set", "aux 0 40 1 1700 2100 0 0" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        vtx = SmartAudio()
        proc, sock = start(image, store)
        vtx.start()
        try:
            time.sleep(4.0)
            config = msp(sock, 88)
            check("MSP VTX config names a ready SmartAudio device",
                  config is not None and len(config) >= 8 and config[0] == 3 and config[7] == 1, repr(config))
            check("SmartAudio settings request reaches the transmitter", any(c == 1 for c, _ in vtx.commands),
                  repr(vtx.commands[:6]))
            ack = msp(sock, 89, (5800).to_bytes(2, "little") + bytes([1, 0]))
            check("MSP VTX config write accepted", ack == b"", repr(ack))
            time.sleep(2.0)
            check("SmartAudio frequency command reaches the transmitter", (4, 5800) in vtx.commands,
                  repr(vtx.commands[-8:]))
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "vtx_info")
            check("vtx_info lists the power levels", "level " in text and " mW" in text, text[-160:])
            text = cli(sock, "tasks", 1.5)
            check("PINIO box task runs for the USER1 range", "PINIOBOX" in text, text[-300:])
            text = cli(sock, "set vtx_uart = NONE")
            check("transmitter port released", "vtx_uart set to NONE" in text, text[-120:])
            text = cli(sock, "feature ESC_SENSOR")
            check("ESC sensor feature on", "Enabled" in text, text[-120:])
            text = cli(sock, "set esc_sensor_uart = UART6")
            check("ESC sensor port assigned", "esc_sensor_uart set to UART6" in text, text[-120:])
            text = cli(sock, "set osd_esc_tmp_pos = 2241")
            check("ESC temperature element placed", "osd_esc_tmp_pos set to 2241" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            vtx.stop.set()
            stop(proc)
            sock.close()
        vtx_store = os.path.join(work, "spekvtx.bin")
        proc, sock = start(image, vtx_store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ("vtx_uart = UART6", "vtx_type = SMARTAUDIO", "serialrx_provider = SPEK2048", "rx_uart = UART3"):
                text = cli(sock, f"set {line}")
                check(f"Spektrum VTX control setting {line}", line.replace(" = ", " set to ") in text, text[-120:])
            for line in ("vtxtable bands 5", "vtxtable channels 8",
                         "vtxtable band 1 BOSCAM_A A FACTORY 5865 5845 5825 5805 5785 5765 5745 5725",
                         "vtxtable band 2 BOSCAM_B B FACTORY 5733 5752 5771 5790 5809 5828 5847 5866",
                         "vtxtable band 3 BOSCAM_E E FACTORY 5705 5685 5665 5645 5885 5905 5925 5945",
                         "vtxtable band 4 FATSHARK F FACTORY 5740 5760 5780 5800 5820 5840 5860 5880",
                         "vtxtable band 5 RACEBAND R FACTORY 5658 5695 5732 5769 5806 5843 5880 5917",
                         "vtxtable powerlevels 4", "vtxtable powervalues 0 1 2 3",
                         "vtxtable powerlabels 25 200 500 800"):
                cli(sock, line)
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        vtx = SmartAudio()
        frame = spektrum_frame([1500, 1599, 988, 1500] + [1500] * 10)
        sender = SerialReceiver(frame[:12] + bytes([0xE0, 0x23, 0xE0, 0x04]))
        proc, sock = start(image, vtx_store)
        vtx.start()
        sender.start()
        try:
            time.sleep(4.0)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for name, value, what in (("vtx_band", 5, "race band"), ("vtx_channel", 4, "channel 4"),
                                      ("vtx_freq", 5769, "table frequency of race band channel 4"),
                                      ("vtx_power", 2, "SmartAudio power index for 100 to 299 mW")):
                text = cli(sock, f"get {name}")
                check(f"Spektrum VTX control sets the {what}", f"{name} = {value}" in text, text[-120:])
            # The change saves with a confirmation beep: one short pulse on its own in this start's beeper log.
            try:
                with open(vtx_store + ".beeper.txt") as f:
                    rows = [tuple(int(v) for v in line.split(",")) for line in f.read().split()]
            except (OSError, ValueError):
                rows = []
            last = []
            for row in rows:
                if last and row[0] < last[-1][0]:
                    last = []
                last.append(row)
            groups = []
            for a, b in zip(last, last[1:]):
                if a[1] == 1 and b[1] == 0:
                    if groups and a[0] - groups[-1][-1][0] - groups[-1][-1][1] <= 150:
                        groups[-1].append((a[0], b[0] - a[0]))
                    else:
                        groups.append([(a[0], b[0] - a[0])])
            check("Spektrum VTX control's save confirms with one beep",
                  any(len(g) == 1 and g[0][1] <= 60 for g in groups), repr([[p[1] for p in g] for g in groups]))
        finally:
            sender.stop.set()
            vtx.stop.set()
            stop(proc)
            sock.close()
        # A table band written over MSP reaches the running table at the next save: band 1, channel 2 looks up
        # the stored table's frequency before the save and the written one after it.
        vtx = SmartAudio()
        proc, sock = start(image, vtx_store)
        vtx.start()
        try:
            time.sleep(4.0)
            name = b"NEWBAND1"
            written = msp(sock, 227, bytes([1, len(name)]) + name + b"N" + bytes([0, 8])
                          + struct.pack("<8H", 5600, 5610, 5620, 5630, 5640, 5650, 5660, 5670))
            msp(sock, 89, struct.pack("<H", 1))
            before = msp(sock, 88)
            saved = msp(sock, 250)
            time.sleep(1.0)
            msp(sock, 89, struct.pack("<H", 1))
            after = msp(sock, 88)
            def frequency(reply):
                return int.from_bytes(reply[5:7], "little") if reply is not None and len(reply) >= 7 else None
            check("a VTX table band written over MSP waits for a save",
                  written == b"" and frequency(before) == 5845, repr(before))
            check("a save loads a VTX table band written over MSP into the running table",
                  saved == b"" and frequency(after) == 5610, repr(after))
        finally:
            vtx.stop.set()
            stop(proc)
            sock.close()
        msp_vtx_store = os.path.join(work, "mspvtx.bin")
        proc, sock = start(image, msp_vtx_store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ("vtx_type = MSP", "osd_displayport_device = MSP", "osd_uart = UART3", "debug_mode = VTX_MSP"):
                text = cli(sock, f"set {line}")
                check(f"MSP transmitter setting {line}", line.replace(" = ", " set to ") in text, text[-120:])
            for line in ("vtxtable bands 1", "vtxtable channels 8",
                         "vtxtable band 1 BOSCAM_A A FACTORY 5865 5845 5825 5805 5785 5765 5745 5725",
                         "vtxtable powerlevels 2", "vtxtable powervalues 25 200", "vtxtable powerlabels 25 200"):
                cli(sock, line)
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, msp_vtx_store)
        try:
            time.sleep(2.5)
            goggle = socket.create_connection(("127.0.0.1", RX_PORT), timeout=1)
            goggle.settimeout(0.3)
            read_all(goggle, 0.5)
            goggle.sendall(b"$M<\x00\x58\x58")
            reply = read_all(goggle, 0.6)
            body = bytes([4, 89]) + (3).to_bytes(2, "little") + bytes([2, 0])
            check_byte = 0
            for b in body:
                check_byte ^= b
            goggle.sendall(b"$M<" + body + bytes([check_byte]))
            pushed = read_all(goggle, 2.0)
            goggle.close()
            check("MSP transmitter answers the VTX configuration request with its type", b"$M>\x0f\x58\x05" in reply,
                  repr(reply[:40]))
            check("MSP transmitter pushes its configuration after a goggle's write",
                  b"$X>\x00\x58\x00\x0f\x00\x05\x01\x04\x02" in pushed, repr(pushed[:80]))
            status = msp2(sock, 0x3004)
            check("MSP device status names an MSP transmitter", status is not None and len(status) >= 16
                  and status[0] == 5, repr(status))
            values = debug_values(sock)
            check("MSP transmitter's debug values count its frame on the goggle's MSP port",
                  len(values) == 8 and values[0] >= 1 and values[1] == 0 and values[3] == 2, repr(values))
        finally:
            stop(proc)
            sock.close()
        crsf_vtx_store = os.path.join(work, "crsfvtx.bin")
        proc, sock = start(image, crsf_vtx_store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ("vtx_type = MSP", "vtx_uart = UART3", "rx_uart = UART3", "osd_uart = UART1",
                         "debug_mode = VTX_MSP"):
                text = cli(sock, f"set {line}")
                check(f"CRSF port MSP transmitter setting {line}", line.replace(" = ", " set to ") in text,
                      text[-120:])
            for line in ("vtxtable bands 1", "vtxtable channels 8",
                         "vtxtable band 1 BOSCAM_A A FACTORY 5865 5845 5825 5805 5785 5765 5745 5725",
                         "vtxtable powerlevels 2", "vtxtable powervalues 25 200", "vtxtable powerlabels 25 200"):
                cli(sock, line)
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, crsf_vtx_store)
        receiver = Receiver()
        receiver.start()
        try:
            time.sleep(3.0)
            receiver.outbox.append(crsf_msp_request(bytes([0x30, 4, 89, 3, 0, 2, 0])))
            time.sleep(2.0)
            pushes = [f for f in receiver.msp_replies
                      if f[3:5] == bytes([0xEC, 0xC8]) and f[5:11] == bytes([0x50, 0, 0x58, 0, 0x0F, 0])]
            check("MSP transmitter on the CRSF port pushes its configuration over the CRSF link",
                  len(pushes) >= 1 and pushes[0][11:15] == bytes([5, 1, 4, 2]), repr(receiver.msp_replies[:3]))
            sock.sendall(msp_frame(254))
            found = msp_pushes(read_all(sock, 0.6), 254)
            values = list(struct.unpack("<8h", found[-1][:16])) if found and len(found[-1]) >= 16 else []
            check("MSP transmitter's debug values name the CRSF port and the telemetry link",
                  len(values) == 8 and values[0] >= 1 and values[1] == 1 and values[3] == 2, repr(values))
        finally:
            receiver.stop.set()
            stop(proc)
            sock.close()
        shared_store = os.path.join(work, "crsfdisplay.bin")
        proc, sock = start(image, shared_store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ("vtx_type = MSP", "vtx_uart = UART3", "rx_uart = UART3"):
                text = cli(sock, f"set {line}")
                check(f"display port fallback setting {line}", line.replace(" = ", " set to ") in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, shared_store)
        receiver = Receiver()
        receiver.start()
        try:
            time.sleep(3.0)
            receiver.outbox.append(crsf_msp_request(bytes([0x30, 0, 1])))
            time.sleep(2.0)
            check("MSP display port leaves a CRSF receiver's line alone",
                  receiver.frames.get(0x08, 0) >= 30 and len(receiver.msp_replies) >= 1, repr(receiver.frames))
        finally:
            receiver.stop.set()
            stop(proc)
            sock.close()
        esc = ESC()
        proc, sock = start(image, store)
        esc.start()
        try:
            time.sleep(7.5)
            data = msp(sock, 134)
            readings = [(data[1 + 3 * m], int.from_bytes(data[2 + 3 * m:4 + 3 * m], "little")) for m in range(4)] \
                if data and len(data) == 13 else []
            check("MSP ESC sensor data reads each motor's temperature and rate",
                  data is not None and len(data) == 13 and data[0] == 4 and readings == [(42, 345)] * 4, repr(data))
            data = msp(sock, 139)
            first = (int.from_bytes(data[1:5], "little"), data[7], int.from_bytes(data[8:10], "little"),
                     int.from_bytes(data[10:12], "little"), int.from_bytes(data[12:14], "little")) \
                if data and len(data) == 53 else None
            check("MSP motor telemetry reads the ESC sensor's values", first == (4929, 42, 1610, 250, 77), repr(first))
            try:
                with open(store + ".osd.txt") as f:
                    rows = f.read().splitlines()
            except OSError:
                rows = []
            check("OSD draws the ESC temperature", len(rows) > 6 and re.match(r"^.E. 42", rows[6]) is not None,
                  repr(rows[6] if len(rows) > 6 else rows))
            esc.stop.set()
            esc.join(timeout=2)
            info = ESCInfo(store + ".dshot.txt")
            info.start()
            time.sleep(0.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "tasks", 1.5)
            check("ESC sensor task runs", "ESC_SENSOR" in text, text[-300:])
            for _ in range(3):
                text = cli(sock, "dshotprog 0 6", 1.5)
                if "ESC Type: KISS24A" in text:
                    break
            check("dshotprog reads the ESC's information",
                  "ESC Type: KISS24A" in text and "mcu serial no: 0x010203-040506-070809-0a0b0c" in text.lower()
                  and "Firmware Version: 1.31b" in text and "3D: off" in text, text[-400:])
        finally:
            esc.stop.set()
            if "info" in locals():
                info.stop.set()
            stop(proc)
            sock.close()

    @staticmethod
    def telemetry(image, work):
        if built("LTM_Telemetry"):
            store = os.path.join(work, "ltm.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "feature TELEMETRY")
                check("telemetry feature on", "Enabled" in text, text[-120:])
                text = cli(sock, "set telemetry_1_protocol = LTM")
                check("telemetry provider set to LTM", "telemetry_1_protocol set to LTM" in text, text[-120:])
                text = cli(sock, "set telemetry_1_uart = UART3")
                check("LTM port assigned", "telemetry_1_uart set to UART3" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                ltm = socket.create_connection(("127.0.0.1", RX_PORT), timeout=1)
                ltm.settimeout(0.3)
                frames = ltm_frames(read_all(ltm, 1.5))
                ltm.close()
                letters = "".join(f for f, _ in frames)
                check("LTM sends attitude frames ten times a second", 10 <= letters.count("A") <= 20, letters)
                status = [p for f, p in frames if f == "S"]
                check("LTM status frames report disarmed in rate mode", bool(status) and status[-1][6] == 1 << 2,
                      repr(status[-1:]))
                check("LTM sends an origin frame every tenth cycle", 1 <= letters.count("O") <= 3, letters)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                sock.sendall(b"bl\r\n")
                read_all(sock, 0.8)
                try:
                    code = proc.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    code = None
                check("bl restarts into the bootloader", code == 2, repr(code))
            finally:
                stop(proc)
                sock.close()
        if built("MAVLink_Telemetry"):
            store = os.path.join(work, "mavlink.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                mission = 16427 in {int(w) for w in cli(sock, "options").split() if w.isdigit()}
                text = cli(sock, "feature TELEMETRY")
                check("telemetry feature on for MAVLink", "Enabled" in text, text[-120:])
                text = cli(sock, "set telemetry_1_protocol = MAVLINK")
                check("telemetry provider set to MAVLink", "telemetry_1_protocol set to MAVLINK" in text, text[-120:])
                text = cli(sock, "set telemetry_1_uart = UART3")
                check("MAVLink port assigned", "telemetry_1_uart set to UART3" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                mav = socket.create_connection(("127.0.0.1", RX_PORT), timeout=1)
                mav.settimeout(0.3)
                frames = mavlink_frames(read_all(mav, 3.0))
                ids = [m for m, _ in frames]
                check("MAVLink sends heartbeats", ids.count(0) >= 2, repr(ids[:40]))
                check("MAVLink sends attitude messages", ids.count(30) >= 4, repr(ids[:40]))
                mav.sendall(mavlink_command_long(512, 148.0))
                replies = mavlink_frames(read_all(mav, 1.5))
                ids = [m for m, _ in replies]
                check("MAVLink answers an autopilot version request", 148 in ids and 77 in ids, repr(ids[:40]))
                if mission:
                    mavlink_mission_upload(mav)
                    mav.close()
                    stop(proc)
                    sock.close()
                    proc, sock = start(image, store)
                    time.sleep(2.5)
                    mav = socket.create_connection(("127.0.0.1", RX_PORT), timeout=1)
                    mav.settimeout(0.3)
                    mavlink_mission_readback(mav)
                else:
                    print("SKIP the MAVLink mission checks: the build leaves the flight plan out")
                mav.close()
                ack = msp(sock, 68, bytes([1]))
                check("MSP reboot into the bootloader accepted", ack == bytes([1]), repr(ack))
                try:
                    code = proc.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    code = None
                check("MSP reboot restarts into the bootloader", code == 2, repr(code))
            finally:
                stop(proc)
                sock.close()
        if built("MAVLink_Receiver"):
            store = os.path.join(work, "mavlinkrx.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "feature TELEMETRY")
                check("telemetry feature on for the MAVLink receiver", "Enabled" in text, text[-120:])
                text = cli(sock, "set serialrx_provider = MAVLINK")
                check("receiver protocol set to MAVLINK", "serialrx_provider set to MAVLINK" in text, text[-120:])
                text = cli(sock, "set rx_uart = UART3")
                check("MAVLINK port assigned", "rx_uart set to UART3" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store)
            sender = SerialReceiver(mavlink_override([1500, 1599, 988, 1500] + [1500] * 10))
            sender.start()
            try:
                time.sleep(2.5)
                passed, values = until(lambda: rc_values(sock),
                                       lambda v: len(v) == 4 and abs(v[0] - 1500) <= 2 and abs(v[1] - 1599) <= 2
                                       and abs(v[2] - 1500) <= 2 and v[3] <= 1000)
                check("MAVLINK channels reach the MSP RC reply", passed, repr(values))
                time.sleep(1.0)
                ids = [m for m, _ in mavlink_frames(sender.received)]
                check("MAVLink telemetry heartbeats ride on the receiver's port", ids.count(0) >= 2, repr(ids[:40]))
            finally:
                sender.stop.set()
                stop(proc)
                sock.close()
        us = [1500, 1599, 988, 1500] + [1500] * 10
        for name, frame, expected in (("CRSF", crsf_frame([992, 1150, 172, 992] + [992] * 12),
                                       bytes.fromhex("c80732ecc810019ee8")),
                                      ("SRXL2", srxl2_frame(us), b"\xa6\x41")):
            bind_store = os.path.join(work, name.lower() + "bind.bin")
            proc, sock = start(image, bind_store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, f"set serialrx_provider = {name}")
                check(f"{name} receiver set for binding", f"serialrx_provider set to {name}" in text, text[-120:])
                text = cli(sock, "set rx_uart = UART3")
                check(f"{name} bind port assigned", "rx_uart set to UART3" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, bind_store)
            sender = SerialReceiver(frame)
            sender.start()
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "bind_rx")
                check(f"bind_rx starts a {name} bind", "Binding..." in text, text[-120:])
                time.sleep(1.0)
                check(f"{name} receiver gets its bind frame", expected in sender.received, repr(sender.received[:48]))
            finally:
                sender.stop.set()
                stop(proc)
                sock.close()
        store = os.path.join(work, "srxl2tlm.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "feature TELEMETRY")
            check("telemetry feature on for SRXL2", "Enabled" in text, text[-120:])
            text = cli(sock, "set serialrx_provider = SRXL2")
            check("receiver protocol set to SRXL2 for telemetry", "serialrx_provider set to SRXL2" in text, text[-120:])
            text = cli(sock, "set rx_uart = UART3")
            check("SRXL2 telemetry port assigned", "rx_uart set to UART3" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        us = [1500, 1599, 988, 1500] + [1500] * 10
        sender = SerialReceiver([srxl2_frame(us), srxl2_frame(us, reply=0x31)])
        sender.start()
        try:
            time.sleep(2.5)
            passed, values = until(lambda: rc_values(sock),
                                   lambda v: len(v) == 4 and abs(v[0] - 1500) <= 2 and abs(v[1] - 1599) <= 2
                                   and abs(v[2] - 1500) <= 2 and v[3] <= 1000)
            check("SRXL2 channels reach the MSP RC reply with telemetry on", passed, repr(values))
            time.sleep(1.0)
            replies = sender.received.count(b"\xa6\x80\x16")
            check("SRXL2 receiver gets telemetry packets when it asks", replies >= 2, repr(sender.received[:48]))
        finally:
            sender.stop.set()
            stop(proc)
            sock.close()
        store = os.path.join(work, "frskyhub.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "feature TELEMETRY")
            check("telemetry feature on for the FrSky hub", "Enabled" in text, text[-120:])
            text = cli(sock, "set telemetry_1_protocol = FRSKY_HUB")
            check("telemetry provider set to the FrSky hub", "telemetry_1_protocol set to FRSKY_HUB" in text,
                  text[-120:])
            text = cli(sock, "set telemetry_1_uart = UART3")
            check("FrSky hub port assigned", "telemetry_1_uart set to UART3" in text, text[-120:])
            if contains("Rangefinder"):
                for line in ("rangefinder_hardware = TFMINI", "rangefinder_uart = UART4"):
                    text = cli(sock, "set " + line)
                    check(f"FrSky hub rangefinder {line}", line.replace(" = ", " set to ") in text, text[-120:])
                text = cli(sock, "feature RANGEFINDER")
                check("rangefinder feature on for the FrSky hub", "Enabled" in text, text[-120:])
                if contains("Barometer"):
                    text = cli(sock, "set baro_hardware = NONE")
                    check("FrSky hub rangefinder check has no barometer", "baro_hardware set to NONE" in text,
                          text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        lidar = Lidar()
        lidar.start()
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            hub = socket.create_connection(("127.0.0.1", RX_PORT), timeout=1)
            hub.settimeout(0.3)
            frames = hub_frames(read_all(hub, 1.3))
            hub.close()
            ids = [i for i, _ in frames]
            check("FrSky hub sends the acceleration frames every 125 ms", 6 <= ids.count(0x24) <= 14, repr(ids[:40]))
            if built("Rangefinder"):
                check("FrSky hub sends the vario and altitude frames with a rangefinder",
                      0x30 in ids and 0x10 in ids and 0x21 in ids, repr(sorted(set(ids))))
        finally:
            lidar.stop.set()
            stop(proc)
            sock.close()
        if built("Barometer"):
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                cli(sock, "feature -RANGEFINDER")
                text = cli(sock, "set rangefinder_hardware = NONE")
                check("FrSky hub barometer check has no rangefinder",
                      "rangefinder_hardware set to NONE" in text or not contains("Rangefinder"), text[-120:])
                text = cli(sock, "set baro_hardware = AUTO")
                check("FrSky hub barometer check has a barometer", "baro_hardware set to AUTO" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                hub = socket.create_connection(("127.0.0.1", RX_PORT), timeout=1)
                hub.settimeout(0.3)
                ids = {i for i, _ in hub_frames(read_all(hub, 1.3))}
                hub.close()
                check("FrSky hub sends the vario and altitude frames with a barometer alone",
                      0x30 in ids and 0x10 in ids and 0x21 in ids, repr(sorted(ids)))
            finally:
                stop(proc)
                sock.close()
        if built("IBus_Telemetry"):
            store = os.path.join(work, "ibustlm.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "feature TELEMETRY")
                check("telemetry feature on for iBus", "Enabled" in text, text[-120:])
                text = cli(sock, "set telemetry_1_protocol = IBUS")
                check("telemetry provider set to iBus", "telemetry_1_protocol set to IBUS" in text, text[-120:])
                text = cli(sock, "set telemetry_1_uart = UART3")
                check("iBus telemetry port assigned", "telemetry_1_uart set to UART3" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                line = socket.create_connection(("127.0.0.1", RX_PORT), timeout=1)
                line.settimeout(0.3)
                replies = []
                for command in (0x80, 0x90, 0xA0):
                    line.sendall(ibus_request(command, 1))
                    replies.append(read_all(line, 0.3))
                    line.sendall(replies[-1])
                    time.sleep(0.05)
                line.close()
                check("iBus telemetry answers the discovery", replies[0] == ibus_request(0x80, 1), repr(replies[0]))
                check("iBus telemetry gives the sensor type and value",
                      len(replies[1]) == 6 and replies[1][:2] == bytes([0x06, 0x91])
                      and len(replies[2]) == 6 and replies[2][:2] == bytes([0x06, 0xA1]), repr(replies[1:]))
            finally:
                stop(proc)
                sock.close()
        store = os.path.join(work, "smartport.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "feature TELEMETRY")
            check("telemetry feature on for SmartPort", "Enabled" in text, text[-120:])
            text = cli(sock, "set telemetry_1_protocol = SMARTPORT")
            check("telemetry provider set to SmartPort", "telemetry_1_protocol set to SMARTPORT" in text, text[-120:])
            text = cli(sock, "set telemetry_1_uart = UART3")
            check("SmartPort port assigned", "telemetry_1_uart set to UART3" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            line = socket.create_connection(("127.0.0.1", RX_PORT), timeout=1)
            line.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            line.settimeout(0.01)
            data = b""
            for _ in range(80):
                line.sendall(bytes([0x7E, 0x1B]))
                time.sleep(0.012)
                try:
                    data += line.recv(4096)
                except socket.timeout:
                    pass
            line.sendall(sport_request(bytes([0x30, 0x00, 0x01, 0x00, 0x00, 0x00])))
            msp_bytes = b""
            for _ in range(12):
                time.sleep(0.012)
                line.sendall(bytes([0x7E, 0x1B]))
                time.sleep(0.012)
                try:
                    msp_bytes += line.recv(4096)
                except socket.timeout:
                    pass
            line.close()
            frames = sport_frames(data)
            ids = sorted({i for i, _ in frames})
            check("SmartPort answers the polls with checked data frames", len(frames) >= 20, repr(ids))
            check("SmartPort sends the battery voltage", 0x0210 in ids, repr(ids))
            if contains("Barometer"):
                check("SmartPort sends a barometer's altitude and climb rate", {0x0100, 0x0110} <= set(ids), repr(ids))
            chunks = sport_msp_frames(msp_bytes)
            check("SmartPort answers an MSP request with server frames", len(chunks) >= 2, repr(chunks[:3]))
            check("SmartPort MSP reply opens with its status, size, command and the API version",
                  chunks[:1] == [bytes([0x30, 3, 1, 0, 1, 49])], repr(chunks[:1]))
            check("SmartPort MSP reply pads its last chunk with zeros", chunks[1:2] == [bytes([0x21, 0, 0, 0, 0, 0])],
                  repr(chunks[1:2]))
        finally:
            stop(proc)
            sock.close()
        us = [1500, 1599, 988, 1500] + [1500] * 10
        receiver_features = {"SUMD": "SUMD", "SUMH": "SUMH", "JETIEXBUS": "Jeti_EX_Bus"}
        for name, frame, extra in (("SBUS", sbus_frame([992, 1150, 172, 992] + [992] * 12), []),
                                   ("IBUS", ibus_frame(us), ["serialrx_halfduplex = ON"]),
                                   ("SUMD", sumd_frame(us), []), ("SUMH", sumh_frame(us), []),
                                   ("SPEK2048", spektrum_frame(us), []),
                                   ("XB-B", xbus_frame(us), []),
                                   ("FPORT", fport_frame([992, 1150, 172, 992] + [992] * 12), []),
                                   ("GHST", ghst_frames(us), []), ("JETIEXBUS", jeti_frame(us), []),
                                   ("SRXL2", srxl2_frame(us), [])):
            if name in receiver_features and not built(receiver_features[name]):
                continue
            store = os.path.join(work, name.lower() + ".bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, f"set serialrx_provider = {name}")
                check(f"receiver protocol set to {name}", f"serialrx_provider set to {name}" in text, text[-120:])
                text = cli(sock, "set rx_uart = UART3")
                check(f"{name} port assigned", "rx_uart set to UART3" in text, text[-120:])
                for line in extra:
                    text = cli(sock, f"set {line}")
                    check(f"{name} receiver {line}", line.replace(" = ", " set to ") in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store)
            sender = SerialReceiver(frame)
            sender.start()
            try:
                time.sleep(2.5)
                passed, values = until(lambda: rc_values(sock),
                                       lambda v: len(v) == 4 and abs(v[0] - 1500) <= 2 and abs(v[1] - 1599) <= 2
                                       and abs(v[2] - 1500) <= 2 and v[3] <= 1000)
                check(f"{name} channels reach the MSP RC reply", passed, repr(values))
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "status")
                flags = text.split("Arming disable flags:")[-1]
                check(f"{name} link clears the signal loss",
                      "Arming disable flags:" in text and "RXLOSS" not in flags, flags.strip()[:80])
            finally:
                sender.stop.set()
                stop(proc)
                sock.close()
        store = os.path.join(work, "crsfmsp.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "set rx_uart = UART3")
            check("CRSF receiver port assigned for MSP", "rx_uart set to UART3" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        receiver = Receiver()
        receiver.start()
        try:
            time.sleep(3.0)
            until(lambda: len(receiver.frames), lambda n: n > 0)
            receiver.outbox.append(crsf_msp_request(bytes([0x30, 0, 1])))
            until(lambda: len(receiver.msp_replies), lambda n: n >= 1, wait=5.0)
            time.sleep(0.5)
            replies = list(receiver.msp_replies)
            reply = msp_tunnel_reply([f[5:-1] for f in replies])
            check("MSP over CRSF answers the API version to the request's origin",
                  len(replies) == 1 and replies[0][3:5] == bytes([0xEA, 0xC8]) and reply is not None
                  and reply[0] == 1 and reply[1] == 3 and reply[2][:2] == bytes([0, 1]) and reply[3], repr(replies))
            receiver.msp_replies.clear()
            receiver.outbox.append(crsf_msp_request(bytes([0x31, 0, 52])))
            until(lambda: len(receiver.msp_replies), lambda n: n >= 6, wait=5.0)
            time.sleep(0.5)
            replies = list(receiver.msp_replies)
            reply = msp_tunnel_reply([f[5:-1] for f in replies])
            serial = msp(sock, 52)
            check("MSP over CRSF sends the 300-byte adjustment ranges in six numbered chunks as serial MSP does",
                  len(replies) == 6 and reply is not None and reply[0] == 52 and reply[1] == 300
                  and reply[2] == serial and reply[3], repr(replies[:2]))
            receiver.msp_replies.clear()
            receiver.outbox.append(crsf_msp_request(bytes([0x32, 0, 245])))
            until(lambda: len(receiver.msp_replies), lambda n: n >= 1, wait=5.0)
            time.sleep(0.5)
            replies = list(receiver.msp_replies)
            reply = msp_tunnel_reply([f[5:-1] for f in replies])
            motors = msp(sock, 104)
            check("passthrough request over CRSF is refused and MSP goes on",
                  len(replies) == 1 and reply is not None and reply[0] == 245 and reply[1] == 1
                  and reply[2] == b"\x00" and motors is not None and len(motors) == 16, repr((replies, motors)))
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "tasks", wait=1.5)
            rate = re.search(r"TELEMETRY\)\s+(\d+)", text)
            check("telemetry task runs at 500 Hz with a CRSF receiver",
                  rate is not None and 400 <= int(rate.group(1)) <= 600, repr(rate and rate.group(0)))
        finally:
            receiver.stop.set()
            stop(proc)
            sock.close()
        store = os.path.join(work, "runcam.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "set rcdevice_uart = UART4")
            check("RunCam port assigned", "rcdevice_uart set to UART4" in text, text[-120:])
            text = cli(sock, "set rx_uart = UART3")
            check("receiver port assigned for the camera switch", "rx_uart set to UART3" in text, text[-120:])
            cli(sock, "aux 0 32 0 1700 2100 0 0")
            text = cli(sock, "aux")
            check("camera control 1 on AUX1", "aux 0 32 0 1700 2100 0 0" in text, text[-200:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        camera = Camera()
        camera.start()
        proc, sock = start(image, store)
        receiver = Receiver()
        receiver.start()
        try:
            time.sleep(3.0)
            info = bytes([0xCC, 0x00, crc8_dvb_s2(bytes([0xCC, 0x00]))])
            check("RunCam device asks the camera for its device information", camera.received.startswith(info),
                  repr(camera.received[:20]))
            receiver.channels[4] = 1811
            time.sleep(0.6)
            press = bytes([0xCC, 0x01, 0x00])
            check("camera control 1 presses the camera's WiFi button once",
                  camera.received.count(press + bytes([crc8_dvb_s2(press)])) == 1, repr(camera.received[:40]))
        finally:
            receiver.stop.set()
            camera.stop.set()
            stop(proc)
            sock.close()
        if built("Jeti_EX_Bus"):
            store = os.path.join(work, "jetitlm.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "set serialrx_provider = JETIEXBUS")
                check("receiver protocol set to EX Bus for its telemetry", "serialrx_provider set to JETIEXBUS" in text,
                      text[-120:])
                text = cli(sock, "set rx_uart = UART3")
                check("EX Bus telemetry port assigned", "rx_uart set to UART3" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store)
            sender = SerialReceiver([jeti_frame(us), jeti_request(7)])
            sender.start()
            try:
                time.sleep(4.0)
                passed, answers = until(lambda: jeti_answers(sender.received), lambda a: len(a) >= 10)
                check("EX Bus telemetry answers the receiver's requests with checked frames", passed,
                      repr(sender.received[:40]))
                check("EX Bus telemetry answers echo the packet id and carry the EX telemetry header",
                      bool(answers) and all(a[3] == 7 and a[4] == 0x3A and a[6] == 0x9F
                                            and a[8:10] == bytes([0x1E, 0xA4]) for a in answers), repr(answers[:2]))
            finally:
                sender.stop.set()
                stop(proc)
                sock.close()
        store = os.path.join(work, "mspdp.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            plain_version = msp(sock, 3)
            plain_osd = msp(sock, 84)
            check("version reply has its text and the OSD reply every item on a port without the display",
                  plain_version is not None and len(plain_version) > 3 and plain_osd is not None
                  and len(plain_osd) > 8 and plain_osd[7] > 80, repr((plain_version, plain_osd and plain_osd[:8])))
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "set osd_displayport_device = MSP")
            check("OSD display device set to MSP", "osd_displayport_device set to MSP" in text, text[-120:])
            text = cli(sock, "set osd_uart = UART1")
            check("OSD display port on UART1", "osd_uart set to UART1" in text, text[-120:])
            cli(sock, "set craft_name = ADAHOST")
            text = cli(sock, "set osd_craft_name_pos = 2122")
            check("craft name element placed for the MSP display", "osd_craft_name_pos set to 2122" in text,
                  text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            data = read_all(sock, 7.0)
            pushes = msp_pushes(data, 182)
            subs = sorted({p[0] for p in pushes if p})
            check("MSP display port pushes the heartbeat, clear, string and draw subcommands on UART1",
                  {0, 2, 3, 4} <= set(subs), repr(subs))
            check("MSP display port writes the craft name",
                  any(p[0] == 3 and b"ADAHOST" in p[4:] for p in pushes), repr(pushes[-6:]))
            sock.sendall(b"$M<" + bytes([0, 1, 1]))
            api = msp_pushes(read_all(sock, 0.5), 1)
            check("UART1 still answers MSP beside the display port", len(api) == 1 and len(api[0]) == 3,
                  repr(api))
            sock.sendall(b"$M<" + bytes([0, 3, 3]))
            version = msp_pushes(read_all(sock, 0.5), 3)
            check("version reply on the display's port is its three bytes",
                  len(version) == 1 and plain_version is not None and version[0] == plain_version[:3],
                  repr((version, plain_version)))
            sock.sendall(b"$M<" + bytes([0, 84, 84]))
            osd = msp_pushes(read_all(sock, 0.5), 84)
            check("OSD reply on the display's port has eighty items and no RSSI dBm alarm",
                  len(osd) == 1 and plain_osd is not None and osd[0][7] == 80
                  and len(osd[0]) == len(plain_osd) - 2 * (plain_osd[7] - 80) - 2,
                  repr((len(osd), osd and osd[0][:10], plain_osd and len(plain_osd))))
        finally:
            stop(proc)
            sock.close()
        store = os.path.join(work, "mspdp4.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ("osd_displayport_device = MSP", "osd_uart = UART4", "osd_craft_name_pos = 2122"):
                text = cli(sock, "set " + line)
                check(f"display port on UART4 {line}", line.replace(" = ", " set to ") in text, text[-120:])
            cli(sock, "set craft_name = ADAHOST")
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        uart4 = None
        try:
            uart4 = socket.create_connection(("127.0.0.1", GPS_PORT), timeout=1)
            uart4.settimeout(0.3)
            data = read_all(uart4, 7.0)
            pushes = msp_pushes(data, 182)
            subs = sorted({p[0] for p in pushes if p})
            check("MSP display port on UART4 pushes the heartbeat, clear, string and draw subcommands",
                  {0, 2, 3, 4} <= set(subs), repr(subs))
            check("MSP display port on UART4 writes the craft name",
                  any(p[0] == 3 and b"ADAHOST" in p[4:] for p in pushes), repr(pushes[-6:]))
            uart4.sendall(b"$M<" + bytes([0, 1, 1]))
            api = msp_pushes(read_all(uart4, 0.5), 1)
            check("UART4 answers MSP on the port the display port implies", len(api) == 1 and len(api[0]) == 3,
                  repr(api))
        finally:
            stop(proc)
            sock.close()
            if uart4 is not None:
                uart4.close()
        store = os.path.join(work, "uart1rx.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "set msp_2_uart = NONE")
            check("MSP slot taken off UART1 for the receiver", "msp_2_uart set to NONE" in text, text[-120:])
            text = cli(sock, "set rx_uart = UART1")
            check("CRSF receiver on UART1", "rx_uart set to UART1" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        stop_feed = threading.Event()

        def feed_uart1():
            while not stop_feed.is_set():
                try:
                    sock.sendall(crsf_frame([992, 1150, 172, 992] + [992] * 12))
                except OSError:
                    break
                time.sleep(0.02)
        feeder = threading.Thread(target=feed_uart1, daemon=True)
        feeder.start()
        vcp = None
        try:
            time.sleep(3.0)
            vcp = socket.create_connection(("127.0.0.1", VCP_PORT), timeout=1)
            vcp.settimeout(0.3)
            time.sleep(0.5)
            passed, values = until(lambda: rc_values(vcp),
                                   lambda v: len(v) == 4 and abs(v[0] - 1500) <= 2 and abs(v[1] - 1599) <= 2)
            check("receiver on UART1 keeps its bytes from the MSP framing", passed, repr(values))
        finally:
            stop_feed.set()
            stop(proc)
            sock.close()
            if vcp is not None:
                vcp.close()
        if built("Rangefinder"):
            store = os.path.join(work, "lidar.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "set rangefinder_hardware = TFMINI")
                check("rangefinder set to a TFmini", "rangefinder_hardware set to TFMINI" in text, text[-120:])
                text = cli(sock, "set rangefinder_uart = UART4")
                check("rangefinder port assigned", "rangefinder_uart set to UART4" in text, text[-120:])
                text = cli(sock, "feature RANGEFINDER")
                check("rangefinder feature on", "Enabled" in text, text[-120:])
                for line in ("blackbox_device = SERIAL", "blackbox_uart = UART6", "blackbox_mode = ALWAYS",
                             "debug_mode = BLACKBOX_OUTPUT"):
                    text = cli(sock, "set " + line)
                    check(f"rangefinder flight log {line}", line.replace(" = ", " set to ") in text, text[-120:])
                for line in ("osd_displayport_device = MAX7456", "vcd_video_system = PAL", "osd_lidar_dist_pos = 2177"):
                    text = cli(sock, "set " + line)
                    check(f"rangefinder OSD {line}", line.replace(" = ", " set to ") in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            lidar = Lidar()
            lidar.start()
            proc, sock = start(image, store)
            log = None
            deadline = time.time() + 5
            while log is None and time.time() < deadline:
                try:
                    log = socket.create_connection(("127.0.0.1", LOG_PORT), timeout=1)
                    log.settimeout(0.3)
                except OSError:
                    time.sleep(0.01)
            try:
                data = read_all(log, 3.0) if log is not None else b""
                fields = next((line for line in data.split(b"\n") if line.startswith(b"H Field I name:")), b"")
                check("flight log lists the rangefinder's surfaceRaw field", b",surfaceRaw," in fields + b",",
                      repr(fields[-80:]))
                values = debug_values(sock)
                check("flight log output's debug values give its peak rate and the port's free bytes",
                      len(values) == 8 and values[1] > 0 and values[3] > 0, repr(values))
                status = msp(sock, 101)
                check("MSP status names the rangefinder", status is not None and len(status) > 5
                      and (status[4] | status[5] << 8) & 0x10 != 0, repr(status))
                sonar = msp(sock, 58)
                altitude = int.from_bytes(sonar[:4], "little", signed=True) if sonar and len(sonar) >= 4 else None
                check("MSP sonar altitude reads the lidar's 150 cm", altitude is not None and abs(altitude - 150) <= 2,
                      repr(altitude))
                time.sleep(4.5)
                try:
                    with open(store + ".osd.txt") as f:
                        rows = f.read().splitlines()
                except OSError:
                    rows = []
                check("OSD lidar element draws the 150 cm", len(rows) > 4 and "RF:150" in rows[4],
                      repr(rows[4] if len(rows) > 4 else rows))
            finally:
                lidar.stop.set()
                stop(proc)
                sock.close()
                if log is not None:
                    log.close()
            store = os.path.join(work, "tofsense.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "set rangefinder_hardware = NOOPLOOP_F2")
                check("rangefinder set to a TOFSense F2", "rangefinder_hardware set to NOOPLOOP_F2" in text,
                      text[-120:])
                text = cli(sock, "set rangefinder_uart = UART4")
                check("TOFSense port assigned", "rangefinder_uart set to UART4" in text, text[-120:])
                text = cli(sock, "feature RANGEFINDER")
                check("rangefinder feature on for the TOFSense", "Enabled" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            tof = Lidar(tofsense_frame(1234))
            tof.start()
            proc, sock = start(image, store)
            try:
                time.sleep(3.0)
                sonar = msp(sock, 58)
                altitude = int.from_bytes(sonar[:4], "little", signed=True) if sonar and len(sonar) >= 4 else None
                check("MSP sonar altitude reads the TOFSense's 123 cm",
                      altitude is not None and abs(altitude - 123) <= 1, repr(altitude))
            finally:
                tof.stop.set()
                stop(proc)
                sock.close()
            # A UP-T1 module on UART4 for both readings: its startup text, then frames at 150 cm with flow integrals,
            # so both sensor flags show and the sonar altitude follows the laser distance.
            store = os.path.join(work, "upt1.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                for line in ("set rangefinder_hardware = UPT1", "set rangefinder_uart = UART4",
                             "set opticalflow_hardware = UPT1", "set opticalflow_uart = UART4"):
                    text = cli(sock, line)
                    check(f"UP-T1 {line[4:]}", line[4:].replace(" = ", " set to ") in text, text[-120:])
                text = cli(sock, "feature RANGEFINDER")
                check("rangefinder feature on for the UP-T1", "Enabled" in text, text[-120:])
                text = cli(sock, "feature OPTICALFLOW")
                check("optical flow feature on for the UP-T1", "Enabled" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            module = Lidar(upt1_frame(1500), prefix=b"UPIXELS UP-T1 READY.\r\n")
            module.start()
            proc, sock = start(image, store)
            try:
                time.sleep(3.0)
                status = msp(sock, 101)
                check("MSP status shows the UP-T1 rangefinder and optical flow", status is not None and len(status) > 5
                      and (status[4] | status[5] << 8) & 0x50 == 0x50, repr(status))
                sonar = msp(sock, 58)
                altitude = int.from_bytes(sonar[:4], "little", signed=True) if sonar and len(sonar) >= 4 else None
                check("MSP sonar altitude reads the UP-T1's 150 cm", altitude is not None and abs(altitude - 150) <= 1,
                      repr(altitude))
            finally:
                module.stop.set()
                stop(proc)
                sock.close()
        store = os.path.join(work, "fporttlm.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "set serialrx_provider = FPORT")
            check("receiver protocol set to FPORT for its telemetry", "serialrx_provider set to FPORT" in text,
                  text[-120:])
            text = cli(sock, "set rx_uart = UART3")
            check("FPORT telemetry port assigned", "rx_uart set to UART3" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        sender = SerialReceiver([fport_frame([992, 1150, 172, 992] + [992] * 12), fport_telemetry_request()])
        sender.start()
        try:
            time.sleep(2.0)
            for _ in range(5):
                sender.outbox.append(fport_telemetry_request(0x30, bytes([0x30, 0x00, 0x01, 0x00, 0x00, 0x00])))
                answered, _ = until(lambda: fport_replies(sender.received),
                                    lambda found: any(r[0] == 0x32 for r in found), wait=2.0)
                if answered:
                    break
            time.sleep(0.5)
            replies = fport_replies(sender.received)
            data = [r for r in replies if r[0] == 0x10]
            check("FPORT telemetry answers the requests with checked SmartPort replies", len(data) >= 10,
                  repr(sender.received[:40]))
            check("FPORT telemetry replies carry the battery voltage among their values",
                  any(r[1] == 0x0210 for r in data), repr(sorted({r[1] for r in data})))
            chunks = [r[1].to_bytes(2, "little") + r[2].to_bytes(4, "little") for r in replies if r[0] == 0x32]
            check("FPORT answers an MSP request with server frames", len(chunks) >= 2, repr(chunks[:3]))
            check("FPORT MSP reply opens with its status, size, command and the API version",
                  chunks[-2:-1] == [bytes([0x30, 3, 1, 0, 1, 49])], repr(chunks[-2:-1]))
            check("FPORT MSP reply pads its last chunk with zeros", chunks[-1:] == [bytes([0x21, 0, 0, 0, 0, 0])],
                  repr(chunks[-1:]))
        finally:
            sender.stop.set()
            stop(proc)
            sock.close()
        store = os.path.join(work, "srxltlm.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "feature TELEMETRY")
            check("telemetry feature on for SRXL", "Enabled" in text, text[-120:])
            text = cli(sock, "set serialrx_provider = SRXL")
            check("receiver protocol set to SRXL", "serialrx_provider set to SRXL" in text, text[-120:])
            text = cli(sock, "set rx_uart = UART3")
            check("SRXL receiver port assigned", "rx_uart set to UART3" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        sender = SerialReceiver(spektrum_frame(us))
        sender.start()
        try:
            time.sleep(4.0)
            frames = srxl_frames(sender.received)
            kinds = sorted({f[0] for f in frames})
            check("SRXL telemetry answers the receiver's frames with checked frames", len(frames) >= 10,
                  repr(sender.received[:40]))
            check("SRXL telemetry sends the link quality and the RPM frames", 0x7F in kinds and 0x7E in kinds,
                  repr(kinds))
            if built("Menus"):
                gesture = spektrum_frame([1500, 1950, 1500, 1000] + [1500] * 10)
                for frame in (gesture, spektrum_frame(us), gesture, spektrum_frame(us)):
                    sender.frames = [frame]
                    time.sleep(0.4)
                mark = len(sender.received)
                time.sleep(2.0)
                lines = [f[3:16].decode("ascii", "replace") for f in srxl_frames(sender.received[mark:])
                         if f[0] == 0x0C]
                check("stick gesture opens the menu on the SRXL display, whose text frames carry the title",
                      any("MAIN" in line or "QUICK" in line for line in lines), repr(lines[:9]))
        finally:
            sender.stop.set()
            stop(proc)
            sock.close()
        store = os.path.join(work, "ghsttlm.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "feature TELEMETRY")
            check("telemetry feature on for Ghost", "Enabled" in text, text[-120:])
            text = cli(sock, "set serialrx_provider = GHST")
            check("receiver protocol set to GHST for its telemetry", "serialrx_provider set to GHST" in text,
                  text[-120:])
            text = cli(sock, "set rx_uart = UART3")
            check("Ghost telemetry port assigned", "rx_uart set to UART3" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        sender = SerialReceiver(ghst_frames(us))
        sender.start()
        try:
            time.sleep(4.0)
            frames = ghst_replies(sender.received)
            kinds = sorted({k for k, _ in frames})
            check("Ghost telemetry answers in the receiver's quiet window with checked frames", len(frames) >= 10,
                  repr(sender.received[:60]))
            check("Ghost telemetry sends the battery pack and the barometer frames",
                  kinds == ([0x23, 0x27] if contains("Barometer") else [0x23]), repr(kinds))
            chunks = ghst_msp_exchange(sender, bytes([0x30, 0, 1]), 2, 5.0)
            reply = msp_tunnel_reply(chunks)
            check("MSP over Ghost answers the API version in a full chunk and an empty last one",
                  len(chunks) == 2 and chunks[1][1:] == bytes(5) and reply is not None and reply[0] == 1
                  and reply[1] == 3 and reply[2][:2] == bytes([0, 1]) and reply[3], repr(chunks))
            chunks = ghst_msp_exchange(sender, bytes([0x31, 0, 52]), 61, 8.0)
            reply = msp_tunnel_reply(chunks)
            serial = msp(sock, 52)
            check("MSP over Ghost sends the 300-byte adjustment ranges in six-byte chunks as serial MSP does",
                  len(chunks) == 61 and reply is not None and reply[0] == 52 and reply[1] == 300
                  and reply[2] == serial and reply[3], repr((len(chunks), chunks[:3])))
        finally:
            sender.stop.set()
            stop(proc)
            sock.close()

    @staticmethod
    def displays(image, work):
        def screen_row(store, row):
            try:
                with open(store + ".osd.txt") as f:
                    rows = f.read().splitlines()
            except OSError:
                rows = []
            return rows[row] if len(rows) > row else repr(rows)

        def screen_wait(store, text):
            deadline = time.time() + 15
            while time.time() < deadline:
                if screen_row(store, 4)[1:1 + len(text)] == text:
                    return True
                time.sleep(0.1)
            return False

        for name, port in (("customtext.bin", "UART4"), ("customtext1.bin", "UART1")):
            store = os.path.join(work, name)
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                for line in (("msp_2_uart = NONE",) if port == "UART1" else ()) + (
                        "osd_custom_text_uart = " + port, "osd_displayport_device = MAX7456",
                        "vcd_video_system = PAL", "osd_custom_serial_text_pos = 2177"):
                    text = cli(sock, "set " + line)
                    check(f"custom text {line}", line.replace(" = ", " set to ") in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store)
            line = sock
            vcp = None
            try:
                if port == "UART4":
                    deadline = time.time() + 5
                    while line is sock and time.time() < deadline:
                        try:
                            line = socket.create_connection(("127.0.0.1", GPS_PORT), timeout=1)
                        except OSError:
                            time.sleep(0.05)
                check("custom text element shows dashes before a message", screen_wait(store, "---"),
                      repr(screen_row(store, 4)))
                if port == "UART4":
                    line.sendall(b"HELLO ADA\r\n")
                    check("custom text element shows the message without its carriage return",
                          screen_wait(store, "HELLO ADA   "), repr(screen_row(store, 4)))
                    line.sendall(b"SPLIT ")
                    time.sleep(0.3)
                    line.sendall(b"MESSAGE\n")
                    check("custom text element joins a message sent in two parts",
                          screen_wait(store, "SPLIT MESSAGE   "), repr(screen_row(store, 4)))
                    line.sendall(b"\n")
                    check("an empty custom text message clears the text", screen_wait(store, "---       "),
                          repr(screen_row(store, 4)))
                else:
                    line.sendall(b"ON UART1\n")
                    check("custom text on UART1 reaches the OSD", screen_wait(store, "ON UART1   "),
                          repr(screen_row(store, 4)))
                    check("custom text on UART1 keeps MSP off UART1", msp(sock, 1) is None)
                    vcp = socket.create_connection(("127.0.0.1", VCP_PORT), timeout=1)
                    vcp.settimeout(0.3)
                    time.sleep(0.5)
                    api = msp(vcp, 1)
                    check("MSP answers on the USB port beside the custom text", api is not None and len(api) == 3,
                          repr(api))
            finally:
                stop(proc)
                sock.close()
                if line is not sock:
                    line.close()
                if vcp is not None:
                    vcp.close()
        if built("Gimbal"):
            store = os.path.join(work, "gimbal.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "set gimbal_uart = UART4")
                check("gimbal port assigned", "gimbal_uart set to UART4" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store)
            line = None
            try:
                deadline = time.time() + 5
                while line is None and time.time() < deadline:
                    try:
                        line = socket.create_connection(("127.0.0.1", GPS_PORT), timeout=1)
                        line.settimeout(0.02)
                    except OSError:
                        time.sleep(0.05)
                time.sleep(3.0)
                read_all(line, 0.2)
                frames = gimbal_frames(read_all(line, 1.0))
                check("gimbal gets a checked command frame about every 10 ms without a head tracker",
                      80 <= len(frames) <= 120, repr(len(frames)))
                check("gimbal frames without a head tracker hold no roll or yaw, mode 0 and sensitivity 15",
                      len(frames) > 0 and all(f[0] == 0 and f[1] == 15 and f[2] == 0 and f[4] == 0 for f in frames),
                      repr(frames[:2]))
                line.sendall(gimbal_frame(900, 0, 0))
                reply = gimbal_frames(read_all(line, 0.1))
                check("a head tracker frame goes on to the gimbal at once with its roll of 900 scaled to 500",
                      len(reply) == 1 and reply[0][2] == 500 and reply[0][4] == 0, repr(reply))
                line.sendall(b"AB" + bytes([0xA5, 0x41]))
                echo = read_all(line, 0.1)
                check("bytes outside a frame pass through to the gimbal, a lone opcode byte as itself",
                      echo == b"AB" + bytes([0xA5, 0x41]), repr(echo[:12]))
            finally:
                stop(proc)
                sock.close()
                if line is not None:
                    line.close()
        if built("Menus"):
            store = os.path.join(work, "crsfmenu.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "set rx_uart = UART3")
                check("CRSF receiver port assigned for the menu", "rx_uart set to UART3" in text, text[-120:])
                text = cli(sock, "feature TELEMETRY")
                check("telemetry feature on for the CRSF menu", "Enabled" in text, text[-120:])
                for line in ("osd_displayport_device = MAX7456", "vcd_video_system = PAL"):
                    text = cli(sock, "set " + line)
                    check(f"CRSF menu beside the OSD {line}", line.replace(" = ", " set to ") in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store)
            receiver = Receiver()
            receiver.start()
            try:
                time.sleep(3.0)
                receiver.outbox.append(crsf_display_command(3, rows=9, cols=32))
                time.sleep(2.0)
                screens = crsf_display_screens(list(receiver.display_frames))
                rows = [screens[-1][r:r + 32] for r in range(0, len(screens[-1]), 32)] if screens else []
                check("a CRSF display open draws the start menu, the quick menu, on the transmitter's screen",
                      any("-- QUICK --" in r for r in rows) and any("VTX" in r for r in rows), repr(rows[:4]))
                mark = len(receiver.display_frames)
                receiver.outbox.append(crsf_display_command(4))
                time.sleep(1.0)
                kinds = [f[5] for f in receiver.display_frames[mark:]]
                check("a CRSF display close leaves the menu and clears the transmitter's screen", 0x02 in kinds,
                      repr(kinds[:10]))
                receiver.outbox.append(crsf_display_command(3, rows=9, cols=32))
                time.sleep(1.0)
                receiver.set(992, 1811, 992, 172)
                time.sleep(0.3)
                receiver.set(992, 992, 172, 992)
                time.sleep(1.5)
                screen = "".join(screen_row(store, r) for r in range(16))
                check("the stick gesture moves the open menu from the transmitter to the OSD", "-- QUICK --" in screen,
                      repr(screen[:120]))
                receiver.outbox.append(crsf_display_command(4))
                time.sleep(1.5)
                screen = "".join(screen_row(store, r) for r in range(16))
                check("a CRSF display close after the menu moved to the OSD frees the OSD", "-- QUICK --" not in screen,
                      repr(screen_row(store, 1)))
            finally:
                receiver.stop.set()
                stop(proc)
                sock.close()
        store = os.path.join(work, "tuning.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ("p_roll = 47", "i_roll = 83", "d_roll = 31", "d_max_roll = 42", "f_roll = 125",
                         "profile_name = SNAPPY", "rateprofile_name = FREESTYL", "osd_displayport_device = MAX7456",
                         "vcd_video_system = PAL", "osd_pid_roll_pos = 2177", "osd_pid_profile_name_pos = 2209",
                         "osd_rate_profile_name_pos = 2241"):
                text = cli(sock, "set " + line)
                check(f"tuning elements {line}", line.replace(" = ", " set to ") in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            check("OSD roll PID element shows the profile's gains", screen_wait(store, "ROL  47  83  31  42 125"),
                  repr(screen_row(store, 4)))
            check("OSD profile name elements show the PID and rate profile names",
                  screen_row(store, 5)[1:7] == "SNAPPY" and screen_row(store, 6)[1:9] == "FREESTYL",
                  repr((screen_row(store, 5), screen_row(store, 6))))
        finally:
            stop(proc)
            sock.close()
        store = os.path.join(work, "watthours.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "feature ESC_SENSOR")
            check("watt hours from the ESC sensor feature", "Enabled" in text, text[-120:])
            for line in ("esc_sensor_uart = UART6", "battery_meter = ESC", "current_meter = ESC",
                         "osd_displayport_device = MAX7456", "vcd_video_system = PAL", "osd_wh_drawn_pos = 2177"):
                text = cli(sock, "set " + line)
                check(f"watt hours {line}", line.replace(" = ", " set to ") in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        esc = ESC(growing=True)
        proc, sock = start(image, store)
        esc.start()
        try:
            def milliwatt_hours():
                row = screen_row(store, 4)
                whole = re.search(r"(\d+)\.(\d\d)WH", row)
                milli = re.search(r"(\d+)MWH", row)
                return (int(whole.group(1)) * 1000 + int(whole.group(2)) * 10 if whole
                        else int(milli.group(1)) if milli else 0)
            deadline = time.time() + 20
            first = 0
            while first == 0 and time.time() < deadline:
                time.sleep(0.5)
                first = milliwatt_hours()
            grew, second = until(milliwatt_hours, lambda w: w > first, wait=10.0)
            check("OSD watt hours element counts the energy of the charge the ESCs report", 0 < first and grew,
                  repr((first, second, screen_row(store, 4))))
        finally:
            esc.stop.set()
            stop(proc)
            sock.close()
        # Battery continue on the warnings line, with a four cell battery from ESC telemetry below full and charge
        # drawn: a warning of a battery not full while the setting is off, battery continue once it is on with a
        # stored capacity.
        store = os.path.join(work, "battcont.bin")
        for lines, expected, what in (
                (("feature ESC_SENSOR", "set esc_sensor_uart = UART6", "set battery_meter = ESC",
                  "set current_meter = ESC", "set osd_displayport_device = MAX7456", "set vcd_video_system = PAL",
                  "set osd_warnings_pos = 2177", "set force_battery_cell_count = 4"), "BATT < FULL", "off"),
                (("set battery_continue = ON", "set stats_mah_used = 500"), "BATTERY CONT", "on with a stored capacity")):
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                for line in lines:
                    cli(sock, line)
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            esc = ESC()
            proc, sock = start(image, store)
            esc.start()
            try:
                def drawn_mah():
                    analog = msp(sock, 110)
                    return analog[1] | analog[2] << 8 if analog and len(analog) >= 3 else 0
                drawn, mah = until(drawn_mah, lambda m: m > 0, wait=30.0)
                shown, row = until(lambda: screen_row(store, 4), lambda r: expected in r, wait=20.0)
                check(f"warnings line with battery continue {what} reads {expected} once charge is drawn",
                      drawn and shown, repr((mah, row)))
            finally:
                esc.stop.set()
                stop(proc)
                sock.close()
        # Battery continue from the setup popup: with the MSP receiver and the main menu at the stick gesture, the
        # popup offers the stored capacity, and its restore line adds it to the drawn charge and clears it.
        if built("Menus"):
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                replies = [cli(sock, line) for line in ("feature RX_MSP", "set osd_use_quick_menu = OFF")]
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            esc = ESC()
            proc, sock = start(image, store)
            esc.start()
            try:
                def restore_sticks(channels, seconds):
                    deadline = time.time() + seconds
                    while time.time() < deadline:
                        sock.sendall(msp_frame(200, struct.pack("<8H", *channels)))
                        time.sleep(0.02)
                    read_all(sock, 0.3)

                def restore_screen():
                    try:
                        with open(store + ".osd.txt") as f:
                            return f.read()
                    except OSError:
                        return ""
                rest = [1500, 1500, 1000, 1500, 1000, 1000, 1500, 1500]
                drawn, before = until(drawn_mah, lambda m: m > 0, wait=10.0)
                # The accelerometer calibrated, so the popup opens on its restore line.
                msp(sock, 205)
                time.sleep(3.0)
                continued, warning = until(lambda: screen_row(store, 4), lambda r: "BATTERY CONT" in r, wait=10.0)
                restore_sticks(rest, 1.0)
                restore_sticks([1500, 2000, 1500, 1000, 1000, 1000, 1500, 1500], 0.4)
                popup = ""
                for _ in range(20):
                    restore_sticks(rest, 0.1)
                    popup = restore_screen()
                    if "RESTORE" in popup:
                        break
                restored, after = False, before
                for _ in range(10):
                    restore_sticks([2000, 1500, 1000, 1500, 1000, 1000, 1500, 1500], 0.2)
                    restored, after = until(drawn_mah, lambda m: m >= before + 500, wait=0.5)
                    if restored:
                        break
                restore_sticks(rest, 0.3)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                stored = cli(sock, "get stats_mah_used")
                check("battery continue popup checks have the MSP receiver and the main menu at the gesture",
                      "Enabled RX_MSP" in replies[0] and "osd_use_quick_menu set to OFF" in replies[1], repr(replies))
                check("setup popup offers the stored capacity with its cursor on it once battery continue applies",
                      continued and ">RESTORE   500 MAH" in popup, repr((warning, popup)))
                check("popup restore adds the stored capacity to the drawn charge and clears the stored capacity",
                      drawn and restored and after - before < 520 and "stats_mah_used = 0" in stored,
                      repr((before, after, stored[-60:])))
            finally:
                esc.stop.set()
                stop(proc)
                sock.close()
        if built("SD_Card"):
            card = os.path.join(work, "logstatus.img")
            fat16_image(card, 40960)
            store = os.path.join(work, "logstatus.bin")
            proc, sock = start(image, store, {"ADAFLIGHT_SD_IMAGE": card})
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                for line in ("blackbox_device = SDCARD", "blackbox_mode = ALWAYS", "osd_displayport_device = MAX7456",
                             "vcd_video_system = PAL", "osd_log_status_pos = 2177"):
                    text = cli(sock, "set " + line)
                    check(f"log status {line}", line.replace(" = ", " set to ") in text, text[-120:])
                text = cli(sock, "aux 0 26 0 900 2100 0 0")
                check("flight log box on AUX1", "aux 0 26 0 900 2100 0 0" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store, {"ADAFLIGHT_SD_IMAGE": card})
            try:
                passed, row = until(lambda: screen_row(store, 4), lambda r: r[2:4] == "1 ", wait=30.0)
                check("OSD log status element shows the SD card's log number", passed, repr(row))
            finally:
                stop(proc)
                sock.close()
        store = os.path.join(work, "auxvalue.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ("rx_uart = UART3", "osd_displayport_device = MAX7456", "vcd_video_system = PAL",
                         "osd_aux_pos = 2177"):
                text = cli(sock, "set " + line)
                check(f"aux value {line}", line.replace(" = ", " set to ") in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        receiver = Receiver()
        receiver.channels[4] = 1811
        receiver.start()
        try:
            check("OSD aux value element shows AUX1 at full deflection scaled to 200", screen_wait(store, "A200 "),
                  repr(screen_row(store, 4)))
        finally:
            receiver.stop.set()
            stop(proc)
            sock.close()
        store = os.path.join(work, "flightstate.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ("stats_total_flights = 7", "osd_displayport_device = MAX7456", "vcd_video_system = PAL",
                         "osd_ready_mode_pos = 2177", "osd_total_flights_pos = 2209", "osd_flymode_pos = 2241"):
                text = cli(sock, "set " + line)
                check(f"flight state elements {line}", line.replace(" = ", " set to ") in text, text[-120:])
            for line in ("aux 0 47 0 900 2100 0 0", "aux 1 53 0 900 2100 0 0"):
                text = cli(sock, line)
                check(f"flight state box range {line}", line in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            check("OSD ready mode element shows READY with its box active and the craft disarmed",
                  screen_wait(store, "READY "), repr(screen_row(store, 4)))
            check("OSD total flights element shows the stored count", screen_row(store, 5)[1:4] == "#7 ",
                  repr(screen_row(store, 5)))
            check("OSD flight mode element shows ATRN with the acro trainer box active",
                  screen_row(store, 6)[1:6] == "ATRN ", repr(screen_row(store, 6)))
        finally:
            stop(proc)
            sock.close()
        store = os.path.join(work, "vtxelement.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ("vtx_uart = UART6", "vtx_type = SMARTAUDIO", "vtx_band = 1", "vtx_channel = 1", "vtx_power = 1",
                         "osd_displayport_device = MAX7456", "vcd_video_system = PAL", "osd_vtx_channel_pos = 2177",
                         "osd_tim_1_pos = 2209"):
                text = cli(sock, "set " + line)
                check(f"transmitter element {line}", line.replace(" = ", " set to ") in text, text[-120:])
            for line in ("vtxtable bands 1", "vtxtable channels 8",
                         "vtxtable band 1 BOSCAM_A A FACTORY 5865 5845 5825 5805 5785 5765 5745 5725",
                         "vtxtable powerlevels 2", "vtxtable powervalues 0 1", "vtxtable powerlabels 25 200"):
                cli(sock, line)
            text = cli(sock, "vtxtable")
            check("transmitter element's table stored", "vtxtable band 1 BOSCAM_A A FACTORY 5865" in text, text[-200:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        vtx = SmartAudio()
        proc, sock = start(image, store)
        vtx.start()
        try:
            check("OSD transmitter element shows the SmartAudio device's band, channel and power label",
                  screen_wait(store, "A:1:25 "), repr(screen_row(store, 4)))
            check("transmitter channel 3 written over MSP", msp(sock, 89, bytes([2, 0, 1, 0])) == b"")
            check("OSD transmitter element shows a channel written over MSP", screen_wait(store, "A:3:25 "),
                  repr(screen_row(store, 4)))
            counts, row = until(lambda: screen_row(store, 5), lambda r: ":" in r and "00:00" not in r, wait=5.0)
            check("OSD timer element shows time since the start", counts, repr(row))
            check("armed time selected for a timer over MSP", msp(sock, 85, bytes([254, 0, 1, 10])) == b"")
            zero, row = until(lambda: screen_row(store, 5), lambda r: "00:00" in r, wait=5.0)
            check("OSD timer element shows armed time after an MSP write", zero, repr(row))
        finally:
            vtx.stop.set()
            stop(proc)
            sock.close()
        def row_wait(store, row, text, wait=10):
            deadline = time.time() + wait
            while time.time() < deadline:
                if screen_row(store, row)[1:1 + len(text)] == text:
                    return True
                time.sleep(0.1)
            return False

        store = os.path.join(work, "names.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ("osd_displayport_device = MAX7456", "vcd_video_system = PAL"):
                text = cli(sock, "set " + line)
                check(f"names and messages {line}", line.replace(" = ", " set to ") in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            for item, pos in ((81, 2177), (8, 2209), (50, 2241)):
                check(f"OSD element {item} placed over MSP", msp(sock, 85, bytes([item]) + pos.to_bytes(2, "little")) == b"")
            check("OSD custom message element shows its placeholder while the message is empty",
                  row_wait(store, 4, "CUSTOM_MSG1 "), repr(screen_row(store, 4)))
            check("OSD craft name element shows its placeholder while the name is empty",
                  row_wait(store, 5, "CRAFT_NAME "), repr(screen_row(store, 5)))
            for kind, text in ((7, b"Hello pilot"), (2, b"quad one"), (1, b"jb")):
                check(f"text {kind} written over MSP", msp2(sock, 0x3007, bytes([kind, len(text)]) + text) == b"")
            check("OSD custom message element shows a message written while running",
                  row_wait(store, 4, "Hello pilot "), repr(screen_row(store, 4)))
            check("OSD craft name element shows a name written while running, in capitals",
                  row_wait(store, 5, "QUAD ONE "), repr(screen_row(store, 5)))
            check("OSD pilot name element shows a name written while running, in capitals",
                  row_wait(store, 6, "JB "), repr(screen_row(store, 6)))
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "set osd_craftname_msgs = ON")
            check("craft name messages on", "osd_craftname_msgs set to ON" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            names = set()
            deadline = time.time() + 10
            while time.time() < deadline and not any(n.startswith("LQ ") for n in names):
                reply = msp(sock, 10)
                if reply is not None:
                    names.add(reply.decode(errors="replace"))
                time.sleep(0.1)
            check("MSP name reply contains the warnings element's link quality with the craft name messages on",
                  any(n.startswith("LQ ") for n in names), repr(sorted(names)[:6]))
            check("OSD craft name element shows the warnings element's text with the craft name messages on",
                  row_wait(store, 5, "LQ "), repr(screen_row(store, 5)))
        finally:
            stop(proc)
            sock.close()
        store = os.path.join(work, "coretemp.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            status = msp(sock, 101)
            check("MSP status reply contains the core temperature",
                  status is not None and len(status) >= 5 and int.from_bytes(status[-5:-3], "little", signed=True) == 40,
                  repr(status))
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "status")
            check("status line shows the measured supply and the core temperature",
                  "Vref=3.30V, Core temp=40degC" in text, text[-240:])
            for line in ("osd_displayport_device = MAX7456", "vcd_video_system = PAL", "osd_core_temp_pos = 2177"):
                text = cli(sock, "set " + line)
                check(f"core temperature element {line}", line.replace(" = ", " set to ") in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            check("OSD core temperature element shows the internal sensor's 40 degrees", screen_wait(store, "Cz 40."),
                  repr(screen_row(store, 4)))
        finally:
            stop(proc)
            sock.close()
        store = os.path.join(work, "resources.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "resource MOTOR 1")
            check("resource names the board's first motor pin", "# resource MOTOR 1 B00" in text, text[-120:])
            text = cli(sock, "resource SERVO 1 B00")
            check("resource notes a pin another owner holds",
                  "NOTE: B00 already assigned to MOTOR 1." in text and "Resource is set to B00" in text, text[-160:])
            text = cli(sock, "dma show")
            check("dma show lists the streams", "Currently active DMA:" in text and "DMA2 Stream 7: FREE" in text, text[-160:])
            check("dma show lists a transmit and a receive stream for each SPI bus that a device took, the "
                  "virtual gyro's bus without one",
                  all(line + "\r\n" in text for line in
                      ("DMA1 Stream 4: SPI_SDO 2", "DMA1 Stream 3: SPI_SDI 2", "DMA1 Stream 5: SPI_SDO 3",
                       "DMA1 Stream 0: SPI_SDI 3"))
                  and "SPI_SDO 1" not in text and "SPI_SDI 1" not in text, text[-520:])
            text = cli(sock, "dma")
            check("dma lists the options set", "dma pin A02 0" in text and "# pin A02: DMA1 Stream 1 Channel 3" in text,
                  text[-160:])
            text = cli(sock, "timer")
            check("timer lists the board's map", "timer A02 AF1" in text and "# pin A02: TIM2 CH3 (AF1)" in text, text[-160:])
            text = cli(sock, "gyroregisters")
            check("gyroregisters reads the identity and configuration registers of the one gyro",
                  "# Gyro 1\r\n# WHO_AM_I    0x75\r\n# CONFIG      0x1A\r\n# GYRO_CONFIG 0x1B\r\n" in text
                  and "# Gyro 2" not in text, repr(text[-160:]))
            for line, reply in (("resource FLASH_CS 1 NONE", "Resource is freed"),
                                ("set osd_displayport_device = MAX7456", "osd_displayport_device set to MAX7456"),
                                ("set vcd_video_system = PAL", "vcd_video_system set to PAL")):
                text = cli(sock, line)
                check(f"OSD chip alone on SPI3: {line}", reply in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "resource SERVO 1")
            check("resource keeps a stored servo pin across a restart", "# resource SERVO 1 B00" in text, text[-120:])
            text = cli(sock, "diff")
            check("diff lists the changed resource", "resource SERVO 1 B00" in text, text[-200:])
            text = cli(sock, "dma show")
            check("SPI3 keeps its streams with the OSD chip alone on it",
                  "DMA1 Stream 5: SPI_SDO 3\r\n" in text and "DMA1 Stream 0: SPI_SDI 3\r\n" in text, text[-520:])
            for line, reply in (("resource FLASH_CS 1 B03", "Resource is set to B03"),
                                ("feature -OSD", "Disabled OSD")):
                text = cli(sock, line)
                check(f"flash chip alone on SPI3: {line}", reply in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "dma show")
            check("SPI3 keeps its streams with the flash chip alone on it",
                  "DMA1 Stream 5: SPI_SDO 3\r\n" in text and "DMA1 Stream 0: SPI_SDI 3\r\n" in text, text[-520:])
            for line, reply in (("resource FLASH_CS 1 NONE", "Resource is freed"),
                                ("set sdcard_mode = OFF", "sdcard_mode set to OFF"),
                                ("dma SPI_SDO 1 1", "dma SPI_SDO 1: changed from NONE to 1")):
                text = cli(sock, line)
                check(f"no device on SPI2 and SPI3 and an SPI1 option set: {line}", reply in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        # The gyro chip model gives SPI1 a device.
        proc, sock = start(image, store, {"ADAFLIGHT_GYRO_CHIP": "MPU6000"})
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "dma show")
            check("SPI bus with an option set takes that option's stream, and a bus without a device takes none",
                  "DMA2 Stream 5: SPI_SDO 1\r\n" in text and "DMA2 Stream 0: SPI_SDI 1\r\n" in text
                  and not any(owner in text for owner in ("SPI_SDO 2", "SPI_SDI 2", "SPI_SDO 3", "SPI_SDI 3")),
                  text[-520:])
        finally:
            stop(proc)
            sock.close()
        store = os.path.join(work, "servos.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "mixer FLYING_WING")
            check("flying wing mixer set", "Mixer: FLYING_WING" in text, text[-120:])
            # The camera control holds the board's B09 at every start, before the servos take their pins.
            text = cli(sock, "resource CAMERA_CONTROL NONE")
            check("camera control pin freed for the wing's second servo", "Resource is freed" in text, text[-120:])
            for line in ("resource SERVO 1 B08", "resource SERVO 2 B09"):
                text = cli(sock, line)
                check(f"wing {line}", "Resource is set to " + line[-3:] in text, text[-160:])
            text = cli(sock, "set rx_uart = UART3")
            check("receiver port assigned for the wing", "rx_uart set to UART3" in text, text[-120:])
            text = cli(sock, "aux 0 12 0 1700 2100 0 0")
            check("passthrough mode on AUX1", "aux 0 12 0 1700 2100 0 0" in cli(sock, "aux"), text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        receiver = Receiver()
        receiver.start()
        try:
            time.sleep(3.0)
            setups = [line for line in servo_lines(store) if line[0] == "setup"]
            check("the wing's two servo outputs start at 50 Hz with a 1500 us center",
                  setups == [["setup", "0", "20000", "1500"], ["setup", "1", "20000", "1500"]], repr(setups))
            ok, values = until(lambda: servo_values(sock), lambda v: len(v) == 8 and v[3] == 1500 and v[4] == 1500)
            check("the wing's flaperons rest at their middle", ok and values[7] == 1000, repr(values))
            receiver.channels[4] = 1811
            receiver.channels[0] = 1811
            ok, values = until(lambda: servo_values(sock), lambda v: len(v) == 8 and v[3] == 2000 and v[4] == 1000)
            check("passthrough roll moves the flaperons apart", ok, repr(values))
            ok, pulses = until(lambda: [line for line in servo_lines(store) if line[0] == "pulse"],
                               lambda p: ["pulse", "0", "2000"] in p and ["pulse", "1", "1000"] in p, wait=5.0)
            check("the servo outputs take the flaperons' pulses in output order", ok, repr(pulses[-6:]))
            msp(sock, 212, bytes([3]) + struct.pack("<HHHBBI", 1000, 1900, 1500, 100, 255, 0))
            ok, values = until(lambda: servo_values(sock), lambda v: len(v) == 8 and v[3] == 1900)
            check("a servo's new limit from the configurator holds it at once", ok, repr(values))
        finally:
            receiver.stop.set()
            stop(proc)
            sock.close()
        store = os.path.join(work, "servomotor.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            cli(sock, "mixer FLYING_WING")
            cli(sock, "resource SERVO 1 B00")
            cli(sock, "resource SERVO 2 B09")
            text = cli(sock, "resource SERVO 1")
            check("a servo on the wing's motor pin is stored", "# resource SERVO 1 B00" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            time.sleep(3.0)
            check("a servo on the motor's pin is refused and ends the servo setup", servo_lines(store) == [],
                  repr(servo_lines(store)))
        finally:
            stop(proc)
            sock.close()
        # The OSD's warning line over MSP: none with the default warnings and no arm switch, and the link quality
        # warning, blinking and critical, once it alone is on and no link reports a quality.
        store = os.path.join(work, "warnings.bin")
        proc, sock = start(image, store)
        try:
            # A beep at start-up leaves the visual beeper's mark for one rendering, which the first request takes.
            time.sleep(5.0)
            msp2(sock, 0x3005)
            quiet = msp2(sock, 0x3005)
            check("MSP OSD warnings reply is empty while no warning shows", quiet == bytes(2), repr(quiet))
            receiver_config = bytearray(msp(sock, 44) or bytes(39))
            receiver_config[25] = (receiver_config[25] + 5) % 200
            changed = msp(sock, 45, bytes(receiver_config))

            def restart_asked():
                status = msp(sock, 150)
                if status is None or len(status) < 22 + status[15]:
                    return None
                return status[21 + status[15]]
            passed, flag = until(restart_asked, lambda f: f == 1, wait=3.0)
            check("extended status reply says a restart is needed after that change", passed, repr(flag))
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "status")
            check("an RC smoothing cutoff changed over MSP holds arming until a restart",
                  changed == b"" and "REBOOT_REQD" in text.split("Arming disable flags:")[-1], text[-160:])
            text = cli(sock, "set osd_warn_bitmask = 8192")
            check("link quality warning alone turned on", "osd_warn_bitmask set to 8192" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            time.sleep(3.0)
            ok, shown = until(lambda: msp2(sock, 0x3005), lambda r: r == b"\x83\x0cLINK QUALITY", wait=5.0)
            check("MSP OSD warnings reply gives the warning line with its blink and severity", ok, repr(shown))
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ("feature -OSD", "set osd_warn_bitmask = 1", "aux 0 0 0 900 2100 0 0"):
                text = cli(sock, line)
            check("arm switch set over the whole range", "aux 0 0 0 900 2100 0 0" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        # The board takes fresh readings for this reply, so it needs no OSD task.
        proc, sock = start(image, store)
        try:
            time.sleep(3.0)
            ok, shown = until(lambda: msp2(sock, 0x3005), lambda r: r == b"\x02\x06RXLOSS", wait=8.0)
            check("MSP OSD warnings reply names the lost receiver with the OSD feature off", ok, repr(shown))
        finally:
            stop(proc)
            sock.close()
        # The MSP receiver: with its feature on, the channels of MSP raw RC frames are the receiver's, the sticks
        # through the channel map. Then the MSP override over a CRSF receiver: with roll set for it, the roll of
        # fresh MSP frames replaces the receiver's while the override's box is on.
        store = os.path.join(work, "msprx.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "feature RX_MSP")
            check("MSP receiver feature on", "Enabled RX_MSP" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            seen = rc_stream(sock, [1600, 1400, 1300, 1700, 1100, 1200, 1800, 1900], 60)
            check("MSP raw RC frames are the MSP receiver's channels",
                  len(seen) >= 3 and seen[-1] == [1600, 1400, 1700, 1300, 1100, 1200, 1800, 1900], repr(seen[-2:]))
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ("feature -RX_MSP", "feature RX_SERIAL", "set rx_uart = UART3",
                         "set msp_override_channels_mask = 1", "aux 0 50 0 1700 2100 0 0",
                         "aux 1 27 1 1700 2100 0 0"):
                cli(sock, line)
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        receiver = Receiver()
        receiver.start()
        try:
            time.sleep(3.0)
            overriding = [1700, 1400, 1300, 1700, 1100, 1200, 1800, 1900]
            off = rc_stream(sock, overriding, 30)
            receiver.channels[4] = 1811
            time.sleep(0.6)
            on = rc_stream(sock, overriding, 30)
            check("MSP override leaves the receiver's roll while its box is off",
                  len(off) >= 2 and abs(off[-1][0] - 1500) <= 2, repr(off[-2:]))
            check("MSP override takes the roll of fresh MSP frames while its box is on, and no other stick",
                  len(on) >= 2 and on[-1][0] == 1700 and abs(on[-1][1] - 1500) <= 2 and abs(on[-1][2] - 1500) <= 2,
                  repr(on[-2:]))
            ok, values = until(lambda: rc_values(sock), lambda v: len(v) == 4 and abs(v[0] - 1500) <= 2, wait=5.0)
            check("MSP override gives the roll back once its frames stop", ok, repr(values))
            receiver.channels[4] = 992
            receiver.channels[0] = 1811
            moved, values = until(lambda: rc_values(sock), lambda v: len(v) == 4 and v[0] >= 2000, wait=5.0)
            receiver.channels[5] = 1811
            switched, held = until(lambda: rc_values(sock), lambda v: len(v) == 4 and abs(v[0] - 1500) <= 2, wait=5.0)
            check("failsafe switch puts the roll at its failsafe value while the receiver still sends",
                  moved and switched, f"{values} {held}")
            receiver.channels[5] = 992
            back, values = until(lambda: rc_values(sock), lambda v: len(v) == 4 and v[0] >= 2000, wait=5.0)
            check("failsafe switch off gives the roll back", back, repr(values))
        finally:
            receiver.stop.set()
            stop(proc)
            sock.close()
        if built("Pitot"):
            # The pitot: the host's I2C bus answers an MS4525 frame at 0x28, so naming the sensor finds it at the next
            # start, its first sample sets the sensor flag, and twenty samples at rest zero it.
            store = os.path.join(work, "pitot.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "set pitot_hardware = MS4525")
                check("pitot hardware set to MS4525", "pitot_hardware set to MS4525" in text, text[-120:])
                # Boards without a default I2C device store bus zero, so the pilot names the bus as upstream needs.
                text = cli(sock, "set pitot_i2c_device = 1")
                check("pitot bus set to I2C1", "pitot_i2c_device set to 1" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store, extra={"ADAFLIGHT_PITOT_STEP": "40"})
            try:
                time.sleep(3.0)
                status = msp(sock, 101)
                check("MSP status shows the pitot after its first sample", status is not None and len(status) > 5
                      and (status[4] | status[5] << 8) & 0x80 != 0, repr(status))
                air = msp(sock, 170)
                speed, pressure = struct.unpack("<ii", air) if air is not None and len(air) == 8 else (0, 0)
                check("MSP pitot reply gives the airspeed and pressure of a step after the zeroing",
                      speed > 500 and pressure > 100, repr(air))
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "status")
                check("status lists the pitot as detected", "PITOT" in text.upper() or "MS4525" in text.upper(),
                      text[-300:])
                rate = re.search(r"PITOT\)\s+(\d+)", cli(sock, "tasks", wait=1.5))
                check("the task list counts one run for each pitot sample, not the start of its read",
                      rate is not None and 15 <= int(rate.group(1)) <= 23, repr(rate and rate.group(0)))
            finally:
                stop(proc)
                sock.close()
        if built("Optical_Flow"):
            # An MT rangefinder and optical flow module over MSP: named by both hardware settings with both features on,
            # its range and flow frames arrive as MSP2 sensor messages, so both sensor flags show and the rangefinder
            # altitude follows the distance.
            store = os.path.join(work, "mtflow.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "set rangefinder_hardware = MTF01")
                check("rangefinder hardware set to MTF01", "rangefinder_hardware set to MTF01" in text, text[-120:])
                text = cli(sock, "set opticalflow_hardware = MT")
                check("optical flow hardware set to MT", "opticalflow_hardware set to MT" in text, text[-120:])
                text = cli(sock, "feature RANGEFINDER")
                check("rangefinder feature on", "Enabled RANGEFINDER" in text, text[-120:])
                text = cli(sock, "feature OPTICALFLOW")
                check("optical flow feature on", "Enabled OPTICALFLOW" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store)
            try:
                time.sleep(3.0)
                for _ in range(4):
                    msp2(sock, 0x1F01, struct.pack("<Bi", 100, 1500))
                    msp2(sock, 0x1F02, struct.pack("<Bii", 200, 10, -5))
                status = msp(sock, 101)
                check("MSP status shows the MT rangefinder and optical flow", status is not None and len(status) > 5
                      and (status[4] | status[5] << 8) & 0x50 == 0x50, repr(status))
                altitude = msp(sock, 58)
                check("MT distance frames set the rangefinder altitude", altitude is not None and len(altitude) >= 4
                      and abs(struct.unpack_from("<i", altitude, 0)[0] - 150) <= 2, repr(altitude))
            finally:
                stop(proc)
                sock.close()
        store = os.path.join(work, "oneshot.bin")
        for protocol in ("ONESHOT125", "PWM"):
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "set motor_pwm_protocol = " + protocol)
                check(f"{protocol} motor protocol set", "motor_pwm_protocol set to " + protocol in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store)
            try:
                time.sleep(3.0)
                setups = [line for line in pwm_lines(store) if line[0] == "setup"]
                if protocol == "ONESHOT125":
                    check("OneShot125 motors start at their timers' rates with the minimum command",
                          setups == [["setup", "0", "56000000", "65535", "1000"],
                                     ["setup", "1", "56000000", "65535", "1000"],
                                     ["setup", "2", "42000000", "65535", "1000"],
                                     ["setup", "3", "42000000", "65535", "1000"]], repr(setups))
                    ok, pulses = until(lambda: pwm_lines(store),
                                       lambda p: ["pulse", "0", "7000"] in p and ["pulse", "2", "5250"] in p, wait=5.0)
                    check("OneShot125 motors idle at the minimum command's pulse", ok, repr(pulses[-6:]))
                    motors = msp(sock, 104)
                    check("the MSP motor reply gives OneShot125 values in microseconds",
                          motors is not None and motors[:8] == struct.pack("<4H", 1000, 1000, 1000, 1000), repr(motors))
                    msp(sock, 214, struct.pack("<8H", 1100, 1000, 1000, 1000, 1000, 1000, 1000, 1000))
                    ok, pulses = until(lambda: pwm_lines(store), lambda p: ["pulse", "0", "7700"] in p, wait=5.0)
                    check("a motor test value sets the OneShot125 pulse", ok, repr(pulses[-6:]))
                    sock.sendall(b"#")
                    read_all(sock, 0.8)
                    sock.sendall(b"motor 1 1200\r\nmotor 2 1300\r\n")
                    ok, pulses = until(lambda: pwm_lines(store),
                                       lambda p: ["pulse", "1", "8400"] in p and ["pulse", "2", "6825"] in p, wait=5.0)
                    check("two motor commands in one write set both motors", ok, repr(pulses[-6:]))
                else:
                    check("PWM motors start at 480 Hz without an idle pulse",
                          setups[-4:] == [["setup", str(m), "28000000", "58333", "0"] for m in range(4)], repr(setups))
            finally:
                stop(proc)
                sock.close()
        store = os.path.join(work, "bidir.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "dshot_telemetry_info")
            check("dshot_telemetry_info reports DShot telemetry off", "Dshot telemetry not enabled" in text, text[-120:])
            text = cli(sock, "set dshot_bidir = ON")
            check("bidirectional DShot set", "dshot_bidir set to ON" in text, text[-120:])
            text = cli(sock, "set debug_mode = RPM_FILTER") + cli(sock, "set pid_process_denom = 16")
            check("motor frequencies in the debug values with a PID divider of 16",
                  "debug_mode set to RPM_FILTER" in text and "pid_process_denom set to 16" in text, text[-200:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            time.sleep(3.0)
            sock.sendall(msp_frame(254))
            sock.sendall(msp_frame(214, struct.pack("<8H", 1500, 1000, 1000, 1000, 1000, 1000, 1000, 1000)))
            for _ in range(100):
                sock.sendall(msp_frame(254))
                time.sleep(0.005)
            hertz = [int.from_bytes(reply[:2], "little", signed=True)
                     for reply in read_all(sock, 0.5).split(b"$M>\x10\xfe")[1:]]
            check("motor frequency filter runs at the PID loop's time: its first value from zero is at least 85% of its last",
                  len(hertz) > 50 and hertz[0] == 0 and 68 <= hertz[-1] <= 76 and not [v for v in hertz if 0 < v < 0.85 * hertz[-1]],
                  repr(hertz))
            motors = msp(sock, 131)
            check("MSP motor configuration shows DShot telemetry in use", motors is not None and len(motors) >= 9
                  and motors[8] == 1, repr(motors))
            telemetry = msp(sock, 139)
            rpms = [struct.unpack_from("<IH", telemetry, 1 + 13 * m) for m in range(4)] \
                if telemetry is not None and len(telemetry) == 1 + 13 * 4 else []
            check("the MSP motor telemetry gives the spinning motor's RPM with no invalid replies",
                  len(rpms) == 4 and 4100 <= rpms[0][0] <= 4500 and rpms[0][1] == 0
                  and all(r == (0, 0) for r in rpms[1:]), repr(telemetry))
            sensor = msp(sock, 134)
            check("the MSP ESC sensor data reply takes the DShot RPM",
                  sensor is not None and len(sensor) == 1 + 3 * 4 and sensor[0] == 4
                  and 4100 <= struct.unpack_from("<H", sensor, 2)[0] <= 4500, repr(sensor))
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "dshot_telemetry_info")
            reads = re.search(r"Dshot reads: (\d+)", text)
            check("the motors' replies are read", reads is not None and int(reads.group(1)) > 100, text[:200])
            check("no reply is invalid", "Dshot invalid pkts: 0\r\n" in text, text[:200])
            first = re.search(r"^ +1 +R---- +(\d+) +(\d+) +(\d+) +0\.00%", text, re.M)
            check("the spinning motor reports its eRPM and RPM",
                  first is not None and 29000 <= int(first.group(1)) <= 31000 and 4100 <= int(first.group(2)) <= 4500,
                  text[-700:])
            stopped = re.findall(r"^ +[234] +R---- +0 +0 +0 +0\.00%", text, re.M)
            check("the stopped motors report zero eRPM", len(stopped) == 3, text[-700:])
            text = cli(sock, "status")
            flags = re.search(r"Arming disable flags:([^\r\n]*)", text)
            check("arming does not wait for DShot telemetry every motor reports",
                  flags is not None and "DSHOT_TELEM" not in flags.group(1), text[-160:])
        finally:
            stop(proc)
            sock.close()
        store = os.path.join(work, "reorder.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "set motor_output_reordering = 1,0,2,3,4,5,6,7")
            check("the first two motors' outputs swapped", "motor_output_reordering set to 1,0,2,3" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            time.sleep(3.0)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "timer show")
            check("a timer owner takes the number of the motor pin it drives, whatever the output order",
                  re.search(r"TIM1:\r\n +CH2N: MOTOR 1\r\n", text) is not None
                  and re.search(r"TIM8:\r\n +CH3N: MOTOR 2\r\n", text) is not None, text[:400])
        finally:
            stop(proc)
            sock.close()
        if built("LED_Strip"):
            store = os.path.join(work, "ledstrip.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                text = cli(sock, "resource LED_STRIP 1")
                check("resource names the board's LED strip pin", "# resource LED_STRIP 1 B08" in text, text[-120:])
                text = cli(sock, "feature LED_STRIP")
                check("LED strip feature on", "Enabled LED_STRIP" in text, text[-120:])
                for line in ("led 0 0,0::C:2", "led 1 1,0::C:1"):
                    cli(sock, line)
                text = cli(sock, "led")
                check("two LEDs take their colors", "led 0 0,0::C:2" in text and "led 1 1,0::C:1" in text, text[-200:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store)
            try:
                ok, lines = until(lambda: led_lines(store), lambda l: ["led", "0", "FF0000"] in l and ["led", "1", "FFFFFF"] in l,
                                  wait=8.0)
                check("the LED strip shows the red and white LEDs", ok, repr(lines[-6:]))
            finally:
                stop(proc)
                sock.close()
            overlay_led_checks(image, work)
            strip_change_checks(image, work)
        store = os.path.join(work, "laps.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ("gps_provider = NMEA", "gps_uart = UART4", "gps_lap_timer_gate_lat = 481173000",
                         "gps_lap_timer_gate_lon = 115166667", "gps_lap_timer_min_lap_time_s = 1",
                         "osd_displayport_device = MAX7456", "vcd_video_system = PAL", "osd_gps_lap_prev_pos = 2177"):
                text = cli(sock, "set " + line)
                check(f"lap timer {line}", line.replace(" = ", " set to ") in text, text[-120:])
            text = cli(sock, "feature GPS")
            check("lap timer GPS feature on", "Enabled GPS" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        gps = LapGPS()
        gps.start()
        try:
            time.sleep(9.0)
            row = screen_row(store, 4)
            lap = re.search(r"(\d+)\.(\d\d)", row)
            seconds = int(lap.group(1)) + int(lap.group(2)) / 100 if lap else None
            check("previous lap element shows the two-second lap through the gate",
                  seconds is not None and 1.8 <= seconds <= 2.2, repr(row))
        finally:
            gps.stop.set()
            stop(proc)
            sock.close()
        store = os.path.join(work, "mspslots.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "get msp_")
            check("fresh configuration names the USB port and the host's MSP UART in the MSP slots",
                  "msp_1_uart = VCP" in text and "msp_2_uart = UART1" in text and "msp_3_uart = NONE" in text,
                  text[-240:])
            text = cli(sock, "get pid_process_denom")
            check("fresh host configuration has a PID loop divider of 1", "pid_process_denom = 1" in text,
                  text[-120:])
            for line in ("msp_2_uart = NONE", "msp_3_uart = UART4"):
                text = cli(sock, "set " + line)
                check(f"MSP slot {line}", line.replace(" = ", " set to ") in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, vcp = start(image, store, port=VCP_PORT)
        uart4 = sock = None
        try:
            time.sleep(2.5)
            try:
                sock = socket.create_connection(("127.0.0.1", PORT), timeout=1)
                sock.settimeout(0.3)
                api = msp(sock, 1)
            except OSError:
                api = None
            check("UART1 serves no MSP with no slot naming it", api is None, repr(api))
            uart4 = socket.create_connection(("127.0.0.1", GPS_PORT), timeout=1)
            uart4.settimeout(0.3)
            api = msp(uart4, 1)
            check("UART4 answers MSP from the third slot", api is not None and len(api) == 3 and api[1] == 1, repr(api))
            api = msp(vcp, 1)
            check("USB port answers MSP from the first slot", api is not None and len(api) == 3, repr(api))
        finally:
            stop(proc)
            vcp.close()
            for extra in (uart4, sock):
                if extra is not None:
                    extra.close()
        store = os.path.join(work, "altasl.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ("gps_provider = NMEA", "gps_uart = UART4", "osd_displayport_device = MAX7456",
                         "vcd_video_system = PAL", "osd_altitude_pos = 34945"):
                text = cli(sock, "set " + line)
                check(f"sea level altitude {line}", line.replace(" = ", " set to ") in text, text[-120:])
            text = cli(sock, "feature GPS")
            check("sea level altitude GPS feature on", "Enabled GPS" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        gps = GPS()
        gps.start()
        try:
            deadline = time.time() + 15
            while time.time() < deadline and "545.4" not in screen_row(store, 4):
                time.sleep(0.2)
            check("OSD altitude element's sea level variant shows the GPS altitude", "545.4" in screen_row(store, 4),
                  repr(screen_row(store, 4)))
        finally:
            gps.stop.set()
            stop(proc)
            sock.close()
        store = os.path.join(work, "serpass.bin")
        proc, sock = start(image, store)
        vcp = None
        line = None
        try:
            time.sleep(2.5)
            vcp = socket.create_connection(("127.0.0.1", VCP_PORT), timeout=1)
            vcp.settimeout(0.3)
            time.sleep(0.2)
            vcp.sendall(b"#")
            read_all(vcp, 0.8)
            text = cli(vcp, "serialpassthrough uart4 9600")
            check("serialpassthrough opens UART4 for the USB port",
                  "Port1: UART4" in text and "Port2: VCP" in text and "Port1 opened, baud = 9600." in text
                  and "Forwarding, power cycle to exit." in text, text[-240:])
            deadline = time.time() + 5
            while line is None and time.time() < deadline:
                try:
                    line = socket.create_connection(("127.0.0.1", GPS_PORT), timeout=1)
                except OSError:
                    time.sleep(0.1)
            check("the passthrough's UART4 port opens", line is not None)
            if line is not None:
                line.settimeout(0.3)
                time.sleep(0.2)
                line.sendall(b"from-the-device")
                got = collect(vcp, b"from-the-device", 3.0)
                check("serialpassthrough forwards UART4's bytes to the USB port", b"from-the-device" in got,
                      repr(got[-60:]))
                vcp.sendall(b"from-the-host")
                got = collect(line, b"from-the-host", 3.0)
                check("serialpassthrough forwards the USB port's bytes to UART4", b"from-the-host" in got,
                      repr(got[-60:]))
        finally:
            for s in (vcp, line):
                if s is not None:
                    s.close()
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        vcp = None
        try:
            time.sleep(2.5)
            vcp = socket.create_connection(("127.0.0.1", VCP_PORT), timeout=1)
            vcp.settimeout(0.3)
            time.sleep(0.2)
            vcp.sendall(b"#")
            read_all(vcp, 0.8)
            text = cli(vcp, "serialpassthrough uart4 9600 rx reset")
            check("serialpassthrough with a reset on DTR names the DTR drop",
                  "Forwarding, power cycle or drop DTR to exit." in text, text[-160:])
            vcp.close()
            vcp = None
            deadline = time.time() + 5
            while proc.poll() is None and time.time() < deadline:
                time.sleep(0.1)
            check("dropping the USB port's DTR ends the passthrough with a reset", proc.poll() == 0, repr(proc.poll()))
        finally:
            if vcp is not None:
                vcp.close()
            stop(proc)
            sock.close()
        store = os.path.join(work, "spekbind.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ("serialrx_provider = SPEK2048", "rx_uart = UART3", "spektrum_sat_bind = 3",
                         "spektrum_sat_bind_autoreset = ON"):
                text = cli(sock, f"set {line}")
                check(f"bind setting {line}", line.replace(" = ", " set to ") in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        with open(store, "rb") as f:
            stored_before_bind = f.read()
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "get spektrum_sat_bind")
            check("the power-up bind returns its count to zero", "spektrum_sat_bind = 0" in text, text[-120:])
        finally:
            stop(proc)
            sock.close()
        with open(store, "rb") as f:
            check("the power-up bind writes the configuration", f.read() != stored_before_bind)
        proc, sock = start(image, store, extra={"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1",
                                           "ADAFLIGHT_SIMULATOR_ATTITUDE": "direct"})
        try:
            time.sleep(2.5)
            sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            sim.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            sim.bind(("127.0.0.1", 9002))
            sim.settimeout(0.5)
            # A level craft at rest rolled ten degrees, in the Gazebo bridge's frames: no rates, gravity's
            # reaction along the body's up axis, and the attitude quaternion as the plugin sends it, which the
            # simulator's direct attitude takes.
            half = math.radians(5.0)
            def fdm(t):
                return struct.pack("<18d", t, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, math.cos(half), math.sin(half),
                                   0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
            motor_packet = None
            for i in range(80):
                sim.sendto(fdm(i * 0.01), ("127.0.0.1", 9003))
                if motor_packet is None:
                    try:
                        motor_packet = sim.recv(256)
                    except socket.timeout:
                        pass
                time.sleep(0.01)
            check("simulator link answers the first flight dynamics packet with a motor packet",
                  motor_packet is not None and len(motor_packet) == 16, repr(motor_packet))
            attitude = msp(sock, 108)
            angles = [int.from_bytes(attitude[i:i + 2], "little", signed=True) for i in range(0, 6, 2)] if attitude else []
            check("simulator attitude gives ten degrees of roll", len(angles) == 3 and abs(angles[0] - 100) <= 5
                  and abs(angles[1]) <= 5 and 0 <= angles[2] < 360, repr(angles))
            imu = msp(sock, 102)
            raw = [int.from_bytes(imu[i:i + 2], "little", signed=True) for i in range(0, 12, 2)] if imu else []
            check("simulator feeds the virtual accelerometer one g up and a still gyro",
                  len(raw) == 6 and abs(raw[2] - 256) <= 4 and abs(raw[0]) <= 4 and abs(raw[1]) <= 4
                  and raw[3:6] == [0, 0, 0], repr(raw))
            # Two packets of one g resume the link after the pause, then one packet of two g and none after it: the
            # accelerometer filter steps once, about ten counts.
            for k, g in enumerate((1.0, 1.0, 2.0)):
                sim.sendto(struct.pack("<18d", 0.80 + 0.01 * k, 0.0, 0.0, 0.0, 0.0, 0.0, -g * 9.80665, math.cos(half),
                                       math.sin(half), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0), ("127.0.0.1", 9003))
                time.sleep(0.01)
            time.sleep(0.3)
            imu = msp(sock, 102)
            raw = [int.from_bytes(imu[i:i + 2], "little", signed=True) for i in range(0, 12, 2)] if imu else []
            check("virtual accelerometer filters each simulator packet once",
                  len(raw) == 6 and 258 <= raw[2] <= 300, repr(raw))
            status = msp(sock, 101)
            if contains("Barometer"):
                check("simulator status shows the virtual barometer", status is not None and len(status) > 5
                      and (status[4] | status[5] << 8) & 0x02 != 0, repr(status))
            if contains("Compass"):
                check("simulator status shows the virtual compass", status is not None and len(status) > 5
                      and (status[4] | status[5] << 8) & 0x04 != 0, repr(status))
            imu = msp(sock, 102)
            mag = list(struct.unpack_from("<3h", imu, 12)) if imu and len(imu) >= 18 else None
            # The synthetic field (4096 counts, 60 degrees of inclination, 2 degrees of east declination) in the
            # body frame of the rolled craft, after the bridge's quarter turn of yaw between the simulator frame
            # and the flight frame.
            if contains("Compass"):
                check("virtual compass reads the fed field in the body frame",
                      mag is not None and abs(mag[0] - (-72)) <= 2 and abs(mag[1] - (-2632)) <= 2
                      and abs(mag[2] - (-3138)) <= 2, repr(mag))
            # A position in the Gazebo bridge's order (longitude, latitude, altitude); the virtual barometer takes
            # its pressure from the altitude and the virtual GPS its solution from all three.
            def fdm_at(t, lon, lat, alt):
                return struct.pack("<18d", t, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                                   lon, lat, alt, 0.0)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            cli(sock, "feature GPS")
            cli(sock, "set altitude_source = BARO_ONLY")
            text = cli(sock, "set gps_provider = VIRTUAL")
            check("virtual GPS provider set", "gps_provider set to VIRTUAL" in text, text[-120:])
            text = cli(sock, "set debug_mode = GYRO_FILTERED")
            check("debug mode set to the filtered gyro", "debug_mode set to GYRO_FILTERED" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
            sim.close()
        finally:
            stop(proc)
            sock.close()
        # The attitude estimate on the simulator's sensors, its default: gravity's reaction rolled ten degrees
        # with a level quaternion rolls the estimate, and a rolled quaternion over a level reaction does not.
        for name, reaction_roll, quaternion_roll in (("estimate follows a rolled gravity reaction", 10.0, 0.0),
                                                     ("estimate ignores a rolled packet quaternion", 0.0, 10.0)):
            proc, sock = start(image, store, extra={"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"})
            sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            sim.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            sim.bind(("127.0.0.1", 9002))
            sim.settimeout(0.05)
            try:
                time.sleep(2.5)
                r = math.radians(reaction_roll)
                half = math.radians(quaternion_roll / 2.0)

                def roll_now():
                    reply = msp(sock, 108)
                    return int.from_bytes(reply[0:2], "little", signed=True) if reply and len(reply) >= 2 else None

                end = time.time() + 4.0
                i = 0
                while time.time() < end:
                    sim.sendto(struct.pack("<18d", i * 0.01, 0.0, 0.0, 0.0, 0.0, 9.80665 * math.sin(r),
                                           -9.80665 * math.cos(r), math.cos(half), math.sin(half), 0.0, 0.0, 0.0,
                                           0.0, 0.0, 0.0, 0.0, 0.0, 0.0), ("127.0.0.1", 9003))
                    try:
                        sim.recv(256)
                    except socket.timeout:
                        pass
                    i += 1
                    time.sleep(0.01)
                roll = roll_now()
                want = 100 if reaction_roll else 0
                check(f"simulator {name}", roll is not None and abs(abs(roll) - want) <= 15, repr(roll))
            finally:
                stop(proc)
                sock.close()
                sim.close()
        proc, sock = start(image, store, extra={"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"})
        try:
            time.sleep(2.5)
            sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            sim.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            sim.bind(("127.0.0.1", 9002))
            sim.settimeout(0.5)
            for i in range(0, 600):
                sim.sendto(fdm_at(i * 0.01, -105.25, 40.0, 1600.0), ("127.0.0.1", 9003))
                time.sleep(0.01)
            gps = msp(sock, 106)
            fix = gps[0] if gps else None
            sats = gps[1] if gps and len(gps) > 1 else None
            lat = int.from_bytes(gps[2:6], "little", signed=True) if gps and len(gps) >= 10 else None
            lon = int.from_bytes(gps[6:10], "little", signed=True) if gps and len(gps) >= 10 else None
            check("virtual GPS gives a fix with twelve satellites at the fed position",
                  fix not in (None, 0) and sats == 12 and lat is not None and abs(lat - 400000000) <= 2000
                  and abs(lon + 1052500000) <= 2000, repr((fix, sats, lat, lon)))
            altitude = msp(sock, 109)
            alt_cm = int.from_bytes(altitude[0:4], "little", signed=True) if altitude and len(altitude) >= 4 else None
            if contains("Barometer"):
                check("virtual barometer altitude settles at a fed 1600 m",
                      alt_cm is not None and abs(alt_cm - 160000) <= 500, repr(alt_cm))
            for i in range(600, 950):
                sim.sendto(fdm_at(i * 0.01, -105.25, 40.0, 1620.0), ("127.0.0.1", 9003))
                time.sleep(0.01)
            altitude = msp(sock, 109)
            alt_cm = int.from_bytes(altitude[0:4], "little", signed=True) if altitude and len(altitude) >= 4 else None
            if contains("Barometer"):
                check("virtual barometer altitude follows a fed twenty metre climb",
                      alt_cm is not None and abs(alt_cm - 162000) <= 500, repr(alt_cm))
            # A roll rate of one radian per second: the filtered gyro's debug values show it on roll alone.
            def fdm_rolling(t):
                return struct.pack("<18d", t, 1.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                                   -105.25, 40.0, 1620.0, 0.0)
            for i in range(950, 1030):
                sim.sendto(fdm_rolling(i * 0.01), ("127.0.0.1", 9003))
                time.sleep(0.01)
            reply = msp(sock, 254)
            debug = list(struct.unpack("<8h", reply[:16])) if reply and len(reply) >= 16 else None
            check("filtered gyro debug values show the fed roll rate on roll alone",
                  debug is not None and 45 <= abs(debug[0]) <= 70 and abs(debug[1]) <= 5 and abs(debug[2]) <= 5
                  and debug[3:] == [0, 0, 0, 0, 0], repr(debug))
            # A filter write from the configurator sets the gyro's filters up again at once: with both lowpass
            # stages at 1 Hz and the dynamic lowpass off, a reversed roll rate takes most of a second to show.
            filters = msp(sock, 92)
            slow = bytearray(filters or bytes(56))
            slow[0] = 1
            slow[20:22] = (1).to_bytes(2, "little")
            slow[22:24] = (1).to_bytes(2, "little")
            slow[24] = 0
            slow[25] = 0
            slow[29:31] = bytes(2)
            written = msp(sock, 93, bytes(slow))
            for i in range(1030, 1180):
                sim.sendto(fdm_rolling(i * 0.01), ("127.0.0.1", 9003))
                time.sleep(0.01)
            settled = debug_values(sock)
            for i in range(1180, 1190):
                sim.sendto(struct.pack("<18d", i * 0.01, -1.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0, 0.0,
                                       0.0, 0.0, -105.25, 40.0, 1620.0, 0.0), ("127.0.0.1", 9003))
                time.sleep(0.01)
            turned = debug_values(sock)
            way = 1 if settled and settled[0] > 0 else -1
            check("a gyro filter write from the configurator slows the running filters without a restart",
                  written == b"" and len(settled) == 8 and abs(settled[0]) >= 45 and len(turned) == 8
                  and turned[0] * way > -30, f"{settled[:1]} {turned[:1]}")
            sim.close()
        finally:
            stop(proc)
            sock.close()
        # Simulator sticks and motor packets: the UDP receiver feature with the analog motor protocol the reference's
        # simulator build has. Packets of sixteen pulses arrive on port 9004, and a motor set over MSP returns as the
        # speed and raw motor packets, one pair per flight dynamics packet, while a feeder keeps both packet kinds flowing.
        store = os.path.join(work, "simrc.bin")
        proc, sock = start(image, store, extra={"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"})
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            cli(sock, "feature -RX_SERIAL")
            text = cli(sock, "feature RX_UDP")
            check("UDP receiver feature set", "Enabled RX_UDP" in text, text[-120:])
            text = cli(sock, "set motor_pwm_protocol = PWM")
            check("analog motor protocol set for the simulator", "motor_pwm_protocol set to PWM" in text, text[-120:])
            text = cli(sock, "set debug_mode = FEEDFORWARD")
            check("debug mode set to feedforward", "debug_mode set to FEEDFORWARD" in text, text[-120:])
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store, extra={"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"})
        stop_feed = threading.Event()
        sticks = [1500, 1600, 1000, 1700] + [1000] * 12
        def feed_simulator():
            out = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            i = 0
            while not stop_feed.is_set():
                out.sendto(struct.pack("<18d", i * 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                                       0.0, -105.25, 40.0, 1600.0, 0.0), ("127.0.0.1", 9003))
                if i % 2 == 0:
                    out.sendto(struct.pack("<d16H", i * 0.01, *sticks), ("127.0.0.1", 9004))
                i += 1
                time.sleep(0.01)
            out.close()
        sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        sim.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        sim.bind(("127.0.0.1", 9002))
        sim.settimeout(0.05)
        raw_sim = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        raw_sim.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        raw_sim.bind(("127.0.0.1", 9001))
        raw_sim.settimeout(0.05)
        feeder = threading.Thread(target=feed_simulator, daemon=True)
        try:
            time.sleep(2.5)
            feeder.start()
            passed, values = until(lambda: rc_values(sock), lambda v: v == [1500, 1600, 1700, 1000], wait=5.0)
            check("UDP receiver pulses reach MSP RC", passed, repr(values))
            msp(sock, 214, struct.pack("<8H", 1500, 1000, 1000, 1000, 1000, 1000, 1000, 1000))
            speeds = None
            raw = None
            deadline = time.time() + 3.0
            while time.time() < deadline:
                try:
                    data = sim.recv(64)
                    if len(data) == 16:
                        speeds = struct.unpack("<4f", data)
                except socket.timeout:
                    pass
                try:
                    data = raw_sim.recv(128)
                    if len(data) == 68:
                        raw = struct.unpack("<H2x16f", data)
                except socket.timeout:
                    pass
                if speeds is not None and raw is not None and speeds[0] > 0.4 and raw[1] > 1400.0:
                    break
            check("speed packet carries motor one at half throttle",
                  speeds is not None and abs(speeds[0] - 0.5) <= 0.01 and all(abs(v) <= 0.01 for v in speeds[1:]),
                  repr(speeds))
            check("raw packet carries four motors with motor one at 1500",
                  raw is not None and raw[0] == 4 and abs(raw[1] - 1500.0) <= 1.0
                  and all(abs(v - 1000.0) <= 1.0 for v in raw[2:5]), repr(raw))
            # The CRSF provider stays set with no serial receiver open, so a roll step's first repeated frame takes
            # an extrapolated setpoint speed.
            def frame_debug_values():
                sock.sendall(b"$M<\x00\xfe\xfe")
                data, end = b"", time.time() + 0.2
                while time.time() < end and not (len(data) >= 6 and len(data) >= 6 + data[3]):
                    try:
                        data += sock.recv(4096)
                    except socket.timeout:
                        pass
                return data[5:5 + data[3]] if len(data) >= 6 and data[:3] == b"$M>" else b""
            speeds = []
            sticks[0] = 1600
            deadline = time.time() + 0.4
            while time.time() < deadline:
                values = frame_debug_values()
                if len(values) >= 4:
                    speed = struct.unpack("<h", values[2:4])[0]
                    if not speeds or speeds[-1] != speed:
                        speeds.append(speed)
            moving = [v for v in speeds if v != 0]
            check("feedforward extrapolates a repeated frame with no serial receiver open under a CRSF provider",
                  len(moving) >= 2 and moving[1] > moving[0] > 0, repr(speeds[:8]))
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "status")
            flags = text.split("Arming disable flags:")[-1]
            check("UDP frames clear RXLOSS", "Arming disable flags:" in text and "RXLOSS" not in flags,
                  flags.strip()[:80])
            rate = re.search(r"RX rate: (\d+),", text)
            check("status reads the UDP frames' receiver rate near 50 Hz", rate is not None
                  and 40 <= int(rate.group(1)) <= 60, text.split("CPU:")[-1][:80])
            text = cli(sock, "rc_smoothing_info")
            detected = re.search(r"Detected Rx frequency: (\d+)Hz", text)
            setpoint = re.search(r"Active setpoint and FF cutoff: (\d+)Hz \(auto\)", text)
            throttle = re.search(r"Active throttle cutoff: (\d+)Hz \(auto\)", text)
            check("rc_smoothing_info reads the frames' rate and running cutoffs",
                  detected is not None and 40 <= int(detected.group(1)) <= 60 and setpoint is not None
                  and int(setpoint.group(1)) > 0 and throttle is not None and int(throttle.group(1)) > 0, text[-160:])
        finally:
            stop_feed.set()
            stop(proc)
            sock.close()
            sim.close()
            raw_sim.close()
        # An armed craft under the simulator link: the arm switch on AUX1 arms with the sticks fed over UDP, a
        # passthrough request while armed is refused and MSP goes on, the switch disarms, and the flight count
        # is saved half a second after the disarm.
        store = os.path.join(work, "simarm.bin")
        proc, sock = start(image, store, extra={"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"})
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            for line in ("feature -RX_SERIAL", "feature RX_UDP", "set motor_pwm_protocol = PWM",
                         "aux 0 0 0 1700 2100 0 0", "set stats_min_armed_time_s = 0"):
                cli(sock, line)
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            stop(proc)
            sock.close()
        proc, sock = start(image, store, extra={"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"})
        stop_feed = threading.Event()
        arm_sticks = [1500, 1500, 1000, 1500] + [1000] * 12

        def feed_armed():
            out = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            i = 0
            while not stop_feed.is_set():
                out.sendto(struct.pack("<18d", i * 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                                       0.0, -105.25, 40.0, 1600.0, 0.0), ("127.0.0.1", 9003))
                if i % 2 == 0:
                    out.sendto(struct.pack("<d16H", i * 0.01, *arm_sticks), ("127.0.0.1", 9004))
                i += 1
                time.sleep(0.01)
            out.close()

        def armed():
            status = msp(sock, 150)
            return None if status is None or len(status) < 7 else bool(status[6] & 1)
        feeder = threading.Thread(target=feed_armed, daemon=True)
        try:
            time.sleep(2.5)
            feeder.start()
            time.sleep(6.0)
            check("craft stays disarmed with the arm switch off", armed() is False, repr(armed()))
            arming_free(sock)
            arm_sticks[4] = 1800
            passed, value = until(armed, lambda a: a is True, wait=8.0)
            check("arm switch arms the craft under the simulator link", passed, repr(value))
            if passed:
                four_way_count = msp(sock, 245)
                serial_port = msp(sock, 245, bytes([0xFD, 51]))
                api = msp(sock, 1)
                check("passthrough requests while armed are refused and MSP goes on",
                      four_way_count == b"\x00" and serial_port == b"\x00" and api is not None and len(api) == 3,
                      repr((four_way_count, serial_port, api)))
            time.sleep(1.0)
            arm_sticks[4] = 1000
            passed, value = until(armed, lambda a: a is False, wait=8.0)
            check("arm switch disarms the craft", passed, repr(value))
            time.sleep(2.0)
        finally:
            stop_feed.set()
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "get stats_total_flights")
            check("flight count is saved after the disarm", "stats_total_flights = 1" in text, text[-120:])
        finally:
            stop(proc)
            sock.close()
        # Simulator time scaling: flight dynamics packets whose timestamps advance 15 ms per 10 ms of real time set
        # the image's clock to one and a half times real time, read from System Uptime over a real interval.
        store = os.path.join(work, "simrate.bin")
        proc, sock = start(image, store, extra={"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"})
        stop_feed = threading.Event()
        def feed_fast():
            out = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            i = 0
            while not stop_feed.is_set():
                out.sendto(struct.pack("<18d", i * 0.015, 0.0, 0.0, 0.0, 0.0, 0.0, -9.80665, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                                       0.0, -105.25, 40.0, 1600.0, 0.0), ("127.0.0.1", 9003))
                i += 1
                time.sleep(0.01)
            out.close()
        feeder = threading.Thread(target=feed_fast, daemon=True)
        try:
            time.sleep(2.5)
            feeder.start()
            time.sleep(2.0)
            def uptime():
                text = cli(sock, "status", wait=1.0)
                found = re.search(r"System Uptime: (\d+)", text)
                return int(found.group(1)) if found else None, time.time()
            sock.sendall(b"#")
            read_all(sock, 0.8)
            first, t_first = uptime()
            time.sleep(6.0)
            second, t_second = uptime()
            ratio = (second - first) / (t_second - t_first) if first is not None and second is not None else None
            check("simulator timestamps at one and a half times real time scale the uptime",
                  ratio is not None and 1.3 <= ratio <= 1.7, repr((first, second, round(t_second - t_first, 2), ratio)))
        finally:
            stop_feed.set()
            stop(proc)
            sock.close()
        # The status replies name the PID profile, the rate profile and the battery profile in use.
        store = os.path.join(work, "profiles.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)

            def profiles():
                status, extended = msp(sock, 101), msp(sock, 150)
                if status is None or extended is None or len(status) < 11 or len(extended) < 16:
                    return None
                return status[10], extended[10], extended[14], extended[-1]
            first = profiles()
            acks = [msp(sock, 210, bytes([choice])) for choice in (1, 0x80 | 2, 0x40 | 1)]
            passed, now = until(profiles, lambda p: p == (1, 1, 2, 1), wait=3.0)
            check("status replies name the selected PID, rate and battery profiles",
                  first == (0, 0, 0, 0) and acks == [b""] * 3 and passed, repr((first, acks, now)))
        finally:
            stop(proc)
            sock.close()
        # What a board reports for a request: its link, so an MSP arming disable from one link outlasts another
        # link's enable, and the 3D feature, so a motor write with it on reads back as written.
        store = os.path.join(work, "links.bin")
        proc, sock = start(image, store)
        vcp = socket.create_connection(("127.0.0.1", VCP_PORT), timeout=1)
        vcp.settimeout(0.3)
        try:
            time.sleep(2.5)

            def arming_flags():
                status = msp(sock, 150)
                if status is None or len(status) < 16 or len(status) < 21 + status[15]:
                    return None
                at = 16 + status[15]
                return int.from_bytes(status[at + 1:at + 5], "little")
            before = arming_flags()
            msp(sock, 99, bytes([1, 0]))
            held = arming_flags()
            msp(vcp, 99, bytes([0, 0]))
            other = arming_flags()
            msp(sock, 99, bytes([0, 0]))
            own = arming_flags()
            bit = held & ~before if None not in (before, held) else 0
            check("MSP arming disable from one link outlasts another link's enable",
                  None not in (other, own) and bit != 0 and other & bit != 0 and own & bit == 0,
                  repr((before, held, other, own)))
            sock.sendall(b"#")
            read_all(sock, 0.8)
            cli(sock, "feature 3D")
            cli(sock, "save", wait=2.0)
            proc.wait(timeout=10)
        finally:
            vcp.close()
            stop(proc)
            sock.close()
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)
            read_back = []
            for value in (1500, 1300):
                msp(sock, 214, value.to_bytes(2, "little") * 4 + (1500).to_bytes(2, "little") * 4)
                time.sleep(0.3)
                outputs = msp(sock, 104)
                read_back.append([int.from_bytes(outputs[i:i + 2], "little") for i in range(0, 8, 2)]
                                 if outputs else None)
            check("motor writes with the 3D feature on read back as written",
                  read_back == [[1500] * 4, [1300] * 4], repr(read_back))
            msp(sock, 214, (1500).to_bytes(2, "little") * 8)
            sock.sendall(b"#")
            read_all(sock, 0.8)
            text = cli(sock, "motor 0 1500")
            check("motor command at mid range stops a motor with the 3D feature on", "motor 0: 0\r\n" in text,
                  text[-120:])
            text = cli(sock, "motor 0 1300")
            check("motor command below mid range asks for reverse with the 3D feature on", "motor 0: 446\r\n" in text,
                  text[-120:])
            cli(sock, "motor 0 1500")
        finally:
            stop(proc)
            sock.close()
        # A serial passthrough request over MSP: a port the board lacks is refused, and an open port's bytes are
        # forwarded both ways with the request's port until a restart.
        if contains("GPS"):
            store = os.path.join(work, "msppass.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                for line in ("gps_provider = NMEA", "gps_uart = UART4"):
                    cli(sock, "set " + line)
                cli(sock, "feature GPS")
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store)
            uart4 = None
            try:
                time.sleep(2.5)
                uart4 = socket.create_connection(("127.0.0.1", GPS_PORT), timeout=1)
                uart4.settimeout(0.3)
                refused = msp(sock, 245, bytes([0xFD, 57]))
                api = msp(sock, 1)
                check("serial passthrough to a port the board lacks is refused and MSP goes on",
                      refused == b"\x00" and api is not None and len(api) == 3, repr((refused, api)))
                started = msp(sock, 245, bytes([0xFD, 54]))
                check("serial passthrough to the open GPS port is taken", started == b"\x01", repr(started))
                read_all(uart4, 0.5)
                sock.sendall(b"to the module 123\r\n")
                heard = collect(uart4, b"123\r\n", 3.0)
                check("bytes from the request's port reach the named port", b"to the module 123\r\n" in heard,
                      repr(heard[-40:]))
                uart4.sendall(b"$GPTXT,from the module*00\r\n")
                heard = collect(sock, b"*00\r\n", 3.0)
                check("bytes from the named port reach the request's port",
                      b"$GPTXT,from the module*00\r\n" in heard, repr(heard[-40:]))
                sock.sendall(b"$M<" + bytes([0, 1, 1]))
                heard = collect(uart4, b"$M<", 3.0)
                answered = msp_pushes(read_all(sock, 0.5), 1)
                check("MSP request after the passthrough's start is forwarded and not answered",
                      b"$M<\x00\x01\x01" in heard and not answered, repr((heard[-12:], answered)))
            finally:
                if uart4 is not None:
                    uart4.close()
                stop(proc)
                sock.close()
        # The 4-way interface after its passthrough request, without an ESC on the motor pins: the interface's own
        # frames are answered, a flash init finds no bootloader, a frame with a bad check is refused, MSP stays
        # silent until the exit command, and the motors run again after it.
        store = os.path.join(work, "fourway.bin")
        proc, sock = start(image, store)
        try:
            time.sleep(2.5)

            def four_way(command, params=b"\x00"):
                body = bytes([0x2F, command, 0, 0, len(params) & 0xFF]) + params
                return body + crc16_xmodem(body).to_bytes(2, "big")

            def four_way_reply(command, wait=5.0, data=b""):
                """A 4-way reply's output parameters and acknowledgement, or None with the bytes read."""
                deadline = time.time() + wait
                while time.time() < deadline:
                    data += read_all(sock, 0.1)
                    at = data.find(bytes([0x2E, command]))
                    if at >= 0 and len(data) >= at + 5:
                        count = data[at + 4] or 256
                        whole = data[at:at + count + 8]
                        if len(whole) == count + 8 and crc16_xmodem(whole[:-2]).to_bytes(2, "big") == whole[-2:]:
                            return whole[5:5 + count], whole[5 + count]
                return None, data
            count = msp(sock, 245)
            check("4-way passthrough request answers the count of motor outputs", count == b"\x04", repr(count))
            sock.sendall(four_way(0x32))
            name = four_way_reply(0x32)
            check("4-way interface answers its name", name == (b"m4wFCIntf", 0), repr(name))
            # Three connect attempts each send a 21-byte boot message at 52 microseconds a bit, so a reply
            # sooner than 30 ms means the pins saw no bootloader traffic.
            sock.settimeout(8.0)
            began = time.time()
            sock.sendall(four_way(0x37))
            try:
                first = sock.recv(1)
            except OSError:
                first = b""
            waited = time.time() - began
            sock.settimeout(0.3)
            started = four_way_reply(0x37, wait=8.0, data=first)
            check("4-way flash init without an ESC ends in the general error after its connect attempts",
                  started == (bytes(4), 0x0F) and waited >= 0.03, repr((started, round(waited, 4))))
            sock.sendall(four_way(0x37, b"\x07"))
            channel = four_way_reply(0x37)
            check("4-way flash init for an ESC past the count is an invalid channel", channel == (b"\x00", 0x08),
                  repr(channel))
            sock.sendall(four_way(0x32)[:-1] + b"\x00")
            broken = four_way_reply(0x32)
            check("4-way frame with a bad check is refused", broken == (b"\x00", 0x03), repr(broken))
            sock.sendall(b"$M<" + bytes([0, 1, 1]))
            inside = read_all(sock, 0.5)
            check("MSP request inside the 4-way interface gets no answer", inside == b"", repr(inside))
            sock.sendall(four_way(0x34))
            left = four_way_reply(0x34)
            api = msp(sock, 1)
            check("4-way exit command is acknowledged and MSP answers again",
                  left == (b"\x00", 0) and api is not None and len(api) == 3, repr((left, api)))
            ack = msp(sock, 214, b"".join(v.to_bytes(2, "little") for v in [1100, 1200, 1300, 1400] + [1000] * 4))
            time.sleep(0.3)
            outputs = msp(sock, 104)
            values = [int.from_bytes(outputs[i:i + 2], "little") for i in range(0, 8, 2)] if outputs else []
            check("motors run again after the 4-way exit", ack == b"" and values == [1100, 1200, 1300, 1400],
                  repr((ack, values)))
            msp(sock, 214, (1000).to_bytes(2, "little") * 8)
        finally:
            stop(proc)
            sock.close()
        # A GPS solution over MSP with the MSP provider: the raw form and an MSP GPS sensor's form each show in
        # the GPS reply, and the status reports a GPS from the first one until solutions stop.
        if contains("GPS"):
            store = os.path.join(work, "mspgps.bin")
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)
                sock.sendall(b"#")
                read_all(sock, 0.8)
                cli(sock, "feature GPS")
                text = cli(sock, "set gps_provider = MSP")
                check("MSP GPS provider set", "gps_provider set to MSP" in text, text[-120:])
                cli(sock, "save", wait=2.0)
                proc.wait(timeout=10)
            finally:
                stop(proc)
                sock.close()
            proc, sock = start(image, store)
            try:
                time.sleep(2.5)

                def gps_sensor_reported():
                    status = msp(sock, 101)
                    return None if status is None or len(status) < 6 else bool(status[4] & 0x08)

                def gps_solution():
                    raw = msp(sock, 106)
                    return None if raw is None or len(raw) < 18 else struct.unpack("<BBiiHHHH", raw[:18])
                check("no GPS reported before a solution arrives over MSP", gps_sensor_reported() is False,
                      repr(gps_sensor_reported()))
                ack = msp(sock, 201, struct.pack("<BBiiHH", 1, 9, 401234567, -1052345678, 1650, 345))
                found, solution = until(gps_solution, lambda s: s is not None and s[1] == 9)
                check("raw GPS solution over MSP shows in the GPS reply",
                      ack == b"" and found and solution[:6] == (2, 9, 401234567, -1052345678, 1650, 345),
                      repr((ack, solution)))
                found, reported = until(gps_sensor_reported, lambda r: r is True)
                check("GPS link takes the solution and reports a GPS", found, repr(reported))
                sensor = struct.pack("<BHIBBHHHHiiiiiiHHHBBBBB", 0, 2300, 123456789, 3, 14, 120, 180, 25, 135, -1052000000,
                                     400500000, 170050, 300, 400, -10, 12345, 0, 2026, 11, 10, 9, 0, 0)
                ack = msp2(sock, 0x1F03, sensor)
                found, solution = until(gps_solution, lambda s: s is not None and s[1] == 14)
                check("MSP GPS sensor's solution shows in the GPS reply with its speed, course and dilution",
                      ack == b"" and found and solution == (2, 14, 400500000, -1052000000, 1700, 500, 1234, 135),
                      repr((ack, solution)))
                found, reported = until(gps_sensor_reported, lambda r: r is False, wait=8.0)
                check("status stops reporting a GPS once solutions stop", found, repr(reported))
                ack = msp(sock, 201, struct.pack("<BBiiHH", 1, 7, 401234000, -1052345000, 1600, 100))
                found, reported = until(gps_sensor_reported, lambda r: r is True)
                check("solution after a loss is taken again", ack == b"" and found, repr((ack, reported)))
            finally:
                stop(proc)
                sock.close()
        gps_frame_source_checks(image, work)
        # The command-line MSP client against the image's port: one request, a refused one, the dump of
        # every read command, and a port that does not answer.
        client = os.path.join(os.path.dirname(os.path.abspath(__file__)), "msp", "bin", "adaflight_msp")
        if os.path.exists(client):
            port = f"tcp:127.0.0.1:{PORT}"
            store = os.path.join(work, "client.bin")
            proc, sock = start(image, store)
            sock.close()
            try:
                time.sleep(2.5)

                def run(*words):
                    done = subprocess.run([client, *words], capture_output=True, text=True, timeout=120)
                    return done.returncode, done.stdout.strip()
                status, variant = run("request", port, "2")
                check("MSP client reads the firmware variant", status == 0 and variant == "4144464c", variant)
                status, unknown = run("request", port, "9")
                check("MSP client reports a refused request", status == 0 and unknown == "refused", unknown)
                status, dump = run("dump", port)
                lines = dump.splitlines()
                check("MSP client's dump gets a reply or a refusal for every read command",
                      status == 0 and len(lines) > 50 and "MSP_API_VERSION 1 000131" in lines
                      and not any(line.endswith("no reply") for line in lines), repr(lines[:3]))
                status, nothing = run("request", "tcp:127.0.0.1:1", "1")
                check("MSP client fails on a port it cannot open", status == 1 and nothing == "", nothing)
            finally:
                stop(proc)
            ends = restore_ends(client, work)
            # The client's backup, restore and comparison through the image's command line. A backup and a
            # restore each end the image, as an exit and a save do, so each runs against a fresh start.
            store = os.path.join(work, "backup.bin")

            def tool(*words):
                proc, sock = start(image, store)
                sock.close()
                try:
                    time.sleep(2.5)
                    done = subprocess.run([client, *words], capture_output=True, text=True, timeout=180)
                    try:
                        proc.wait(timeout=10)
                    except subprocess.TimeoutExpired:
                        return done.returncode, done.stdout, done.stderr + "(the image did not end)"
                    return done.returncode, done.stdout, done.stderr
                finally:
                    stop(proc)

            def kept(name, text):
                full = os.path.join(work, name)
                with open(full, "w") as out:
                    out.write(text)
                return full

            def compared(one, other):
                done = subprocess.run([client, "diff", one, other], capture_output=True, text=True, timeout=60)
                return done.returncode, done.stdout.splitlines()
            status, first, errors = tool("backup", port)
            lines = first.splitlines()
            check("MSP client's backup is the command line's list of changed settings",
                  status == 0 and "defaults nosave" in lines and lines[-1:] == ["save"] and "###" not in first
                  and not any(line.startswith("diff all") for line in lines), repr((status, lines[:3], errors)))
            changes = ("# a change\nset craft_name = TOOLTEST\n\naux 0 0 0 1700 2100 0 0\n"
                       "profile 1\nset p_roll = 51\n")
            status, said, errors = tool("restore", port, kept("changes.txt", changes))
            check("MSP client's restore sends a file's lines and saves",
                  status == 0 and said == "restored 4 lines and saved\n", repr((status, said, errors)))
            status, second, errors = tool("backup", port)
            differs, found = compared(kept("first.txt", first), kept("second.txt", second))
            check("MSP client's comparison lists the restored changes",
                  status == 0 and differs == 1
                  and found == ["+ aux 0 0 0 1700 2100 0 0", "~ profile: 0 -> 1", "+ profile 1: set p_roll = 51",
                                "+ set craft_name = TOOLTEST"], repr((status, differs, found)))
            status, said, errors = tool("restore", port, kept("first.txt", first))
            again, third, _ = tool("backup", port)
            differs, found = compared(kept("first.txt", first), kept("third.txt", third))
            check("MSP client's restore of a backup brings its configuration back",
                  status == 0 and again == 0 and differs == 0 and found == [] and third == first,
                  repr((status, said, errors, differs, found)))
            status, said, errors = tool("restore", port, kept("bad.txt", "set craft_name = OTHER\nset no_such = 1\n"))
            check("MSP client's restore reports a refused line and saves nothing",
                  status == 1 and said == "" and "set no_such = 1" in errors
                  and "1 of 2 lines failed; nothing saved" in errors, repr((status, said, errors)))
            status, fourth, errors = tool("backup", port)
            check("refused restore leaves the configuration as it was", status == 0 and fourth == first, errors)
            status, whole, errors = tool("backup", port, "all")
            lines = whole.splitlines()
            check("MSP client's whole backup lists settings at their defaults",
                  status == 0 and len(lines) > 500 and "set craft_name = -" in lines
                  and "set craft_name = -" not in first.splitlines(), repr((status, len(lines), errors)))

            for name, end in ends:
                check(name, *end.result(timeout=90))
        else:
            print("SKIP the checks of the MSP client: tools/msp is not built")


# The parts and the runs of each in their order. A check group listed here starts from stores of its own, so it can go
# in any part.
PARTS = {"1": (Checks.first_store, Checks.first_store_storage),
         "2": (Checks.sensors_and_plans,),
         "3": (Checks.telemetry, rtc6705_checks, joystick_checks, attitude_rate_checks, status_led_checks,
               boot_beep_checks, board_problem_checks, small_angle_save_checks, meter_read_checks, pid_disarm_checks,
               camera_angle_checks, beep_request_checks, crsf_sensor_checks),
         "4": (Checks.displays,),
         "5": (nand_flash_checks, failure_mode_checks, hott_checks, hott_menu_checks, menu_live_config_checks,
               menu_storage_checks, menu_transmitter_checks, menu_device_page_checks, gyro_chip_checks,
               board_gyro_checks, acc_zero_restart_checks, ppm_checks, pwm_checks, gyro_clock_checks,
               baro_chip_checks, compass_rate_checks, bus_pin_checks, pin_setting_checks)}


def main():
    if len(sys.argv) not in (2, 3) or len(sys.argv) == 3 and sys.argv[2] not in PARTS:
        raise SystemExit(__doc__)
    image = os.path.abspath(sys.argv[1])
    global features
    features = build_features(image)
    for part in [sys.argv[2]] if len(sys.argv) == 3 else sorted(PARTS):
        with tempfile.TemporaryDirectory() as work:
            for run in PARTS[part]:
                run(image, work)
    print(f"host smoke: {'all checks passed' if not failures else str(len(failures)) + ' failed'}")
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
