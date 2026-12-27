--  MAVLink 2 framing for the messages the flight controller sends: payload
--  fields put in the library's wire order, the payload's trailing zeros
--  trimmed, the link's sequence number, the system and component ids, and
--  the checksum with the message's CRC extra.
with Interfaces;

package Adaflight.MAVLink_Frames with SPARK_Mode is
   use type Interfaces.Unsigned_8;

   subtype Unsigned_8 is Interfaces.Unsigned_8;
   subtype Unsigned_16 is Interfaces.Unsigned_16;
   subtype Unsigned_32 is Interfaces.Unsigned_32;
   subtype Unsigned_64 is Interfaces.Unsigned_64;

   Max_Payload : constant := 255;
   subtype Payload_Index is Natural range 0 .. Max_Payload - 1;
   --  A payload has its message's longest length and starts at zero.
   type Payload is array (Payload_Index range <>) of Unsigned_8;

   subtype Message_Id is Natural range 0 .. 2 ** 24 - 1;

   type Byte_Buffer is array (Positive range <>) of Unsigned_8;

   System_Id    : constant := 1;
   Component_Id : constant := 1;

   procedure Put_U8 (P : in out Payload; At_Byte : Payload_Index; V : Unsigned_8)
     with Global => null, Pre => At_Byte in P'Range;

   procedure Put_U16 (P : in out Payload; At_Byte : Payload_Index; V : Unsigned_16)
     with Global => null, Pre => P'First = 0 and then At_Byte + 1 <= P'Last;

   procedure Put_U32 (P : in out Payload; At_Byte : Payload_Index; V : Unsigned_32)
     with Global => null, Pre => P'First = 0 and then At_Byte + 3 <= P'Last;

   procedure Put_U64 (P : in out Payload; At_Byte : Payload_Index; V : Unsigned_64)
     with Global => null, Pre => P'First = 0 and then At_Byte + 7 <= P'Last;

   procedure Put_F32 (P : in out Payload; At_Byte : Payload_Index; V : Float)
     with Global => null, Pre => P'First = 0 and then At_Byte + 3 <= P'Last;

   --  A payload framed after the buffer's Length bytes, the sequence number
   --  advanced; a frame that does not fit is dropped.
   procedure Frame
     (Seq       : in out Unsigned_8;
      Data      : in out Byte_Buffer;
      Length    : in out Natural;
      Id        : Message_Id;
      CRC_Extra : Unsigned_8;
      P         : Payload)
     with Global => null,
          Pre    => Data'First = 1 and then Length <= Data'Last and then P'First = 0 and then P'Length > 0,
          Post   => Length <= Data'Last;

end Adaflight.MAVLink_Frames;
