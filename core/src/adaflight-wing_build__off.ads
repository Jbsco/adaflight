--  Whether this build has the fixed-wing flight code of the controller and
--  the mixer: a multirotor build without it.
package Adaflight.Wing_Build with SPARK_Mode, Pure is
   function Enabled return Boolean is (False);
end Adaflight.Wing_Build;
