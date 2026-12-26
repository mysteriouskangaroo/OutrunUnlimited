# Out Run Rev B hardware map

The target is the unencrypted parent set in [MAME 0.256, segaorun.cpp](https://github.com/mamedev/mame/blob/mame0256/src/mame/sega/segaorun.cpp).
Driver SHA-256 is 570691355f53f3d2bee741a1dbdfabdf84e0199b03aa5d75951c631a7e9bc923.
See the mapper, machine configuration, input ports and ROM_START(outrun).
Addresses below are hexadecimal CPU byte addresses.

| Processor | Range | Even lane | Odd lane |
| --- | --- | --- | --- |
| Main 68000 | 00000-1FFFF | epr-10380b.133 | epr-10382b.118 |
| Main 68000 | 20000-3FFFF | epr-10381b.132 | epr-10383b.117 |
| Sub 68000 | 00000-1FFFF | epr-10327a.76 | epr-10329a.58 |
| Sub 68000 | 20000-3FFFF | epr-10328a.75 | epr-10330a.57 |

Each device stores 65,536 bytes. Both CPUs use 256 KiB of program storage.
The driver reserves 384 KiB for each region. The unpopulated space is excluded.
Main reset uses SP 68000 and PC 7B1E. Sub reset uses SP 64000 and PC 1000.
The service test accesses the sub program from main at 200000 and 220000.

| Main address | Purpose | Evidence |
| --- | --- | --- |
| 060000-067FFF | Work RAM | mapper workram, 8634, 853A |
| 100000-10FFFF | Tile RAM | mapper tileram, DC62-DCEE |
| 110000-110FFF | Text RAM | mapper textram, 8494, C526, C536 |
| 120000-121FFF | Palette RAM | mapper paletteram, 8CBE |
| 130000-130FFF | Sprite RAM | mapper sprites, 7CCA |
| 140011 | Service, coin, gear and Start inputs | SERVICE bits 6/7, 4, 3 and 1862A |
| 140031 | ADC selection and sample | level 2 interrupt 7C6C, work buffer 60892-60895 |
| 140060 | Watchdog service | 18452 and 8546 |
| 260000-267FFF | Shared RAM, sub view 060000-067FFF | cpu1ram, 8564, sub 11D0 |

The driver and runtime observations establish the emulated target. Check
the actual board revision, jumper configuration, EPROM markings, device
pinout, speed grade, cabinet wiring, control calibration and motion outputs
before using real hardware. No physical machine was inspected.

