--  The AT32F435's timer channels and DMA requests, generated from the
--  reference's tables. Its DMA multiplexer gives any channel any request,
--  so a DMA option names a channel, DMA1 channels 1 to 7 then DMA2's, and
--  its channel field is the device's request.
package body Adaflight.Timer_Tables with SPARK_Mode is

   type Timer_Channel_List is array (Positive range <>) of Timer_Channel;
   Channels : constant Timer_Channel_List (1 .. 109) :=
     ((16, 2, 1, False, 1), (17, 2, 2, False, 1), (18, 2, 3, False, 1), (19, 2, 4, False, 1), (21, 2, 1, False, 1),
      (31, 2, 1, False, 1), (16, 5, 1, False, 2), (17, 5, 2, False, 2), (18, 5, 3, False, 2), (19, 5, 4, False, 2),
      (22, 3, 1, False, 2), (23, 3, 2, False, 2), (21, 8, 1, True, 3), (23, 8, 1, True, 3), (23, 1, 1, True, 1),
      (24, 1, 1, False, 1), (25, 1, 2, False, 1), (26, 1, 3, False, 1), (27, 1, 4, False, 1), (18, 9, 1, False, 3),
      (19, 9, 2, False, 3), (22, 13, 1, False, 9), (23, 14, 1, False, 9), (32, 1, 2, True, 1), (33, 1, 3, True, 1),
      (34, 2, 4, False, 1), (35, 2, 2, False, 1), (40, 2, 1, False, 1), (41, 2, 2, False, 1), (42, 2, 3, False, 1),
      (43, 2, 4, False, 1), (45, 1, 1, True, 1), (46, 1, 2, True, 1), (47, 1, 3, True, 1), (32, 3, 3, False, 2),
      (33, 3, 4, False, 2), (34, 20, 1, False, 2), (36, 3, 1, False, 2), (37, 3, 2, False, 2),
      (38, 4, 1, False, 2), (39, 4, 2, False, 2), (40, 4, 3, False, 2), (41, 4, 4, False, 2), (43, 5, 4, False, 2),
      (44, 5, 1, False, 2), (32, 8, 2, True, 3), (33, 8, 3, True, 3), (46, 8, 2, True, 3), (47, 8, 3, True, 3),
      (40, 10, 1, False, 3), (41, 11, 1, False, 3), (46, 12, 1, False, 9), (47, 12, 2, False, 9),
      (50, 20, 2, False, 2), (54, 3, 1, False, 2), (55, 3, 2, False, 2), (56, 3, 3, False, 2),
      (57, 3, 4, False, 2), (58, 5, 2, False, 2), (59, 5, 3, False, 2), (52, 9, 1, False, 3), (53, 9, 2, False, 3),
      (54, 8, 1, False, 3), (55, 8, 2, False, 3), (56, 8, 3, False, 3), (57, 8, 4, False, 3), (60, 11, 1, True, 3),
      (76, 4, 1, False, 2), (77, 4, 2, False, 2), (78, 4, 3, False, 2), (79, 4, 4, False, 2), (81, 1, 2, True, 1),
      (88, 1, 1, True, 1), (89, 1, 1, False, 1), (90, 1, 2, True, 1), (91, 1, 2, False, 1), (92, 1, 3, True, 1),
      (93, 1, 3, False, 1), (94, 1, 4, False, 1), (83, 3, 1, False, 2), (84, 3, 2, False, 2), (85, 3, 3, False, 2),
      (86, 3, 4, False, 2), (85, 9, 1, False, 2), (86, 9, 2, False, 2), (81, 20, 4, False, 6),
      (82, 20, 1, False, 6), (83, 20, 2, False, 6), (84, 20, 1, True, 6), (85, 20, 2, True, 6),
      (86, 20, 3, True, 6), (98, 20, 3, False, 2), (99, 20, 4, False, 2), (100, 20, 1, True, 2),
      (101, 20, 2, True, 2), (102, 20, 4, False, 2), (108, 20, 1, False, 2), (109, 20, 2, False, 2),
      (110, 20, 3, False, 2), (111, 20, 4, False, 2), (102, 10, 1, False, 3), (103, 11, 1, False, 3),
      (104, 13, 1, False, 9), (105, 14, 1, False, 9), (112, 20, 1, True, 2), (113, 20, 2, True, 2),
      (114, 20, 3, True, 2), (130, 5, 1, False, 2), (131, 5, 2, False, 2));

   subtype Request is Natural range 0 .. 127;

   --  A timer channel's request.
   type Timer_Request is record
      Timer   : Timer_Number;
      Channel : Channel_Number;
      Code    : Request;
   end record;
   type Timer_Request_List is array (Positive range <>) of Timer_Request;
   Timer_Requests : constant Timer_Request_List (1 .. 28) :=
     ((1, 1, 42), (1, 2, 43), (1, 3, 44), (1, 4, 45), (2, 1, 56), (2, 2, 57), (2, 3, 58), (2, 4, 59), (3, 1, 61),
      (3, 2, 62), (3, 3, 63), (3, 4, 64), (4, 1, 67), (4, 2, 68), (4, 3, 69), (4, 4, 70), (5, 1, 72), (5, 2, 73),
      (5, 3, 74), (5, 4, 75), (8, 1, 49), (8, 2, 50), (8, 3, 51), (8, 4, 52), (20, 1, 86), (20, 2, 87),
      (20, 3, 88), (20, 4, 89));

   --  A peripheral device's request, the device counted from zero.
   type Peripheral_Request is record
      Which  : Peripheral;
      Device : Natural range 0 .. 15;
      Code   : Request;
   end record;
   type Peripheral_Request_List is array (Positive range <>) of Peripheral_Request;
   Peripheral_Requests : constant Peripheral_Request_List (1 .. 23) :=
     ((SPI_SDO, 0, 11), (SPI_SDI, 0, 10), (SPI_SDO, 1, 13), (SPI_SDI, 1, 12), (SPI_SDO, 2, 15), (SPI_SDI, 2, 14),
      (SPI_SDO, 3, 107), (SPI_SDI, 3, 106), (ADC, 0, 5), (ADC, 1, 36), (ADC, 2, 37), (UART_TX, 0, 25),
      (UART_RX, 0, 24), (UART_TX, 1, 27), (UART_RX, 1, 26), (UART_TX, 2, 29), (UART_RX, 2, 28), (UART_TX, 3, 31),
      (UART_RX, 3, 30), (UART_TX, 4, 33), (UART_RX, 4, 32), (UART_TX, 5, 115), (UART_RX, 5, 114));

   type Timer_List is array (Positive range <>) of Timer_Number;
   Timers : constant Timer_List (1 .. 15) := (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 20);

   type Pacer_List is array (Positive range <>) of Pacer_Channel;
   Pacers : constant Pacer_List (1 .. 8) :=
     ((8, 1, 0), (8, 2, 1), (8, 3, 2), (8, 4, 3), (1, 1, 0), (1, 2, 1), (1, 3, 2), (1, 4, 3));

   function Channel_Count return Natural is (Channels'Last);
   function Channel (K : Positive) return Timer_Channel is (Channels (K));
   function Timer_Count return Natural is (Timers'Last);
   function Timer_At (I : Positive) return Timer_Number is (Timers (I));
   function Request_Multiplexed return Boolean is (True);
   function Pacer_Count return Natural is (Pacers'Last);
   function Pacer (I : Positive) return Pacer_Channel is (Pacers (I));

   --  The DMA channels an option can name.
   Channel_Options : constant := 14;

   --  The channel of an option, in the stream field, with a request as its channel.
   function Stream_Of (Option : Natural; Code : Request) return DMA_Stream is
     ((Controller => Option / 7 + 1, Stream => Option mod 7 + 1, Channel => Code))
     with Pre => Option < Channel_Options;

   function Lists_Update_Streams return Boolean is (False);
   function Has_Update_Stream (Timer : Timer_Number) return Boolean is (Lists_Update_Streams and then Timer <= 8);
   function Update_Stream (Timer : Timer_Number) return DMA_Stream is ((1, 0, 0));

   function By_Tag_And_Index (Tag : Unsigned_8; Index : Natural) return Natural is
      Seen : Natural := 0;
   begin
      if Tag = 0 or else Index = 0 then
         return 0;
      end if;
      for K in Channels'Range loop
         pragma Loop_Invariant (Seen < K);
         if Channels (K).Tag = Tag then
            Seen := Seen + 1;
            if Seen = Index then
               return K;
            end if;
         end if;
      end loop;
      return 0;
   end By_Tag_And_Index;

   function Occurrences (Tag : Unsigned_8) return Natural is
      Seen : Natural := 0;
   begin
      for K in Channels'Range loop
         pragma Loop_Invariant (Seen < K);
         if Tag /= 0 and then Channels (K).Tag = Tag then
            Seen := Seen + 1;
         end if;
      end loop;
      return Seen;
   end Occurrences;

   procedure Timer_Option
     (Timer : Timer_Number; Channel : Channel_Number; Option : Integer; Found : out Boolean; Stream : out DMA_Stream)
   is
   begin
      Found := False;
      Stream := (1, 0, 0);
      if Option not in 0 .. Channel_Options - 1 then
         return;
      end if;
      for K in Timer_Requests'Range loop
         if Timer_Requests (K).Timer = Timer and then Timer_Requests (K).Channel = Channel then
            Found := True;
            Stream := Stream_Of (Option, Timer_Requests (K).Code);
            return;
         end if;
      end loop;
   end Timer_Option;

   procedure Peripheral_Option
     (Which : Peripheral; Device : Natural; Option : Integer; Found : out Boolean; Stream : out DMA_Stream)
   is
   begin
      Found := False;
      Stream := (1, 0, 0);
      if Option not in 0 .. Channel_Options - 1 then
         return;
      end if;
      for K in Peripheral_Requests'Range loop
         if Peripheral_Requests (K).Which = Which and then Peripheral_Requests (K).Device = Device then
            Found := True;
            Stream := Stream_Of (Option, Peripheral_Requests (K).Code);
            return;
         end if;
      end loop;
   end Peripheral_Option;

   function Has_Timer_Option (Timer : Timer_Number; Channel : Channel_Number; Option : Integer) return Boolean is
   begin
      if Option not in 0 .. Channel_Options - 1 then
         return False;
      end if;
      for K in Timer_Requests'Range loop
         if Timer_Requests (K).Timer = Timer and then Timer_Requests (K).Channel = Channel then
            return True;
         end if;
      end loop;
      return False;
   end Has_Timer_Option;

   function Has_Peripheral_Option (Which : Peripheral; Device : Natural; Option : Integer) return Boolean is
   begin
      if Option not in 0 .. Channel_Options - 1 then
         return False;
      end if;
      for K in Peripheral_Requests'Range loop
         if Peripheral_Requests (K).Which = Which and then Peripheral_Requests (K).Device = Device then
            return True;
         end if;
      end loop;
      return False;
   end Has_Peripheral_Option;

end Adaflight.Timer_Tables;
