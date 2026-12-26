#!/usr/bin/env python3
"""Generate a board's run-time library from a toolchain runtime.

usage: runtimegen.py <configs dir> <board name> <output dir>

A board's runtime is a copy of a toolchain runtime in the output directory, built with that runtime's own build
script. An STM32F4 board's copy is of light-tasking-stm32f4, and an STM32F7 board's of light-tasking-stm32f746disco.
Its board parameters get four values: the board's crystal (SYSTEM_HSE_MHZ in its config.h, 8 when unset), the MCU's
system clock, the flash latency that speed needs and the PLL divisors that give the USB its 48 MHz.

An STM32H743 or STM32H730 board's runtime starts from the same F7 copy. targets/stm32h7/runtime-src replaces its
clock setup and MCU parameters, and H7_MCUS gives its interrupt names and vector table. Its start-up leaves the
caches to the image, since the F7 copy finds the MCU by a register that an H7 has elsewhere.

In each vector table the external interrupt lines' vectors name the image's own entry, adaflight_exti_trap, and each
UART's vector an entry of its own, adaflight_uart1_trap to adaflight_uart6_trap. Each DMA stream's vector points to
adaflight_motor_trap.

A copy whose stamp names the same source, parameters, replacements and generator is kept, so a build regenerates
nothing. The toolchain is found through arm-eabi-gcc on the path.
"""
import hashlib
import re
import shutil
import subprocess
import sys
from pathlib import Path

sys.dont_write_bytecode = True
from boardgen import find_config  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
H7_SOURCES = ROOT / "targets" / "stm32h7" / "runtime-src"

# By MCU: the toolchain runtime, the system clock, the flash latency, and the PLL's P and Q divisors. An AT32F435's
# last two are its PLL's MS divider and its FR code, the output divided by 2 ** FR.
PARAMETERS = {"STM32F405": ("light-tasking-stm32f4", 168_000_000, 5, 2, 7),
              "STM32F411": ("light-tasking-stm32f4", 96_000_000, 3, 4, 8),
              "STM32F446": ("light-tasking-stm32f4", 168_000_000, 5, 2, 7),
              "STM32F722": ("light-tasking-stm32f746disco", 216_000_000, 7, 2, 9),
              "STM32F745": ("light-tasking-stm32f746disco", 216_000_000, 7, 2, 9),
              "STM32F746": ("light-tasking-stm32f746disco", 216_000_000, 7, 2, 9),
              "STM32H743": ("light-tasking-stm32f746disco", 400_000_000, 2, 2, 8),
              "STM32H730": ("light-tasking-stm32f746disco", 520_000_000, 3, 1, 4),
              "AT32F435G": ("light-tasking-stm32f4", 288_000_000, 1, 1, 1),
              "AT32F435M": ("light-tasking-stm32f4", 288_000_000, 1, 1, 1)}

