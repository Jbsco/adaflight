using System;
using Antmicro.Renode.Core;
using Antmicro.Renode.Peripherals.Bus;
using Antmicro.Renode.Peripherals.Timers;
using Antmicro.Renode.Time;

namespace Antmicro.Renode.Peripherals.UART
{
    // An STM32F4 UART with a CRSF receiver on its line: a channel frame every 2 ms while Active, its bytes at 420000
    // baud. A byte that arrives while the last one is unread is lost and sets the overrun flag, which a status read and
    // then a data read clear. The transmitter is always empty.
    public class CRSFReceiver : IDoubleWordPeripheral, IKnownSize
    {
        public CRSFReceiver(IMachine machine)
        {
            IRQ = new GPIO();
            var line = new LimitTimer(machine.ClockSource, 42000, this, "byte", 1, Direction.Descending, true,
                WorkMode.Periodic, true);
            line.LimitReached += Tick;
            Reset();
        }

        public long Size => 0x100;

        public GPIO IRQ { get; }

        public bool Active { get; set; }

        // Bytes that data reads took, bytes lost to an overrun, and frames sent.
        public ulong Taken { get; private set; }

        public ulong Lost { get; private set; }

        public ulong Sent { get; private set; }

        // Two bytes, of which the second arrives between the status read that shows the first and the data read that
        // takes it. The overrun flag then stays with no byte to read.
        public void Overrun()
        {
            late = true;
            Receive(0);
        }

        public void Reset()
        {
            Array.Clear(control, 0, control.Length);
            waiting = late = overrun = shown = false;
            Taken = Lost = Sent = 0;
            position = 0;
            Fill();
            Update();
        }

        public uint ReadDoubleWord(long offset)
        {
            if(offset == Status)
            {
                var status = Empty | (waiting ? NotEmpty : 0) | (overrun ? Overran : 0);
                shown = overrun;
                if(waiting && late)
                {
                    late = false;
                    Lose();
                }
                Update();
                return status;
            }
            if(offset == Data)
            {
                Taken += waiting ? 1u : 0u;
                waiting = false;
                overrun = overrun && !shown;
                shown = false;
                Update();
                return data;
            }
            return offset < 4 * control.Length ? control[offset / 4] : 0;
        }

        public void WriteDoubleWord(long offset, uint value)
        {
            if(offset > Data && offset < 4 * control.Length)
            {
                control[offset / 4] = value;
                Update();
            }
        }

        private void Tick()
        {
            if(!Active)
            {
                return;
            }
            if(position < frame.Length)
            {
                Receive(frame[position]);
            }
            position++;
            if(position == TicksPerFrame)
            {
                position = 0;
                Sent++;
                Fill();
            }
        }

        private void Receive(byte value)
        {
            if((control[Control1] & Listening) != Listening)
            {
                return;
            }
            if(waiting)
            {
                Lose();
            }
            else
            {
                data = value;
                waiting = true;
            }
            Update();
        }

        private void Lose()
        {
            overrun = true;
            Lost++;
        }

        private void Update()
        {
            var enabled = control[Control1];
            IRQ.Set(((enabled & NotEmpty) != 0 && (waiting || overrun)) || (enabled & TransmitEmpty) != 0);
        }

        // Centred sticks, a low throttle and low switches. Roll moves a little with each frame.
        private void Fill()
        {
            Array.Clear(frame, 0, frame.Length);
            frame[0] = 0xC8;
            frame[1] = 24;
            frame[2] = 0x16;
            var bit = 0;
            for(var channel = 0; channel < 16; channel++)
            {
                var width = channel == 0 ? 1500 + (int)(Sent % 5) : channel == 1 || channel == 3 ? 1500 : 1000;
                var raw = (int)Math.Round((width - 988) * 1639 / 1024.0) + 172;
                for(var b = 0; b < 11; b++, bit++)
                {
                    frame[3 + bit / 8] |= (byte)(((raw >> b) & 1) << (bit % 8));
                }
            }
            var crc = 0;
            for(var i = 2; i < 25; i++)
            {
                crc ^= frame[i];
                for(var b = 0; b < 8; b++)
                {
                    crc = ((crc << 1) ^ ((crc & 0x80) != 0 ? 0xD5 : 0)) & 0xFF;
                }
            }
            frame[25] = (byte)crc;
        }

        private const int TicksPerFrame = 84;
        private const long Status = 0x00;
        private const long Data = 0x04;
        private const int Control1 = 3;
        private const uint Overran = 1 << 3;
        private const uint NotEmpty = 1 << 5;
        private const uint TransmitEmpty = 1 << 7;
        private const uint Empty = 3 << 6;
        private const uint Listening = 1 << 13 | 1 << 2;

        private readonly uint[] control = new uint[7];
        private readonly byte[] frame = new byte[26];
        private int position;
        private byte data;
        private bool waiting;
        private bool late;
        private bool overrun;
        private bool shown;
    }
}
