with Adaflight.Maths; use Adaflight.Maths;

package body Adaflight.Position_Filter with SPARK_Mode is

   --  An innovation covariance below this leaves the state untouched.
   Min_Innovation_Covariance : constant Float := 1.0e-9;

   --  A gain or a covariance held to its range; a gain within the ratio of
   --  two variances stays far inside its bound (DESIGN.md D32).
   Gain_Bound : constant := 2.0 ** 16;
   subtype Gain is Float range -Gain_Bound .. Gain_Bound;

   function Held (V : Float) return Value is (Constrain_F (V, -State_Bound, State_Bound));
   function Held_Covariance (V : Float) return Covariance is (Constrain_F (V, -Variance_Bound, Variance_Bound));
   function Held_Gain (V : Float) return Gain is (Constrain_F (V, -Gain_Bound, Gain_Bound));

   --  One column of a Joseph update's state transition, and a product of a
   --  state transition with a covariance.
   subtype Factor_Entry is Float range -2.0 ** 17 .. 2.0 ** 17;
   type Factor_Column is array (Component) of Factor_Entry;
   subtype First_Product is Float range -2.0 ** 58 .. 2.0 ** 58;
   type First_Products is array (Component, Component) of First_Product;

   --  V added to positive zero, so a negative zero becomes positive.
   function From_Zero (V : Float) return Float is (0.0 + V);

   ----------
   -- Init --
   ----------

   procedure Init
     (F : out Filter; Pos : Value; Vel : Value; Acc : Value;
      Pos_Var : Variance; Vel_Var : Variance; Acc_Var : Variance; Q_Jerk : Jerk_Density)
   is
   begin
      F := (X => (Position => Pos, Velocity => Vel, Acceleration => Acc),
            P => (others => (others => 0.0)),
            Q_Jerk => Q_Jerk);
      F.P (Position, Position) := Pos_Var;
      F.P (Velocity, Velocity) := Vel_Var;
      F.P (Acceleration, Acceleration) := Acc_Var;
   end Init;

   -------------
   -- Predict --
   -------------

   procedure Predict (F : in out Filter; Dt : Period) is
      subtype Power is Float range 0.0 .. 2.0 ** 34;
      Dt2      : constant Power := Dt * Dt;
      Half_Dt2 : constant Power := 0.5 * Dt2;
      Dt3      : constant Power := Dt2 * Dt;
      Dt4      : constant Power := Dt3 * Dt;
      Dt5      : constant Power := Dt4 * Dt;
      Q        : constant Jerk_Density := F.Q_Jerk;
      subtype Noise_Entry is Float range 0.0 .. 2.0 ** 55;
      Process_Noise : constant array (Component, Component) of Noise_Entry :=
        (Position     => (Position => Q * Dt5 / 20.0, Velocity => Q * Dt4 / 8.0, Acceleration => Q * Dt3 / 6.0),
         Velocity     => (Position => Q * Dt4 / 8.0, Velocity => Q * Dt3 / 3.0, Acceleration => Q * Dt2 / 2.0),
         Acceleration => (Position => Q * Dt3 / 6.0, Velocity => Q * Dt2 / 2.0, Acceleration => Q * Dt));
      --  Transition times covariance. The transition is the identity with Dt
      --  beside its diagonal and Half_Dt2 in its corner, so each row adds the
      --  rows below it, scaled by Dt and Half_Dt2.
      function Top (C : Component) return First_Product is
        (F.P (Position, C) + Dt * F.P (Velocity, C) + Half_Dt2 * F.P (Acceleration, C));
      function Middle (C : Component) return First_Product is (F.P (Velocity, C) + Dt * F.P (Acceleration, C));
      FP : constant First_Products :=
        (Position     => (Position => Top (Position), Velocity => Top (Velocity), Acceleration => Top (Acceleration)),
         Velocity     =>
           (Position => Middle (Position), Velocity => Middle (Velocity), Acceleration => Middle (Acceleration)),
         Acceleration =>
           (Position     => F.P (Acceleration, Position),
            Velocity     => F.P (Acceleration, Velocity),
            Acceleration => F.P (Acceleration, Acceleration)));
   begin
      F.X (Position) := Held (F.X (Position) + (F.X (Velocity) * Dt + Half_Dt2 * F.X (Acceleration)));
      F.X (Velocity) := Held (F.X (Velocity) + F.X (Acceleration) * Dt);
      for Row in Component loop
         F.P (Row, Position) :=
           Held_Covariance
             (From_Zero (FP (Row, Position) + Dt * FP (Row, Velocity) + Half_Dt2 * FP (Row, Acceleration))
              + Process_Noise (Row, Position));
         F.P (Row, Velocity) :=
           Held_Covariance
             (From_Zero (FP (Row, Velocity) + Dt * FP (Row, Acceleration)) + Process_Noise (Row, Velocity));
         F.P (Row, Acceleration) :=
           Held_Covariance (From_Zero (FP (Row, Acceleration)) + Process_Noise (Row, Acceleration));
      end loop;
   end Predict;

   --------------------
   -- Shift_Position --
   --------------------

   procedure Shift_Position (F : in out Filter; Delta_Position : Value) is
   begin
      F.X (Position) := Held (F.X (Position) + Delta_Position);
   end Shift_Position;

   ---------------------
   -- Update_Position --
   ---------------------

   procedure Update_Position (F : in out Filter; Measured : Value; R : Noise) is
      S : constant Float := F.P (Position, Position) + R;
   begin
      if S < Min_Innovation_Covariance then
         return;
      end if;
      declare
         G          : constant Gain := Held_Gain (F.P (Position, Position) / S);
         Innovation : constant Float := Measured - F.X (Position);
         Scale      : constant Float := 1.0 - G;
      begin
         F.X (Position) := Held (F.X (Position) + G * Innovation);
         F.P (Position, Position) := Held_Covariance (F.P (Position, Position) * Scale);
         F.P (Position, Velocity) := Held_Covariance (F.P (Position, Velocity) * Scale);
         F.P (Velocity, Position) := F.P (Position, Velocity);
         F.P (Position, Acceleration) := Held_Covariance (F.P (Position, Acceleration) * Scale);
         F.P (Acceleration, Position) := F.P (Position, Acceleration);
      end;
   end Update_Position;

   --  The covariance after a gain in Joseph form for a measurement of one
   --  component: the gain's state transition around the covariance, plus the
   --  gain's outer product scaled by measurement noise. That transition is the
   --  identity with A in the measured component's column.
   type Vector_Gain is array (Component) of Gain;

   procedure Joseph_Update (F : in out Filter; Measured : Component; A : Factor_Column; K : Vector_Gain; R : Noise)
     with Post => F.X = F.X'Old and then F.Q_Jerk = F.Q_Jerk'Old
   is
      function First (Row : Component; Column : Component) return First_Product is
        (if Row = Measured then A (Row) * F.P (Row, Column)
         else F.P (Row, Column) + A (Row) * F.P (Measured, Column));
      AP : constant First_Products :=
        (Position     =>
           (Position     => First (Position, Position),
            Velocity     => First (Position, Velocity),
            Acceleration => First (Position, Acceleration)),
         Velocity     =>
           (Position     => First (Velocity, Position),
            Velocity     => First (Velocity, Velocity),
            Acceleration => First (Velocity, Acceleration)),
         Acceleration =>
           (Position     => First (Acceleration, Position),
            Velocity     => First (Acceleration, Velocity),
            Acceleration => First (Acceleration, Acceleration)));
      subtype Half_Product is Float range -2.0 ** 60 .. 2.0 ** 60;
      Updated : Half_Product;
   begin
      for Row in Component loop
         for Column in Component loop
            Updated :=
              Constrain_F
                (From_Zero
                   (if Column = Measured then AP (Row, Column) * A (Column)
                    else AP (Row, Column) + AP (Row, Measured) * A (Column)),
                 -2.0 ** 60, 2.0 ** 60);
            F.P (Row, Column) := Held_Covariance (Updated + K (Row) * R * K (Column));
         end loop;
      end loop;
   end Joseph_Update;

   ---------------------------------
   -- Update_Velocity_To_Position --
   ---------------------------------

   procedure Update_Velocity_To_Position (F : in out Filter; Measured : Value; R : Noise) is
      Pvv : constant Covariance := F.P (Velocity, Velocity);
      S   : constant Float := Pvv + R;
   begin
      if S < Min_Innovation_Covariance then
         return;
      end if;
      declare
         Innovation : constant Float := Measured - F.X (Velocity);
         K : constant Vector_Gain :=
           (Position => Held_Gain (F.P (Position, Velocity) / S), Velocity => Held_Gain (Pvv / S), Acceleration => 0.0);
         A : constant Factor_Column :=
           (Position => -K (Position), Velocity => 1.0 - K (Velocity), Acceleration => -K (Acceleration));
      begin
         F.X (Position) := Held (F.X (Position) + K (Position) * Innovation);
         F.X (Velocity) := Held (F.X (Velocity) + K (Velocity) * Innovation);
         Joseph_Update (F, Velocity, A, K, R);
      end;
   end Update_Velocity_To_Position;

   ---------------------------------
   -- Update_Position_To_Velocity --
   ---------------------------------

   procedure Update_Position_To_Velocity (F : in out Filter; Measured : Value; R : Noise) is
      Ppp : constant Covariance := F.P (Position, Position);
      S   : constant Float := Ppp + R;
   begin
      if S < Min_Innovation_Covariance then
         return;
      end if;
      declare
         Innovation : constant Float := Measured - F.X (Position);
         K : constant Vector_Gain :=
           (Position => Held_Gain (Ppp / S), Velocity => Held_Gain (F.P (Velocity, Position) / S), Acceleration => 0.0);
         A : constant Factor_Column :=
           (Position => 1.0 - K (Position), Velocity => -K (Velocity), Acceleration => -K (Acceleration));
      begin
         F.X (Position) := Held (F.X (Position) + K (Position) * Innovation);
         F.X (Velocity) := Held (F.X (Velocity) + K (Velocity) * Innovation);
         Joseph_Update (F, Position, A, K, R);
      end;
   end Update_Position_To_Velocity;

   -------------------------
   -- Update_Acceleration --
   -------------------------

   procedure Update_Acceleration (F : in out Filter; Measured : Value; R : Noise) is
      Paa : constant Covariance := F.P (Acceleration, Acceleration);
      S   : constant Float := Paa + R;
   begin
      if S < Min_Innovation_Covariance then
         return;
      end if;
      declare
         G          : constant Gain := Held_Gain (Paa / S);
         Innovation : constant Float := Measured - F.X (Acceleration);
         Scale      : constant Float := 1.0 - G;
      begin
         F.X (Acceleration) := Held (F.X (Acceleration) + G * Innovation);
         F.P (Acceleration, Acceleration) := Held_Covariance (F.P (Acceleration, Acceleration) * Scale);
         F.P (Position, Acceleration) := Held_Covariance (F.P (Position, Acceleration) * Scale);
         F.P (Acceleration, Position) := F.P (Position, Acceleration);
         F.P (Velocity, Acceleration) := Held_Covariance (F.P (Velocity, Acceleration) * Scale);
         F.P (Acceleration, Velocity) := F.P (Velocity, Acceleration);
      end;
   end Update_Acceleration;

end Adaflight.Position_Filter;