# The STM32H743's interrupts, number and name, as RM0433 numbers them; numbers not listed are reserved.
INTERRUPTS_H743 = """
    0 WWDG 1 PVD_AVD 2 TAMP_STAMP 3 RTC_WKUP 4 FLASH 5 RCC 6 EXTI0 7 EXTI1 8 EXTI2 9 EXTI3 10 EXTI4 11
    DMA1_Stream0 12 DMA1_Stream1 13 DMA1_Stream2 14 DMA1_Stream3 15 DMA1_Stream4 16 DMA1_Stream5 17
    DMA1_Stream6 18 ADC 19 FDCAN1_IT0 20 FDCAN2_IT0 21 FDCAN1_IT1 22 FDCAN2_IT1 23 EXTI9_5 24 TIM1_BRK 25
    TIM1_UP 26 TIM1_TRG_COM 27 TIM1_CC 28 TIM2 29 TIM3 30 TIM4 31 I2C1_EV 32 I2C1_ER 33 I2C2_EV 34 I2C2_ER 35
    SPI1 36 SPI2 37 USART1 38 USART2 39 USART3 40 EXTI15_10 41 RTC_Alarm 43 TIM8_BRK_TIM12 44 TIM8_UP_TIM13 45
    TIM8_TRG_COM_TIM14 46 TIM8_CC 47 DMA1_Stream7 48 FMC 49 SDMMC1 50 TIM5 51 SPI3 52 UART4 53 UART5 54
    TIM6_DAC 55 TIM7 56 DMA2_Stream0 57 DMA2_Stream1 58 DMA2_Stream2 59 DMA2_Stream3 60 DMA2_Stream4 61 ETH 62
    ETH_WKUP 63 FDCAN_CAL 68 DMA2_Stream5 69 DMA2_Stream6 70 DMA2_Stream7 71 USART6 72 I2C3_EV 73 I2C3_ER 74
    OTG_HS_EP1_OUT 75 OTG_HS_EP1_IN 76 OTG_HS_WKUP 77 OTG_HS 78 DCMI 80 RNG 81 FPU 82 UART7 83 UART8 84 SPI4 85
    SPI5 86 SPI6 87 SAI1 88 LTDC 89 LTDC_ER 90 DMA2D 91 SAI2 92 QUADSPI 93 LPTIM1 94 CEC 95 I2C4_EV 96 I2C4_ER
    97 SPDIF_RX 98 OTG_FS_EP1_OUT 99 OTG_FS_EP1_IN 100 OTG_FS_WKUP 101 OTG_FS 102 DMAMUX1_OVR 103 HRTIM1_Master
    104 HRTIM1_TIMA 105 HRTIM1_TIMB 106 HRTIM1_TIMC 107 HRTIM1_TIMD 108 HRTIM1_TIME 109 HRTIM1_FLT 110
    DFSDM1_FLT0 111 DFSDM1_FLT1 112 DFSDM1_FLT2 113 DFSDM1_FLT3 114 SAI3 115 SWPMI1 116 TIM15 117 TIM16 118
    TIM17 119 MDIOS_WKUP 120 MDIOS 121 JPEG 122 MDMA 124 SDMMC2 125 HSEM1 127 ADC3 128 DMAMUX2_OVR 129
    BDMA_Channel0 130 BDMA_Channel1 131 BDMA_Channel2 132 BDMA_Channel3 133 BDMA_Channel4 134 BDMA_Channel5 135
    BDMA_Channel6 136 BDMA_Channel7 137 COMP 138 LPTIM2 139 LPTIM3 140 LPTIM4 141 LPTIM5 142 LPUART1 144 CRS
    145 ECC 146 SAI4 149 WAKEUP_PIN
"""
H7_INTERRUPT_COUNT = 150

