# OpenWrt on TP-Link TL-MR100 (EU) V1.20: work in progress

> **Warning: this does not work yet.** An OpenWrt image was flashed over TFTP and the router did not come up. Do not flash these files expecting a working router.

## Current status

- The OpenWrt image (4,128,768 bytes) was transferred to the router over TFTP.
- After that: LEDs kept blinking and the Mac got no IP address from the router.
- U-Boot recovery still works: the router requests `tp_recovery.bin` when Reset is held.
- Restoring the stock firmware has **not been confirmed** yet.
- UART is not working yet: the router did not power on with GND, TX and RX attached.

## Hardware and setup

- Router: TL-MR100 (EU), hardware V1.20. The device tree was written for V1.
- Main SoC: MT7628, assumed 4 MB SPI flash (as reported for EU V1.0).
- Host: MacBook (M5), Docker Desktop, USB Ethernet adapter.

## Files

| File | Purpose | In Git |
|---|---|---|
| `port.sh` | Adds the device to OpenWrt v19.07.10 | yes |
| `TL-MR100V1.dts` | Device tree (original partition layout; no LEDs or buttons) | yes |
| `pack.py` | Wraps the OpenWrt raw image in a recovery file (original layout) | yes |
| `pack-new.py` | `pack.py` with `ROOT = 0x190000` | yes |
| `tftp.py` | Small TFTP server for recovery (if saved) | yes |
| `stock.bin` | TP-Link upgrade firmware V1_210601 | no |
| `recovery.bin` | Third-party stock recovery image | no |
| `tp_recovery.bin` | Packed OpenWrt image (not working) | no |

Firmware files are left out because they contain, or are built from, third-party firmware.

- `stock.bin`: from TP-Link's `TL-MR100(EU)_V1_210601.zip`
- `recovery.bin`: `tp_recovery.bin` from https://github.com/danielkucera/tl-mr100-fix
  - SHA-256: `d3d0a124a3f71226f5583b745ca24333f907ec83b2ac093df8b7964b656179ab`
  - Its firmware area differs from `stock.bin` (offset `0x10200`) by 1 byte, at `0x3c`.

## Build

```bash
docker run -it --name mr100 --platform linux/amd64 -v ~/mr100:/in ubuntu:20.04
```

Inside the container:

```bash
apt update && apt install -y build-essential libncurses5-dev gawk git gettext libssl-dev zlib1g-dev unzip wget python2 python3 file rsync ca-certificates
git clone -b v19.07.10 https://github.com/openwrt/openwrt.git /root/openwrt
sh /in/port.sh /root/openwrt
cd /root/openwrt
export FORCE_UNSAFE_CONFIGURE=1
make defconfig && make -j4
```

### Fix for the oversized kernel

The first build produced no `raw.bin`: the kernel was 1,601,655 bytes, over the 1,441,280 limit. The root filesystem was 1,866,634 bytes. These changes moved the boundary:

```bash
sed -i 's/0x10000 0x160000/0x10000 0x190000/; s/partition@170000/partition@1a0000/; s/0x170000 0x270000/0x1a0000 0x240000/' target/linux/ramips/dts/TL-MR100V1.dts
sed -i 's/pad-to 1441280/pad-to 1637888/' target/linux/ramips/image/mt76x8.mk
sed 's/ROOT = 0x160000/ROOT = 0x190000/' /in/pack.py > /in/pack-new.py
make -j4
python3 /in/pack-new.py /in/recovery.bin bin/targets/ramips/mt76x8/*mr100*raw.bin /in/tp_recovery.bin
```

These edits apply to the copy inside the container, not to `port.sh` or the DTS in this repo.

## TFTP recovery

- Mac IP: `192.168.0.225`, netmask `255.255.255.0`
- Router IP: `192.168.0.2`
- Requested file: `tp_recovery.bin`
- Hold Reset while powering on, release after about 10 seconds.

To restore stock, serve `recovery.bin` renamed to `tp_recovery.bin`. **Do not serve `stock.bin`.**

Problems seen on macOS:

- The built-in TFTP server did not answer the router.
- `dnsmasq` sent the file once, but later did not listen on `192.168.0.225`, because the address was not present when it started.
- A VPN captured traffic to `192.168.10.1`, so SSH reached something other than the router.

## UART

- 115200 baud, 3.3 V adapter. Connect GND and adapter RXD to router TX first; never VCC.
- Do not use `J10`: it is reported to be the modem's 1.8 V port.

## Next steps

1. Restore the stock firmware and confirm that it boots.
2. Get a UART boot log.
3. Test the initramfs image from RAM before flashing again.
4. Back up the full flash.
5. Check flash size, partitions, LEDs and buttons on V1.20.

## References

- https://blog.danman.eu/fixing-broken-tp-link-tl-mr100/
- https://github.com/groupflexi/OpenWrt-TPLink-TL-MR100-Port-19.7 (not reviewed)
