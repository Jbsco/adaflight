using System;
using Antmicro.Renode.Core;
using Antmicro.Renode.Logging;
using Antmicro.Renode.Peripherals.SPI;
using Antmicro.Renode.Time;
using Antmicro.Renode.Peripherals.Timers;

namespace Antmicro.Renode.Peripherals.Sensors
{
    // An MPU6000 on SPI for benchmark runs: registers with WHO_AM_I and product ID, fixed sensor data, chip select on
    // GPIO input 0 (high ends a transfer), and a data-ready pulse on IRQ at 8 kHz.
    public class MPU6000 : ISPIPeripheral, IGPIOReceiver
    {
        public MPU6000(IMachine machine)
        {
            IRQ = new GPIO();
            ready = new LimitTimer(machine.ClockSource, 8000, this, "drdy", 1, Direction.Descending, true,
                WorkMode.Periodic, true);
            ready.LimitReached += () => IRQ.Blink();
            Reset();
        }

        public GPIO IRQ { get; }

        // Reads that start at the first accelerometer or gyro data register: one per sample the flight code takes.
        public ulong SampleReads { get; private set; }

        // Reads of the accelerometer, temperature and gyro data registers in one transfer, as the DMA streams make.
        public ulong FrameReads { get; private set; }

        public void Reset()
        {
            Array.Clear(registers, 0, registers.Length);
            registers[0x75] = 0x68;
            registers[0x0C] = 0x54;
            registers[0x6B] = 0x40;
            SetWord(0x3F, 2048);
            SetWord(0x43, 12);
            SetWord(0x45, -7);
            SetWord(0x47, 3);
            address = -1;
        }

        public byte Transmit(byte data)
        {
            if(address < 0)
            {
                reading = (data & 0x80) != 0;
                address = data & 0x7F;
                first = address;
                if(reading && (address == 0x3B || address == 0x43))
                {
                    SampleReads++;
                }
                return 0;
            }
            byte reply = 0;
            if(reading)
            {
                reply = registers[address];
                if(first == 0x3B && address == 0x48)
                {
                    FrameReads++;
                }
            }
            else
            {
                Write(address, data);
            }
            address = (address + 1) & 0x7F;
            return reply;
        }

        public void FinishTransmission()
        {
            address = -1;
        }

        public void OnGPIO(int number, bool value)
        {
            if(value)
            {
                address = -1;
            }
        }

        private void Write(int register, byte value)
        {
            if(register == 0x6B && (value & 0x80) != 0)
            {
                Reset();
                return;
            }
            if(register >= 0x3B && register <= 0x48)
            {
                return;
            }
            registers[register] = value;
        }

        private void SetWord(int register, int value)
        {
            registers[register] = (byte)((value >> 8) & 0xFF);
            registers[register + 1] = (byte)(value & 0xFF);
        }

        private readonly byte[] registers = new byte[128];
        private readonly LimitTimer ready;
        private int address;
        private int first;
        private bool reading;
    }
}