# The STM32H730's interrupts, number and name, as RM0468 numbers them; numbers not listed are reserved.
INTERRUPTS_H730 = """
    0 WWDG 1 PVD_AVD 2 TAMP_STAMP 3 RTC_WKUP 4 FLASH 5 RCC 6 EXTI0 7 EXTI1 8 EXTI2 9 EXTI3 10 EXTI4 11
    DMA1_Stream0 12 DMA1_Stream1 13 DMA1_Stream2 14 DMA1_Stream3 15 DMA1_Stream4 16 DMA1_Stream5 17 DMA1_Stream6
    18 ADC 19 FDCAN1_IT0 20 FDCAN2_IT0 21 FDCAN1_IT1 22 FDCAN2_IT1 23 EXTI9_5 24 TIM1_BRK 25 TIM1_UP 26
    TIM1_TRG_COM 27 TIM1_CC 28 TIM2 29 TIM3 30 TIM4 31 I2C1_EV 32 I2C1_ER 33 I2C2_EV 34 I2C2_ER 35 SPI1 36 SPI2 37
    USART1 38 USART2 39 USART3 40 EXTI15_10 41 RTC_Alarm 43 TIM8_BRK_TIM12 44 TIM8_UP_TIM13 45 TIM8_TRG_COM_TIM14
    46 TIM8_CC 47 DMA1_Stream7 48 FMC 49 SDMMC1 50 TIM5 51 SPI3 52 UART4 53 UART5 54 TIM6_DAC 55 TIM7 56
    DMA2_Stream0 57 DMA2_Stream1 58 DMA2_Stream2 59 DMA2_Stream3 60 DMA2_Stream4 61 ETH 62 ETH_WKUP 63 FDCAN_CAL
    68 DMA2_Stream5 69 DMA2_Stream6 70 DMA2_Stream7 71 USART6 72 I2C3_EV 73 I2C3_ER 74 OTG_HS_EP1_OUT 75
    OTG_HS_EP1_IN 76 OTG_HS_WKUP 77 OTG_HS 78 DCMI_PSSI 79 CRYP 80 HASH_RNG 81 FPU 82 UART7 83 UART8 84 SPI4 85
    SPI5 86 SPI6 87 SAI1 88 LTDC 89 LTDC_ER 90 DMA2D 92 OCTOSPI1 93 LPTIM1 94 CEC 95 I2C4_EV 96 I2C4_ER 97
    SPDIF_RX 102 DMAMUX1_OVR 110 DFSDM1_FLT0 111 DFSDM1_FLT1 112 DFSDM1_FLT2 113 DFSDM1_FLT3 115 SWPMI1 116 TIM15
    117 TIM16 118 TIM17 119 MDIOS_WKUP 120 MDIOS 122 MDMA 124 SDMMC2 125 HSEM1 127 ADC3 128 DMAMUX2_OVR 129
    BDMA_Channel0 130 BDMA_Channel1 131 BDMA_Channel2 132 BDMA_Channel3 133 BDMA_Channel4 134 BDMA_Channel5 135
    BDMA_Channel6 136 BDMA_Channel7 137 COMP 138 LPTIM2 139 LPTIM3 140 LPTIM4 141 LPTIM5 142 LPUART1 144 CRS 145
    ECC 146 SAI4 147 DTS 149 WAKEUP_PIN 150 OCTOSPI2 151 OTFDEC1 152 OTFDEC2 153 FMAC 154 CORDIC 155 UART9 156
    USART10 157 I2C5_EV 158 I2C5_ER 159 FDCAN3_IT0 160 FDCAN3_IT1 161 TIM23 162 TIM24
"""

# The AT32F435's interrupts, number and name, as its start-up file lists them; numbers not listed are reserved.
INTERRUPTS_AT32 = """
    0 WWDT 1 PVM 2 TAMP_STAMP 3 ERTC_WKUP 4 FLASH 5 CRM 6 EXINT0 7 EXINT1 8 EXINT2 9 EXINT3 10 EXINT4 11
    EDMA_Stream1 12 EDMA_Stream2 13 EDMA_Stream3 14 EDMA_Stream4 15 EDMA_Stream5 16 EDMA_Stream6 17 EDMA_Stream7
    18 ADC1_2_3 19 CAN1_TX 20 CAN1_RX0 21 CAN1_RX1 22 CAN1_SE 23 EXINT9_5 24 TMR1_BRK_TMR9 25 TMR1_OVF_TMR10 26
    TMR1_TRG_HALL_TMR11 27 TMR1_CH 28 TMR2_GLOBAL 29 TMR3_GLOBAL 30 TMR4_GLOBAL 31 I2C1_EVT 32 I2C1_ERR 33
    I2C2_EVT 34 I2C2_ERR 35 SPI1 36 SPI2_I2S2EXT 37 USART1 38 USART2 39 USART3 40 EXINT15_10 41 ERTCAlarm 42
    OTGFS1_WKUP 43 TMR8_BRK_TMR12 44 TMR8_OVF_TMR13 45 TMR8_TRG_HALL_TMR14 46 TMR8_CH 47 EDMA_Stream8 48 XMC 49
    SDIO1 50 TMR5_GLOBAL 51 SPI3_I2S3EXT 52 UART4 53 UART5 54 TMR6_DAC_GLOBAL 55 TMR7_GLOBAL 56 DMA1_Channel1 57
    DMA1_Channel2 58 DMA1_Channel3 59 DMA1_Channel4 60 DMA1_Channel5 61 EMAC 62 EMAC_WKUP 63 CAN2_TX 64 CAN2_RX0
    65 CAN2_RX1 66 CAN2_SE 67 OTGFS1 68 DMA1_Channel6 69 DMA1_Channel7 71 USART6 72 I2C3_EVT 73 I2C3_ERR 76
    OTGFS2_WKUP 77 OTGFS2 78 DVP 81 FPU 82 UART7 83 UART8 84 SPI4 91 QSPI2 92 QSPI1 94 DMAMUX 102 SDIO2 103 ACC
    104 TMR20_BRK 105 TMR20_OVF 106 TMR20_TRG_HALL 107 TMR20_CH 108 DMA2_Channel1 109 DMA2_Channel2 110
    DMA2_Channel3 111 DMA2_Channel4 112 DMA2_Channel5 113 DMA2_Channel6 114 DMA2_Channel7
"""
AT32_SOURCES = ROOT / "targets" / "at32f4" / "runtime-src"

