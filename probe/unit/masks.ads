with Interfaces; use Interfaces;

package Masks with SPARK_Mode is

   function Low (X, Y : Unsigned_32) return Unsigned_32 is ((X and 16#FF#) or (Y and 16#FF#))
   with Post => Low'Result <= 16#FF#;

   function Join (Hi, Lo : Unsigned_16) return Unsigned_32 is (Shift_Left (Unsigned_32 (Hi), 16) or Unsigned_32 (Lo))
   with Post => (Join'Result and 16#FFFF#) = Unsigned_32 (Lo);

   function Swap (X : Unsigned_16) return Unsigned_16 is (Shift_Left (X, 8) or Shift_Right (X, 8))
   with Post => (Swap'Result and 16#FF#) = Shift_Right (X, 8);

   function Parity (X : Unsigned_8) return Unsigned_8 is ((X xor Shift_Right (X, 4)) and 16#0F#)
   with Post => Parity'Result <= 16#0F#;

   function Scale (X : Float) return Float is (X * 0.5)
   with Pre => X in -1000.0 .. 1000.0, Post => Scale'Result in -500.0 .. 500.0;

   function Mix (X, Y : Float) return Float is (X * 0.25 + Y * 0.75)
   with Pre => X in -1000.0 .. 1000.0 and then Y in -1000.0 .. 1000.0, Post => Mix'Result in -1001.0 .. 1001.0;

   function Ratio (X, Y : Float) return Float is (X / Y)
   with Pre => X in 0.0 .. 1000.0 and then Y in 1.0 .. 1000.0, Post => Ratio'Result in 0.0 .. 1000.0;

   function Area (W, H : Natural) return Natural is (W * H / 2)
   with Pre => W <= 1000 and then H <= 1000, Post => Area'Result <= 500_000;

   function Share (Part, Whole : Natural) return Natural is (Part * 100 / Whole)
   with Pre => Whole in 1 .. 1_000_000 and then Part <= Whole, Post => Share'Result <= 100;

end Masks;
