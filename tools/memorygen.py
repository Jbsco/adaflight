#!/usr/bin/env python3
"""Generate the memory layout of a board's image from its MCU.

usage: memorygen.py <configs dir> <board name> <output .ld> [NAME=VALUE ...]

The layout keeps flash sector 0 as its own region for the vector table and the code beside it, sector 1 for the
configuration store, and the rest of the code from sector 2. That code region is declared longer than its flash
by a measuring allowance, so an image past its flash still links and its build names its size; __flash_size is
the flash the code has, and target.do checks an image against it. The main RAM and the core coupled memory follow the
MCU, and an STM32F7 or STM32H7 adds its instruction tightly coupled memory. An STM32H7 also adds its D2 RAM for
DMA buffers, since its DMA does not reach the data tightly coupled memory. The crate's linker script
includes the output, and the Ada package adaflight-stm32-memory.ads beside it gives the code the configuration
sector, the bootloader and the unique identifier's addresses.

Defines given as NAME=VALUE change a board's own defines for its PID loop divider's floor, as they do for boardgen.py.

An STM32H730 board's boot loader runs the image in place from external flash at 0x90100000. Its layout keeps the
same regions there, the configuration region past the 1 MB image, and __exst_image_size names the image's length,
whose last 16 bytes target.do fills with the image's MD5 hash.
"""
import re
import sys
from pathlib import Path

sys.dont_write_bytecode = True
from boardgen import config_defines, find_config, one_gyro_by_dma  # noqa: E402

# Sector 0 and 1 sizes, the code's start and size, the main RAM and the core coupled memory (none on an
# STM32F411 or STM32F446, whose sections alias the main RAM), then the system memory bootloader's, the unique
# identifier's and the ADC calibration words' addresses.
LAYOUTS = {
    "STM32F405": ("16K", "0x08004000", "16K", "0x08008000", "992K", "0x20000000", "128K", "0x10000000", "64K",
                  "16#1FFF_0000#", "16#1FFF_7A10#", "16#1FFF_7A2A#"),
    "STM32F411": ("16K", "0x08004000", "16K", "0x08008000", "480K", "0x20000000", "128K", "0x20000000", "0K",
                  "16#1FFF_0000#", "16#1FFF_7A10#", "16#1FFF_7A2A#"),
    "STM32F446": ("16K", "0x08004000", "16K", "0x08008000", "480K", "0x20000000", "128K", "0x20000000", "0K",
                  "16#1FFF_0000#", "16#1FFF_7A10#", "16#1FFF_7A2A#"),
    "STM32F722": ("16K", "0x08004000", "16K", "0x08008000", "480K", "0x20010000", "192K", "0x20000000", "64K",
                  "16#1FF0_0000#", "16#1FF0_7A10#", "16#1FF0_7A2A#"),
    "STM32F745": ("32K", "0x08008000", "32K", "0x08010000", "960K", "0x20010000", "256K", "0x20000000", "64K",
                  "16#1FF0_0000#", "16#1FF0_F420#", "16#1FF0_F44A#"),
    "STM32F746": ("32K", "0x08008000", "32K", "0x08010000", "960K", "0x20010000", "256K", "0x20000000", "64K",
                  "16#1FF0_0000#", "16#1FF0_F420#", "16#1FF0_F44A#"),
    "STM32H743": ("128K", "0x08020000", "128K", "0x08040000", "1792K", "0x24000000", "512K", "0x20000000", "128K",
                  "16#1FF0_9800#", "16#1FF1_E800#", "16#1FF1_E860#"),
    "STM32H730": ("64K", "0x90200000", "8K", "0x90110000", "959K", "0x24000000", "320K", "0x20000000", "128K",
                  "16#1FF0_9800#", "16#1FF1_E800#", "16#1FF1_E860#"),
    "AT32F435G": ("16K", "0x08004000", "16K", "0x08008000", "992K", "0x20000000", "192K", "0x20000000", "0K",
                  "16#1FFF_0000#", "16#1FFF_F7E8#", "0"),
    "AT32F435M": ("16K", "0x08004000", "16K", "0x08008000", "4000K", "0x20000000", "192K", "0x20000000", "0K",
                  "16#1FFF_0000#", "16#1FFF_F7E8#", "0"),
}

# Where an image starts when not at the internal flash's start, and the image's length its boot loader hashes.
IMAGE_BASES = {"STM32H730": ("0x90100000", "1024K")}

# The D2 RAM of each STM32H7.
D2_RAM = {"STM32H743": "256K", "STM32H730": "32K"}