# By H7 MCU: its interrupts, their count, PLL1's R divisor, the voltage scale for its system clock, and its flash
# write delay: 2 for an AXI clock of 185 to 225 MHz, 3 above.
H7_MCUS = {"STM32H743": (INTERRUPTS_H743, H7_INTERRUPT_COUNT, 5, 1, 2),
           "STM32H730": (INTERRUPTS_H730, 163, 2, 0, 3)}

# Each MCU's interrupts and their count, for its vector table and interrupt names.
VECTORS = {mcu: values[:2] for mcu, values in H7_MCUS.items()} | {
    "AT32F435G": (INTERRUPTS_AT32, 115), "AT32F435M": (INTERRUPTS_AT32, 115)}

# Each vector that enters the image itself, by its exception number: a pattern of its name in the vector tables, and the
# entry its word names.
LINE_ENTRY = "adaflight_exti_trap"
OWN_VECTORS = {number: (f"EX(?:TI|INT){lines}", LINE_ENTRY) for number, lines in
               {22: "0", 23: "1", 24: "2", 25: "3", 26: "4", 39: "9_5", 56: "15_10"}.items()} | {
                   number: (name, f"adaflight_uart{name[-1]}_trap") for number, name in
                   {53: "USART1", 54: "USART2", 55: "USART3", 68: "UART4", 69: "UART5", 87: "USART6"}.items()}
MOTOR_ENTRY = "adaflight_motor_trap"
MOTOR_STREAMS = {27 + n: f"DMA1_Stream{n}" for n in range(7)} | {63: "DMA1_Stream7"} | {
    72 + n: f"DMA2_Stream{n}" for n in range(5)} | {79 + n: f"DMA2_Stream{n}" for n in range(5, 8)}
MOTOR_CHANNELS_AT32 = {71 + n: f"DMA1_Channel{n}" for n in range(1, 6)} | {
    84: "DMA1_Channel6", 85: "DMA1_Channel7"} | {123 + n: f"DMA2_Channel{n}" for n in range(1, 8)}


def toolchain_runtime(source_runtime: str) -> Path:
    gcc = shutil.which("arm-eabi-gcc")
    if not gcc:
        raise SystemExit("runtimegen: arm-eabi-gcc is not on the path; run under alr")
    root = Path(gcc).resolve().parent.parent
    runtime = root / "arm-eabi" / "lib" / "gnat" / source_runtime
    if not (runtime / "gnat" / "s-bbbopa.ads").exists():
        raise SystemExit(f"runtimegen: no {source_runtime} runtime under {root}")
    return runtime


