# OpenWrt 19.07.10 port for TP-Link TL-MR100 V1 (experimental)

## Files
- `port.sh`: adds the MR100 target to an OpenWrt 19.07.10 source tree
- `TL-MR100V1.dts`: device tree
- `pack.py`: packs a build into a TFTP recovery image
- `GUIDE.md`: build, flash and restore instructions

## Flashing methods
1. Serial console: RAM test and backup first (safer), `GUIDE.md` steps 2 to 4
2. TFTP recovery from a Raspberry Pi, no case opening, `GUIDE.md` step 4b

## Status
| Function | Verified on hardware |
|---|---|
| Stock file transfer over TFTP recovery | Transfer seen |
| OpenWrt boot | Not yet recorded |
| Ethernet | Not yet recorded |
| Wi-Fi | Not yet recorded |
| 4G modem | Not yet recorded |
| LEDs and buttons in OpenWrt | Not implemented |

LuCI and opkg are not included. OpenWrt 19.07 no longer receives security fixes.

## Do not commit firmware
`tp_recovery.bin` and packed images contain TP-Link firmware. Back up files can contain
device-specific data. `.gitignore` excludes `*.bin`.