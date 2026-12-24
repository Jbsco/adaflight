package body Adaflight.EXTI_Lines with SPARK_Mode is

   --  Four comparisons find the line, since the pending lines' value lies
   --  between its bit and the next one.
   procedure Take_Highest (Pending : in out Line_Mask; Taken : out Line) is
   begin
      Taken :=
        (if Pending >= 2 ** 8 then
           (if Pending >= 2 ** 12 then
              (if Pending >= 2 ** 14 then (if Pending >= 2 ** 15 then 15 else 14)
               else (if Pending >= 2 ** 13 then 13 else 12))
            else
              (if Pending >= 2 ** 10 then (if Pending >= 2 ** 11 then 11 else 10)
               else (if Pending >= 2 ** 9 then 9 else 8)))
         else
           (if Pending >= 2 ** 4 then
              (if Pending >= 2 ** 6 then (if Pending >= 2 ** 7 then 7 else 6)
               else (if Pending >= 2 ** 5 then 5 else 4))
            else
              (if Pending >= 2 ** 2 then (if Pending >= 2 ** 3 then 3 else 2)
               else (if Pending >= 2 ** 1 then 1 else 0))));
      Pending := Pending and not Bit (Taken);
   end Take_Highest;

end Adaflight.EXTI_Lines;
