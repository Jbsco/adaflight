package body Adaflight.STM32.DMA is
   use Adaflight.STM32.Timers;

   PL      : constant array (Level) of Unsigned_32 := (0, 2 ** 16, 2 * 2 ** 16, 3 * 2 ** 16);
   PSIZE   : constant array (Data_Size) of Unsigned_32 := (0, 2 ** 11, 2 ** 12);
   MSIZE   : constant array (Data_Size) of Unsigned_32 := (0, 2 ** 13, 2 ** 14);
   TCIE    : constant Unsigned_32 := 2 ** 4;
   CIRC    : constant Unsigned_32 := 2 ** 8;

   procedure Enable (S : Stream) renames Timers.Enable_DMA;

   procedure Clear_Flags (S : Stream) renames Timers.Clear_Flags;

   procedure Stop (S : Stream; Spins : Positive; Stopped : out Boolean) is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      R.CR := R.CR and not EN;
      Stopped := False;
      for Spin in 1 .. Spins loop
         if (R.CR and EN) = 0 then
            Stopped := True;
            exit;
         end if;
      end loop;
   end Stop;

   procedure Stop (S : Stream; Spins : Positive) is
      Stopped : Boolean;
      pragma Unreferenced (Stopped);
   begin
      Stop (S, Spins, Stopped);
   end Stop;

   procedure Halt (S : Stream) is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      R.CR := R.CR and not EN;
   end Halt;

   procedure Reset (S : Stream) is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      R.CR := 0;
      R.NDTR := 0;
      R.PAR := 0;
      R.M0AR := 0;
      R.M1AR := 0;
      R.FCR := 16#21#;
   end Reset;

   procedure Configure (S : Stream; Form : Setup; Count : Natural; Peripheral : Unsigned_32; Memory : Unsigned_32)
   is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      R.CR := Request_Bits (S) or PL (Form.Priority) or MSIZE (Form.Memory_Size) or PSIZE (Form.Peripheral_Size)
        or (if Form.Memory_Increment then MINC else 0) or (if Form.Circular then CIRC else 0)
        or (if Form.Toward = To_Peripheral then DIR_M2P else 0) or (if Form.Complete_IRQ then TCIE else 0);
      R.FCR := (if Form.FIFO then DMDIS else 0);
      R.NDTR := Unsigned_32 (Count);
      R.PAR := Peripheral;
      R.M0AR := Memory;
   end Configure;

   procedure Start (S : Stream) is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      R.CR := R.CR or EN;
   end Start;

   procedure Set_Count (S : Stream; Count : Natural) is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      R.NDTR := Unsigned_32 (Count);
   end Set_Count;

   function Running (S : Stream) return Boolean is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      return (R.CR and EN) /= 0;
   end Running;

   function Remaining (S : Stream) return Natural is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      return Natural (R.NDTR and 16#FFFF#);
   end Remaining;

end Adaflight.STM32.DMA;