# The core clock and the two peripheral bus clocks, as the run-time library sets them (tools/runtimegen.py).
CLOCKS = {"STM32F405": (168_000_000, 42_000_000, 84_000_000), "STM32F411": (96_000_000, 24_000_000, 48_000_000),
          "STM32F446": (168_000_000, 42_000_000, 84_000_000),
          "STM32F722": (216_000_000, 54_000_000, 108_000_000), "STM32F745": (216_000_000, 54_000_000, 108_000_000),
          "STM32F746": (216_000_000, 54_000_000, 108_000_000), "STM32H743": (400_000_000, 100_000_000, 100_000_000),
          "STM32H730": (520_000_000, 130_000_000, 130_000_000),
          "AT32F435G": (288_000_000, 144_000_000, 144_000_000), "AT32F435M": (288_000_000, 144_000_000, 144_000_000)}


# Peripheral addresses and clock enables that move between MCU families, for adaflight-stm32-memory.ads: the reset and
# clock control registers the drivers write (peripheral bus resets and enables, the GPIO ports' clock enables, and
# the registers and bits that enable the DMA controllers, the USB OTG FS core and SYSCFG), peripheral bases, then the
# EXTI registers' offsets, then I2C4's base, clock enable and reset registers and enable bit.
# DMAMUX1_Base is 0 on families that select a stream's request in its control register.
MAP_F4_F7 = (("RCC_APB1_Reset", 0x4002_3820), ("RCC_APB2_Reset", 0x4002_3824), ("RCC_APB1_Enable", 0x4002_3840),
             ("RCC_APB2_Enable", 0x4002_3844), ("RCC_GPIO_Enable", 0x4002_3830), ("RCC_DMA_Enable", 0x4002_3830),
             ("DMA1_Enable_Bit", 21), ("RCC_USB_Enable", 0x4002_3834), ("USB_Enable_Bit", 7),
             ("RCC_SYSCFG_Enable", 0x4002_3844), ("SYSCFG_Enable_Bit", 14),
             ("GPIO_Base", 0x4002_0000), ("EXTI_Base", 0x4001_3C00), ("SYSCFG_Base", 0x4001_3800),
             ("DMA1_Base", 0x4002_6000), ("DMA2_Base", 0x4002_6400), ("DMAMUX1_Base", 0), ("OTG_FS_Base", 0x5000_0000),
             ("USB_Interrupt", 67),
             ("EXTI_IMR", 0x00), ("EXTI_EMR", 0x04), ("EXTI_RTSR", 0x08), ("EXTI_FTSR", 0x0C), ("EXTI_SWIER", 0x10),
             ("EXTI_PR", 0x14), ("I2C4_Base", 0x4000_6000), ("RCC_I2C4_Enable", 0x4002_3840),
             ("RCC_I2C4_Reset", 0x4002_3820), ("I2C4_Enable_Bit", 24))
MAP_H7 = (("RCC_APB1_Reset", 0x5802_4490), ("RCC_APB2_Reset", 0x5802_4498), ("RCC_APB1_Enable", 0x5802_44E8),
          ("RCC_APB2_Enable", 0x5802_44F0), ("RCC_GPIO_Enable", 0x5802_44E0), ("RCC_DMA_Enable", 0x5802_44D8),
          ("DMA1_Enable_Bit", 0), ("RCC_USB_Enable", 0x5802_44D8), ("USB_Enable_Bit", 27),
          ("RCC_SYSCFG_Enable", 0x5802_44F4), ("SYSCFG_Enable_Bit", 1),
          ("GPIO_Base", 0x5802_0000), ("EXTI_Base", 0x5800_0000), ("SYSCFG_Base", 0x5800_0400),
          ("DMA1_Base", 0x4002_0000), ("DMA2_Base", 0x4002_0400), ("DMAMUX1_Base", 0x4002_0800),
          ("OTG_FS_Base", 0x4008_0000), ("USB_Interrupt", 101), ("ADC3_Resolution_Bits", 16),
          ("EXTI_IMR", 0x80), ("EXTI_EMR", 0x84), ("EXTI_RTSR", 0x00), ("EXTI_FTSR", 0x04), ("EXTI_SWIER", 0x08),
          ("EXTI_PR", 0x88), ("I2C4_Base", 0x5800_1C00), ("RCC_I2C4_Enable", 0x5802_44F4),
          ("RCC_I2C4_Reset", 0x5802_449C), ("I2C4_Enable_Bit", 7))

