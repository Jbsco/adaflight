--  Bytes queued for a port that accepts a part of them at a time. Put adds
--  a byte without waiting for room and drops it when the store is full. The
--  oldest bytes leave first.

with Interfaces;
with Adaflight.Bytes; use Adaflight.Bytes;

package Adaflight.Unsent_Bytes with SPARK_Mode, Pure is

   use type Interfaces.Unsigned_8;

   Size : constant := 1_024;

   --  The unsent bytes are Data (0 .. Count - 1), the oldest at 0.
   type Store is record
      Data  : Byte_Array (0 .. Size - 1) := (others => 0);
      Count : Natural range 0 .. Size := 0;
   end record;

   --  One more byte after the newest, if the store has room.
   procedure Put (S : in out Store; B : Byte)
     with Global => null,
          Post   => (if S.Count'Old = Size then S = S'Old
                     else S.Count = S.Count'Old + 1
                       and then S.Data (S.Count'Old) = B
                       and then (for all I in S.Data'Range =>
                                   (if I /= S.Count'Old then S.Data (I) = S.Data'Old (I))));

   --  The oldest Taken bytes are gone, and the rest keep their order.
   procedure Drop (S : in out Store; Taken : Natural)
     with Global => null,
          Pre    => Taken <= S.Count,
          Post   => S.Count = S.Count'Old - Taken
                    and then (for all I in 0 .. S.Count - 1 => S.Data (I) = S.Data'Old (I + Taken));

end Adaflight.Unsent_Bytes;