def h7_pll(hse_hz: int, clock_hz: int, pllp: int) -> tuple:
    """PLL1's input divider, multiplier and input range for a VCO of clock_hz times pllp from the crystal."""
    vco = clock_hz * pllp
    for divm in range(63, 0, -1):
        ref = hse_hz / divm
        if hse_hz % divm == 0 and ref >= 2_000_000 and vco % (hse_hz // divm) == 0:
            return divm, vco // (hse_hz // divm), 1 if ref < 4_000_000 else 2 if ref < 8_000_000 else 3
    raise SystemExit(f"runtimegen: no PLL1 divider gives {vco} Hz from a {hse_hz} Hz crystal")


def h7_vectors(f7_handler: str, mcu: str) -> str:
    """The copied runtime's vector table with the MCU's interrupts in place of its own."""
    interrupts, count = VECTORS[mcu]
    names = dict(zip(map(int, interrupts.split()[0::2]), interrupts.split()[1::2]))
    lines = f7_handler.splitlines()
    start = lines.index("\t/* Cortex-M core interrupts */")
    last = max(i for i, line in enumerate(lines) if "__gnat_irq_trap" in line and "/*" in line)
    table = [f"\t.word __gnat_irq_trap        /* {16 + n} {names.get(n, 'reserved')} */"
             for n in range(count)]
    head = [f"/* The {mcu}'s vector table, generated by tools/runtimegen.py. */", "", "\t.syntax unified",
            "\t.cpu cortex-m4", "\t.thumb", "", "\t.text", "\t.globl __vectors", "\t.p2align 10", "__vectors:"]
    return "\n".join(head + lines[start:start + 17] + ["\t/* MCU interrupts */"] + table + [""]
                     + lines[lines.index("\t.text", last):]) + "\n"


def own_entries(handler: Path, mcu: str) -> None:
    """Names the image's own entry in the word of each vector of OWN_VECTORS and of the MCU's motor streams."""
    text = handler.read_text()
    motors = MOTOR_CHANNELS_AT32 if mcu.startswith("AT32") else MOTOR_STREAMS
    for number, (name, entry) in (OWN_VECTORS | {n: (name, MOTOR_ENTRY) for n, name in motors.items()}).items():
        word = rf"^(\s*\.word )__gnat_irq_trap(\s+/\* {number} {name}(?:_IRQ)? \*/)$"
        text, n = re.subn(word, rf"\g<1>{entry}\g<2>", text, flags=re.M)
        if n != 1:
            raise SystemExit(f"runtimegen: no vector {number} for {entry} in {handler}")
    handler.write_text(text)


def h7_names(mcu: str, aliases: str = "") -> str:
    """Ada.Interrupts.Names for the MCU, and each name the copied runtime's names give a number the MCU names."""
    interrupts = VECTORS[mcu][0]
    pairs = list(zip(map(int, interrupts.split()[0::2]), interrupts.split()[1::2]))
    named = {n for n, _ in pairs}
    own = {name for _, name in pairs}
    found = re.findall(r"^\s*(\w+)_Interrupt\s*:\s*constant\s+Interrupt_ID\s*:=\s*(\d+);", aliases, re.M)
    pairs += [(int(n), name) for name, n in found if int(n) in named and name not in own]
    width = max(len(name) for _, name in pairs) + len("_Interrupt")
    body = [f"   {(name + '_Interrupt').ljust(width)} : constant Interrupt_ID := {n};" for n, name in pairs]
    return "\n".join([f"--  The {mcu}'s interrupts by name, generated by tools/runtimegen.py.", "",
                      "package Ada.Interrupts.Names is", "", "   pragma Implementation_Defined;", "",
                      f"   {'Sys_Tick_Interrupt'.ljust(width)} : constant Interrupt_ID := -1;"] + body
                     + ["", "end Ada.Interrupts.Names;", ""])


def h7_runtime(out: Path, mcu: str, hse_hz: int, clock_hz: int, flash_latency: int, pllp: int, pllq: int) -> None:
    """Turns the F7 copy in out into the H7 MCU's runtime."""
    divm, divn, pll_range = h7_pll(hse_hz, clock_hz, pllp)
    count, pllr, scale, write_delay = H7_MCUS[mcu][1:]
    (out / "gnat" / "s-bbbopa.ads").write_text(f"""--  The {mcu} board parameters, generated by tools/runtimegen.py.

package System.BB.Board_Parameters is
   pragma No_Elaboration_Code_All;
   pragma Pure;

   Main_Clock_Frequency : constant := {clock_hz:_};
   HSE_Clock_Frequency  : constant := {hse_hz:_};
   FLASH_Latency        : constant := {flash_latency};
   Flash_Write_Delay    : constant := {write_delay};
   PLLP_Value           : constant := {pllp};
   PLLQ_Value           : constant := {pllq};
   PLL1_M               : constant := {divm};
   PLL1_N               : constant := {divn};
   PLL1_R               : constant := {pllr};
   PLL1_Range           : constant := {pll_range};
   Voltage_Scale        : constant := {scale};

end System.BB.Board_Parameters;
""")
    for source in sorted(H7_SOURCES.rglob("*.ad?")):
        shutil.copyfile(source, out / source.relative_to(H7_SOURCES))
    mcpa = out / "gnat" / "s-bbmcpa.ads"
    text = mcpa.read_text()
    if text.count("Number_Of_Interrupts : constant := 150;") != 1:
        raise SystemExit(f"runtimegen: the interrupt count not found once in {mcpa}")
    mcpa.write_text(text.replace("Number_Of_Interrupts : constant := 150;",
                                 f"Number_Of_Interrupts : constant := {count};"))
    (out / "gnat" / "s-bbmcpa.adb").unlink()
    handler = out / "gnarl" / "handler.S"
    handler.write_text(h7_vectors(handler.read_text(), mcu))
    (out / "gnarl" / "a-intnam.ads").write_text(h7_names(mcu))
    stm32 = out / "gnat" / "s-stm32.ads"
    text = stm32.read_text()
    sysclk = "subtype SYSCLK_Range is Integer range           1 .. 216_000_000;"
    if text.count(sysclk) != 1:
        raise SystemExit(f"runtimegen: the system clock range not found once in {stm32}")
    stm32.write_text(text.replace(sysclk, sysclk.replace("216_000_000", "550_000_000")))
    start = out / "gnat" / "start-common.S"
    text = start.read_text()
    check = "        ldr     r0, =MCU_ID_REG\n"
    if text.count(check) != 1:
        raise SystemExit(f"runtimegen: the MCU check not found once in {start}")
    start.write_text(text.replace(check, "        b       end\n" + check))


def at32_runtime(out: Path, mcu: str, hse_hz: int, clock_hz: int, pll_ms: int, pll_fr: int) -> None:
    """Turns the F4 copy in out into the AT32F435's runtime. Its PLL runs from its crystal at clock_hz. Clock setup
    and interrupt count come from targets/at32f4/runtime-src. Vector table and interrupt names are its own, with F4
    names for each number that both name, so F4 units attach the same vectors."""
    divider = 2 ** pll_fr
    if (clock_hz * pll_ms * divider) % hse_hz:
        raise SystemExit(f"runtimegen: no PLL multiplier gives {clock_hz} Hz from a {hse_hz} Hz crystal")
    (out / "gnat" / "s-bbbopa.ads").write_text(f"""--  The {mcu} board parameters, generated by tools/runtimegen.py.

package System.BB.Board_Parameters is
   pragma No_Elaboration_Code_All;
   pragma Pure;

   Main_Clock_Frequency : constant := {clock_hz:_};
   HSE_Clock_Frequency  : constant := {hse_hz:_};
   PLL_MS               : constant := {pll_ms};
   PLL_NS               : constant := {clock_hz * pll_ms * divider // hse_hz};
   PLL_FR               : constant := {pll_fr};

end System.BB.Board_Parameters;
""")
    for source in sorted(AT32_SOURCES.rglob("*.ad?")):
        shutil.copyfile(source, out / source.relative_to(AT32_SOURCES))
    (out / "gnat" / "s-bbmcpa.adb").unlink()
    handler = out / "gnarl" / "handler.S"
    handler.write_text(h7_vectors(handler.read_text(), mcu))
    names = out / "gnarl" / "a-intnam.ads"
    names.write_text(h7_names(mcu, names.read_text()))
    stm32 = out / "gnat" / "s-stm32.ads"
    text = stm32.read_text()
    sysclk = "subtype SYSCLK_Range is Integer range           1 .. 216_000_000;"
    if text.count(sysclk) != 1:
        raise SystemExit(f"runtimegen: the system clock range not found once in {stm32}")
    stm32.write_text(text.replace(sysclk, sysclk.replace("216_000_000", "288_000_000")))


def main() -> None:
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    configs, board, out = Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3])
    text = find_config(configs, board).read_text()
    m = re.search(r"^#define\s+SYSTEM_HSE_MHZ\s+(\d+)", text, re.M)
    hse_mhz = int(m.group(1)) if m else 8
    m = re.search(r"^#define\s+FC_TARGET_MCU\s+(\w+)", text, re.M)
    mcu = m.group(1) if m else ""
    if mcu not in PARAMETERS:
        raise SystemExit(f"runtimegen: no run-time parameters for the MCU {mcu or 'of ' + board}")
    source_runtime, clock_hz, flash_latency, pllp, pllq = PARAMETERS[mcu]
    source = toolchain_runtime(source_runtime)
    stamp = out / "adaflight-runtime.stamp"
    wanted = f"{source}\n{mcu}\n{hse_mhz}\n{clock_hz}\n{flash_latency}\n{pllp}\n{pllq}\n"
    sources = H7_SOURCES if mcu.startswith("STM32H7") else AT32_SOURCES if mcu.startswith("AT32") else None
    digest = hashlib.sha256(Path(__file__).read_bytes())
    for source_file in sorted(sources.rglob("*.ad?")) if sources else []:
        digest.update(source_file.read_bytes())
    wanted += digest.hexdigest() + "\n"
    if stamp.exists() and stamp.read_text() == wanted and (out / "adalib" / "libgnat.a").exists():
        return
    if out.exists():
        shutil.rmtree(out)
    shutil.copytree(source, out, symlinks=True)
    for sub in ("obj", "adalib"):
        shutil.rmtree(out / sub, ignore_errors=True)
    if mcu.startswith("STM32H7"):
        h7_runtime(out, mcu, hse_mhz * 1_000_000, clock_hz, flash_latency, pllp, pllq)
    elif mcu.startswith("AT32"):
        at32_runtime(out, mcu, hse_mhz * 1_000_000, clock_hz, pllp, pllq)
    else:
        params = out / "gnat" / "s-bbbopa.ads"
        p = params.read_text()
        for name, value in (("Main_Clock_Frequency", f"{clock_hz:_}"),
                            ("HSE_Clock_Frequency", f"{hse_mhz * 1_000_000:_}"), ("FLASH_Latency", str(flash_latency)),
                            ("PLLP_Value", str(pllp)), ("PLLQ_Value", str(pllq))):
            p, n = re.subn(rf"^(\s*{name}\s*:\s*constant\s*:=\s*)[0-9_]+;", rf"\g<1>{value};", p, flags=re.M)
            if n != 1:
                raise SystemExit(f"runtimegen: {name} not found once in {params}")
        params.write_text(p)
    own_entries(out / "gnarl" / "handler.S", mcu)
    subprocess.run([sys.executable, "build.py"], cwd=out, check=True,
                   stdout=subprocess.DEVNULL, stderr=subprocess.STDOUT)
    if not (out / "adalib" / "libgnat.a").exists():
        raise SystemExit("runtimegen: the runtime build left no library")
    stamp.write_text(wanted)


if __name__ == "__main__":
    main()
