# nuc-led

Control the LEDs of an **Intel NUC8 "Bean Canyon"** (NUC8i3BE / NUC8i5BE / NUC8i7BE, board NUC8BEB, BECFL BIOS) from Linux, plus an optional service that turns the front HDD LED into a disk-activity light for drives the hardware can't see.

## Why this exists

Intel's manual says the NUC's LEDs are software controllable through WMI, and Linux tools such as `intel_nuc_led` / `nuc_wmi` use that interface. On Bean Canyon it does nothing: the BIOS routes the LED WMI methods to placeholder ACPI functions that always return "not supported". The NUC8 LED handler is in the DSDT but is never called.

The embedded controller does read its LED settings live from a BIOS-to-EC mailbox in memory (`\_SB.EH2R` at `0xFE410500`). Writing that mailbox changes the LEDs immediately. That's what this tool does.

## LEDs

| `--led` | What it is | Colours |
|---|---|---|
| `power` | Power button LED | off, blue, amber |
| `hdd` | Front-panel "HDD LED" (multi-colour) | off, blue, red, green, amber, yellow, purple, pink |
| `rgb` | RGB LED header on the motherboard (BIOS: "RGB LED") | off, cyan, magenta, yellow, blue, red, green, white |

Each LED has a mode, and every mode keeps its own settings, just like the BIOS "Secondary Power Settings" page:

- `off`: LED disabled.
- `power-state`: on while the system is running.
- `hdd`: lights on disk activity, in hardware.
- `software`: whatever colour and effect you set.

The `hdd` palette was mapped by eye: codes 4 and 5 both look amber. The `rgb` palette comes from the BIOS menu and hasn't been checked with a strip attached. Before connecting one, look up the header's pinout and voltage in the NUC8BEB Technical Product Specification.

## Install

Requires Python 3, root, and a kernel that allows `/dev/mem` access to that address (stock Debian kernels do).

```bash
git clone https://github.com/amd989/nuc-led
cd nuc-led
sudo ./install.sh
```

This installs `nuc-led` and `nuc-led-activity` to `/usr/local/sbin` and enables `nuc-led-activity.service`. If you only want the CLI, copy `nuc-led` somewhere on root's `PATH` instead.

## Usage

```bash
sudo nuc-led status                                       # every LED, every mode (* = active)
sudo nuc-led --led hdd set --mode software --color green --brightness 100
sudo nuc-led --led power set --color amber                # change the active mode's colour
sudo nuc-led --led rgb set --mode software --color red --blink breathing --freq 3
sudo nuc-led --led rgb set --mode hdd                     # back to hardware disk activity
sudo nuc-led --led hdd demo                               # cycle colour codes, then restore
```

The blink options are `solid`, `breathing`, `pulsing` and `strobing`. `--freq` takes 1–10; the scale is approximate.

The BIOS rewrites the mailbox from its setup values on every boot, so changes last until the next reboot. Use the BIOS for permanent defaults, or the service below.

## Disk-activity light

The hardware "HDD Activity" mode only sees the chipset SATA port. Drives on an add-on SATA card or USB never light it. `nuc-led-activity` polls `/proc/diskstats` every 50 ms and flashes the chosen LEDs in software mode whenever those disks read or write. Reading the counters doesn't touch the disks, so spun-down drives stay asleep.

```
nuc-led-activity [--leds hdd,rgb] [--color red] [--brightness 100]
                 [--idle-color off] [--idle-brightness 0]
                 [--disks sda,sdb] [--usb] [--interval 0.05] [--hold 0.08]
```

- **Disks:** by default it watches every whole disk that isn't USB, loop, zram, device-mapper or md. Add `--usb` to include USB disks. If your system boots from USB, its constant small writes will keep the LED flickering.
- **Colours:** `--color` is looked up per LED, so `red` gives red on both the HDD LED and the RGB header.
- **After sleep:** it re-asserts software mode every 5 s, since the BIOS rewrites the mailbox after resume.
- **On exit:** it restores the LEDs' previous settings.

To change the options, edit `ExecStart=` in `nuc-led-activity.service` and rerun `sudo ./install.sh`, or use `sudo systemctl edit nuc-led-activity`.

## Safety

Writing physical memory at the wrong address can hang a machine. Before touching `/dev/mem`, `nuc-led` checks that:

1. the board is an Intel `NUC8BEB` with a `BECFL` BIOS;
2. the DSDT declares the mailbox exactly as expected: `OperationRegion (EH2R, SystemMemory, H2RA, H2RL)`, with `H2RA = 0xFE410500` and `H2RL = 0x100`;
3. the three LED mode bytes hold valid values.

If any check fails, it refuses to run.

Tested on a NUC8i5BEK with BIOS BECFL357.86A.0095. Use at your own risk.

## Mailbox layout

Offsets from `0xFE410500`:

| | power | rgb | hdd |
|---|---|---|---|
| mode (0 off, 1 power-state, 2 hdd, 3 software) | `0x30` | `0x31` | `0x32` |
| power-state: brightness, blink, freq, colour | `0x40` | `0x50` | `0x60` |
| sleep: brightness, blink, freq, colour | `0x44` | `0x54` | `0x64` |
| hdd activity: brightness, colour, behaviour | `0x48` | `0x58` | `0x68` |
| software: brightness, blink, freq, colour | `0x4B` | `0x5B` | `0x6B` |

- Brightness is 0–100.
- Blink is stored as `1 << n`: solid 1, breathing 2, pulsing 4, strobing 8.
- The DSDT's field list gives a different offset for the HDD LED's software group. `0x6B` is the one confirmed on hardware.

## Other NUCs

Many other NUCs (NUC7, NUC10–12, Hades/Skull Canyon) have a working WMI LED interface, so use an existing WMI driver there. If yours has the same placeholder methods, find the BIOS-to-EC mailbox in your DSDT (`acpidump` / `iasl -d`). Map the offsets by changing one byte at a time and watching the LEDs. Then add your board to the checks; don't disable them.

## License

MIT