# Entries an MCU sets apart from its family's map: an STM32H730's USB is OTG_HS on its full speed PHY, and its ADC3 a
# 12-bit converter. An AT32F435 keeps the F4 map but for its DMA controllers' bases and clock enable, and adds its
# flash page size.
MAP_CHANGES = {"STM32H730": {"OTG_FS_Base": 0x4004_0000, "USB_Enable_Bit": 25, "USB_Interrupt": 77,
                             "ADC3_Resolution_Bits": 12},
               "AT32F435G": {"DMA1_Enable_Bit": 22, "DMA1_Base": 0x4002_6400, "DMA2_Base": 0x4002_6600,
                             "Flash_Page_Size": 2048},
               "AT32F435M": {"DMA1_Enable_Bit": 22, "DMA1_Base": 0x4002_6400, "DMA2_Base": 0x4002_6600,
                             "Flash_Page_Size": 4096}}

# Pins that a pin command accepts, a bit for each pin of ports A to I. STM32H730: without its external flash pins.
# A board's TARGET_IO_PORT defines replace its microcontroller's masks.
ALL = 0xFFFF
PORT_PINS = {"STM32F405": (ALL,) * 6, "STM32F411": (ALL,) * 5, "STM32F446": (0x9FFF, 0xFFFB, 0x1FFF, 0x0004),
             "STM32F722": (ALL,) * 6, "STM32F745": (ALL,) * 6, "STM32F746": (ALL,) * 6, "STM32H743": (ALL,) * 9,
             "STM32H730": (ALL, 0xFFBB, ALL, 0xC7FF, 0xF87B, ALL, ALL, ALL),
             "AT32F435G": (ALL, ALL, ALL, ALL, 0, 0, 0, ALL), "AT32F435M": (ALL, ALL, ALL, ALL, 0, 0, 0, ALL)}


def port_pins(mcu: str, defines: dict) -> tuple:
    """A board's pin masks for ports A to I."""
    row = PORT_PINS[mcu] + (0,) * (9 - len(PORT_PINS[mcu]))
    return tuple(mask(defines.get(f"TARGET_IO_PORT{port}", str(value))) for port, value in zip("ABCDEFGHI", row))


def mask(text: str) -> int:
    """A mask's number from a define, such as 0xffff or (0xffff & ~(BIT(2)|BIT(10)))."""
    text = re.sub(r"\bBIT\s*\(\s*(\d+)\s*\)", r"(1<<\1)", text)
    if not re.fullmatch(r"[\s()~&|<\da-fA-FxX]+", text):
        raise SystemExit(f"memorygen: no pin mask in {text}")
    return eval(text) & ALL


def ada_number(value: int) -> str:
    if value < 0x1_0000:
        return str(value)
    digits = f"{value:08X}"
    return f"16#{digits[:4]}_{digits[4:]}#"


# The length a code region is declared with past its flash, so an image past its flash links and is measured.
ALLOWANCE = "512K"


