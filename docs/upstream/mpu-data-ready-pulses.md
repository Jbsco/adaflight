# MPU gyros lose data ready interrupts during polled reads

Betaflight 2026.12 (master as of 2026-10-08). Finding F408, `DESIGN.md` D1075. Not reported upstream.

## Betaflight

The MPU6000, MPU6500, MPU9250 and ICM20689 family drivers set `INT_ANYRD_2CLEAR` in the interrupt pin register (0x37). The AK8963 driver sets it as well when it switches an MPU's I2C bypass, and the ICM20649 driver sets it in that gyro's own register. The MPU6050 driver leaves it off. With that bit set, any register read clears the gyro's data ready status. It seems that an update during such a read raises no interrupt pulse.

A gyro read by DMA starts at the interrupt and ends before the next update. A polled read starts when the gyro task runs. The scheduler takes its loop period from 25,000 counted interrupts. A lost interrupt makes that period too long, so gyro task runs drift against the gyro's updates and a later read overlaps an update again. This chain of effects was read from the source.

Loop rates were measured on a Mini Magnum 2 (OMNIBUSF4, MPU6000 on SPI1) with an image of commit af0638839. With bit-banged DShot, this board polls its gyro, since DMA2 is then kept for motors. With DSHOT600, `dshot_bitbang = ON` and an 8 kHz PID loop, 7 of 20 starts ran the gyro task 7,829 to 7,860 times per second, counted over 9 s. The others ran it 7,980 to 7,994 times. With that bit cleared in the same image, all 14 starts ran it at least 7,980 times per second.

With bidirectional DSHOT300 and a 4 kHz PID loop, 13 of 14 starts ran the gyro task 7,980 to 7,994 times per second. One ran it 7,965 times per second, for an unknown reason.

## adaflight

adaflight's drivers for these gyros and for the AK8963 leave the bit off. With a 4 kHz PID loop and bit-banged DShot, the same board lost interrupts in 12 of 12 starts before that change and in none of 12 after it. Half of these starts ran bidirectional DSHOT300 and half DSHOT600. With DSHOT600 and an 8 kHz PID loop it lost none in 6 starts of either image. Why Betaflight and adaflight lose interrupts in different settings is unknown. The ESC had no power in any of these runs.

## Proposed change for Betaflight

Leave `INT_ANYRD_2CLEAR` out of the interrupt pin register writes in these drivers. The value 0x10 becomes 0x00, 0x12 becomes 0x02 where the I2C bypass stays on, and the ICM20649's 0x11 becomes 0x01. Only an MPU6000 was run. An MPU6500, MPU9250, ICM20689 and ICM20649 were not.
