{
  echo "with Interfaces; use Interfaces;"
  echo "package Masks with SPARK_Mode is"
  for i in $(seq "${1:-100}"); do
    echo "   function Low_$i (X, Y : Unsigned_32) return Unsigned_32 is ((X and 16#FF#) or (Y and 16#FF#))"
    echo "   with Post => Low_$i'Result <= 16#FF#;"
  done
  echo "end Masks;"
} > masks.ads