def main() -> None:
    if len(sys.argv) < 4 or any("=" not in a for a in sys.argv[4:]):
        raise SystemExit(__doc__)
    configs, board, output = Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3])
    text = find_config(configs, board).read_text()
    m = re.search(r"^#define\s+FC_TARGET_MCU\s+(\w+)", text, re.M)
    mcu = m.group(1) if m else ""
    if mcu not in LAYOUTS:
        raise SystemExit(f"memorygen: no memory layout for the MCU {mcu or 'of ' + board}")
    s0, cfg, s1, code, code_len, ram, ram_len, ccm, ccm_len, boot, uid, cal = LAYOUTS[mcu]
    itcm = ("  itcm   (rwx) : ORIGIN = 0x00000000, LENGTH = 16K\n" if mcu.startswith("STM32F7")
            else "  itcm   (rwx) : ORIGIN = 0x00000000, LENGTH = 64K\n"
            f"  d2      (rw) : ORIGIN = 0x30000000, LENGTH = {D2_RAM.get(mcu)}\n" if mcu.startswith("STM32H7")
            else "")
    ccm_line = f"  ccm     (rw) : ORIGIN = {ccm}, LENGTH = {ccm_len}\n" if ccm_len != "0K" else ""
    aliases = ('REGION_ALIAS("ccm", sram12)\nREGION_ALIAS("ccm_da", sram12)\n' if ccm_len == "0K"
               else 'REGION_ALIAS("ccm_da", ccm)\n')
    stack = ("32K" if mcu in ("STM32F411", "STM32F446")
             else "36K" if mcu in ("STM32F405", "STM32F722") or mcu.startswith("AT32F435") else "40K")
    core_hz, apb1_hz, apb2_hz = CLOCKS[mcu]
    base, exst = IMAGE_BASES.get(mcu, ("0x08000000", None))
    exst_line = f"__exst_image_size = {exst};\n" if exst else ""
    out = f"""/* The memory layout of the {mcu}, generated by tools/memorygen.py for {board}. Do not edit. */
MEMORY
{{
  flash0  (rx) : ORIGIN = {base}, LENGTH = {s0}
  config   (r) : ORIGIN = {cfg}, LENGTH = {s1}
  flash   (rx) : ORIGIN = {code}, LENGTH = {code_len} + {ALLOWANCE}
  staging  (r) : ORIGIN = 0xC0000000, LENGTH = 1M
  sram12 (rwx) : ORIGIN = {ram}, LENGTH = {ram_len}
{ccm_line}{itcm}}}
{aliases}__stack_size = {stack};
__flash_size = {code_len};
{exst_line}"""
    output.parent.mkdir(parents=True, exist_ok=True)
    if not output.exists() or output.read_text() != out:
        output.write_text(out)
    changes = MAP_CHANGES.get(mcu, {})
    base = MAP_H7 if mcu.startswith("STM32H7") else MAP_F4_F7
    entries = [(name, changes.get(name, value)) for name, value in base]
    entries += [(name, value) for name, value in changes.items() if name not in dict(base)]
    entries += [(f"Port_{port}_Pins", value)
                for port, value in zip("ABCDEFGHI", port_pins(mcu, config_defines(text)))]
    width = max(len(name) for name, _ in entries)
    peripherals = "\n".join(f"   {name.ljust(width)} : constant := {ada_number(value)};" for name, value in entries)
    ada = output.parent / "adaflight-stm32-memory.ads"
    pin_chip = "STM32H7" if mcu.startswith("STM32H7") else "AT32F435" if mcu.startswith("AT32F435") \
        else {"STM32F746": "STM32F745"}.get(mcu, mcu)
    text_ada = f"""--  The {mcu}'s memory as the code reads it, generated by tools/memorygen.py for {board}.
--  Do not edit.
with Adaflight.I2C_Pins;
package Adaflight.STM32.Memory is
   --  The configuration store at the start of flash sector 1, which the
   --  image's layout keeps free.
   Config_Sector      : constant := 1;
   Config_Address     : constant := 16#{int(cfg, 16):08X}#;
   Config_Size        : constant := 8_192;
   --  The system memory bootloader's vector table and the unique identifier.
   Bootloader_Address : constant := {boot};
   UID_Address        : constant := {uid};
   --  The ADC's reference and temperature calibration words.
   Calibration_Address : constant := {cal};
   --  The identifier stored with the configuration.
   Board_Identifier    : constant String := "{mcu[5:]}";
   --  The microcontroller's rows in the pin tables.
   Pin_Chip            : constant Adaflight.I2C_Pins.Chip := Adaflight.I2C_Pins.{pin_chip};
   --  Peripheral addresses and clock enables that differ between MCU families.
{peripherals}
end Adaflight.STM32.Memory;
"""
    if not ada.exists() or ada.read_text() != text_ada:
        ada.write_text(text_ada)
    # An STM32F4 has time for its other tasks at the gyro rate where one gyro is read by DMA.
    defines = config_defines(text) | dict(a.split("=", 1) for a in sys.argv[4:])
    pid_denom_floor = 2 if mcu.startswith("STM32F4") and not one_gyro_by_dma(defines) else 1
    clocks = output.parent / "adaflight-stm32-clocks.ads"
    text_clocks = f"""--  The {mcu}'s clocks as the board crate's drivers read them, generated by tools/memorygen.py
--  for {board}. Do not edit.
package Adaflight.STM32.Clocks is
   Core_Hz : constant := {core_hz:_};
   APB1_Hz : constant := {apb1_hz:_};
   APB2_Hz : constant := {apb2_hz:_};
   --  The smallest default of the PID loop's divider of the gyro rate.
   PID_Denom_Floor : constant := {pid_denom_floor};
   --  Whether bidirectional DShot runs at DShot300 at most and at half an 8 kHz gyro rate.
   Limits_DShot_Telemetry : constant Boolean := {mcu.startswith(("STM32F4", "STM32F7", "STM32G4"))};
   --  Whether the processor selects the source of its clock, which the status reports then.
   Selects_Source : constant Boolean := {mcu.startswith(("STM32F4", "STM32G4"))};
   --  Whether the MCU has timer 8, which can pace bit-banged DShot ports.
   Has_TIM8 : constant Boolean := {mcu != "STM32F411"};
end Adaflight.STM32.Clocks;
"""
    if not clocks.exists() or clocks.read_text() != text_clocks:
        clocks.write_text(text_clocks)


if __name__ == "__main__":
    main()
