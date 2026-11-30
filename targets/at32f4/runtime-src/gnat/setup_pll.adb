--  The AT32F435's clocks at start-up: the LDO at 1.3 V, the flash clock at a
--  third of the system clock, the internal oscillator as system clock while
--  the clock controller resets, the crystal, the PLL from it, the buses at
--  full and half speed, and the switch to the PLL in auto step mode.

pragma Suppress (All_Checks);

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;

procedure Setup_Pll is

   CRM   : constant := 16#4002_3800#;
   PWC   : constant := 16#4000_7000#;
   FLASH : constant := 16#4002_3C00#;

   CRM_CTRL   : Unsigned_32
     with Volatile, Import, Address => System'To_Address (CRM + 16#00#);
   CRM_PLLCFG : Unsigned_32
     with Volatile, Import, Address => System'To_Address (CRM + 16#04#);
   CRM_CFG    : Unsigned_32
     with Volatile, Import, Address => System'To_Address (CRM + 16#08#);
   CRM_CLKINT : Unsigned_32
     with Volatile, Import, Address => System'To_Address (CRM + 16#0C#);
   CRM_APB1EN : Unsigned_32
     with Volatile, Import, Address => System'To_Address (CRM + 16#40#);
   CRM_MISC1  : Unsigned_32
     with Volatile, Import, Address => System'To_Address (CRM + 16#A0#);
   CRM_MISC2  : Unsigned_32
     with Volatile, Import, Address => System'To_Address (CRM + 16#A4#);
   PWC_LDOOV  : Unsigned_32
     with Volatile, Import, Address => System'To_Address (PWC + 16#10#);
   FLASH_DIVR : Unsigned_32
     with Volatile, Import, Address => System'To_Address (FLASH + 16#60#);

   HICKEN    : constant Unsigned_32 := 2 ** 0;
   HICKSTBL  : constant Unsigned_32 := 2 ** 1;
   HEXTEN    : constant Unsigned_32 := 2 ** 16;
   HEXTSTBL  : constant Unsigned_32 := 2 ** 17;
   PLLEN     : constant Unsigned_32 := 2 ** 24;
   PLLSTBL   : constant Unsigned_32 := 2 ** 25;
   PWCEN     : constant Unsigned_32 := 2 ** 28;
   Auto_Step : constant Unsigned_32 := 2#11# * 2 ** 4;
   Half      : constant Unsigned_32 := 2#100#;

begin
   CRM_APB1EN := CRM_APB1EN or PWCEN;
   PWC_LDOOV := (PWC_LDOOV and not 2#111#) or 2#001#;
   FLASH_DIVR := (FLASH_DIVR and not 2#11#) or 2#01#;

   CRM_CTRL := CRM_CTRL or HICKEN;
   loop
      exit when (CRM_CTRL and HICKSTBL) /= 0;
   end loop;
   CRM_CFG := CRM_CFG and not 2#11#;
   loop
      exit when (CRM_CFG and 2#1100#) = 0;
   end loop;
   CRM_CTRL := CRM_CTRL and not 16#010D_0000#;
   CRM_CFG := 0;
   CRM_PLLCFG := 16#0003_3002#;
   CRM_MISC1 := 0;
   CRM_CLKINT := 16#009F_0000#;

   CRM_CTRL := CRM_CTRL or HEXTEN;
   loop
      exit when (CRM_CTRL and HEXTSTBL) /= 0;
   end loop;

   CRM_PLLCFG := Unsigned_32 (PLL_MS) or Unsigned_32 (PLL_NS) * 2 ** 6
     or Unsigned_32 (PLL_FR) * 2 ** 16 or 2 ** 22;
   CRM_CTRL := CRM_CTRL or PLLEN;
   loop
      exit when (CRM_CTRL and PLLSTBL) /= 0;
   end loop;

   CRM_CFG := (CRM_CFG
               and not (2#1111# * 2 ** 4 or 2#111# * 2 ** 10
                        or 2#111# * 2 ** 13))
     or Half * 2 ** 10 or Half * 2 ** 13;

   CRM_MISC2 := (CRM_MISC2 and not Auto_Step) or Auto_Step;
   CRM_CFG := (CRM_CFG and not 2#11#) or 2#10#;
   loop
      exit when (CRM_CFG and 2#1100#) = 2#1000#;
   end loop;
   CRM_MISC2 := CRM_MISC2 and not Auto_Step;

   CRM_MISC2 := (CRM_MISC2 and not (2#1111# * 2 ** 12)) or 16#B# * 2 ** 12;
end Setup_Pll;
