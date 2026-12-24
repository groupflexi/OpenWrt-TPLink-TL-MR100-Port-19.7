# OpenWrt 19.07.10 on TP-Link TL-MR100 (experimental)

**Status: never built in full or booted.** Only the patch script, device tree syntax and packing tool were checked.
For **hardware V1 (EU)** only. Check the label. 19.07 gets no security fixes.

| Item | Expectation |
|---|---|
| Ethernet (both ports as LAN) | Likely |
| 2.4 GHz Wi-Fi | Likely, if calibration data is where assumed |
| 4G via the built-in modem (USB network) | Uncertain |
| LEDs, buttons in OpenWrt | Not working (GPIOs unknown) |
| LuCI web page, opkg | Left out to save space |

## You need
- A **3.3 V** USB-serial adapter, soldering tools, an Ethernet cable and a TFTP server
- A Linux PC with Docker
- `tp_recovery.bin` from https://github.com/danielkucera/tl-mr100-fix (stock firmware; keep a copy)

## 1. Build
Put `port.sh`, `pack.py` and `TL-MR100V1.dts` in one folder, then run there:

    docker run -it -v "$PWD":/work ubuntu:18.04 bash
    # inside the container
    apt-get update && apt-get install -y build-essential libncurses5-dev gawk git gettext \
      libssl-dev xsltproc zlib1g-dev unzip wget python python3 file rsync ca-certificates
    useradd -m b && su b
    cd ~ && git clone -b v19.07.10 https://github.com/openwrt/openwrt.git
    /work/port.sh ~/openwrt
    cd ~/openwrt && ./scripts/feeds update -a && ./scripts/feeds install -a
    make defconfig && make -j$(nproc)

Copy the `...tl-mr100-v1-initramfs-kernel.bin` and `...squashfs-raw.bin` files from `bin/targets/ramips/mt76x8/`
out of the container. If the build fails, send me the output of `make -j1 V=s` (last 50 lines).

## 2. Test from RAM first (writes nothing to flash)
1. Open the case and find the **main SoC** serial port (115200 baud). Its boot log says `U-Boot 1.1.3`.
   J10 is the **modem's** 1.8 V port; do not connect 3.3 V to it.
2. Set your PC to 192.168.0.225, serve the initramfs file by TFTP as `initramfs.bin`, and connect to a LAN port.
3. Interrupt U-Boot (often key `4`; TP-Link builds can differ), then:

       setenv ipaddr 192.168.0.2
       setenv serverip 192.168.0.225
       tftpboot 0x81000000 initramfs.bin
       bootm 0x81000000

If you cannot get a U-Boot prompt, **stop here**.

## 3. Back up and check (do not skip)
In OpenWrt on the serial console:

    cat /proc/mtd

Set your PC to DHCP. For **each** of boot, kernel, rootfs, config and factory, run on the PC (replace N):

    ssh root@192.168.10.1 "cat /dev/mtdNro" > mtdN.bin

Then on the router, using the number of `factory`:

    hexdump -C /dev/mtdNro | head -2

Continue only if:
- `factory` starts with `28 76` (Wi-Fi calibration)
- your backup files are the sizes shown in `/proc/mtd`
- `ip link` shows `usb0`, and `ifstatus wan` gets an address with a working SIM (`ping 1.1.1.1`)

If `usb0` or `factory` is wrong, send me `dmesg` and do not flash.

## 4. Flash
    python3 pack.py stock/tp_recovery.bin openwrt-...-squashfs-raw.bin out/tp_recovery.bin

1. PC at 192.168.0.225, serve **out/tp_recovery.bin** by TFTP under the name `tp_recovery.bin`.
2. Power off. Hold reset, power on, release when all LEDs flash. Watch the serial log.
3. Do not cut power while it erases and writes. First boot takes a few minutes.
4. Connect with `ssh root@192.168.10.1`, run `passwd`, then enable Wi-Fi with a password:

       uci set wireless.radio0.disabled=0
       uci set wireless.default_radio0.encryption=psk2
       uci set wireless.default_radio0.key='CHANGE-ME-long-password'
       uci commit wireless && wifi

## 4b. Method 2: TFTP from a Raspberry Pi (no case opening)
This skips the RAM test and backup in steps 2 and 3, so a bad image can leave the router unbootable.
SSH to the Pi over Wi-Fi (not through the MR100). Connect the Pi's `eth0` to **LAN1**.

    sudo apt update && sudo apt install -y dnsmasq-base git tcpdump
    git clone https://github.com/danielkucera/tl-mr100-fix
    sudo mkdir -p /srv/mr100
    sudo nmcli con add type ethernet ifname eth0 con-name mr100 ipv4.method manual \
      ipv4.addresses 192.168.0.225/24 ipv4.never-default yes
    sudo nmcli con up mr100

**Test recovery with the stock file first:**

    sudo cp tl-mr100-fix/tp_recovery.bin /srv/mr100/
    sudo dnsmasq -d -C /dev/null --port=0 --interface=eth0 --bind-interfaces \
      --enable-tftp --tftp-root=/srv/mr100

Power off, wait 10 s, hold reset, power on, keep holding about 10 s. The log must show the file
being sent to 192.168.0.2. Wait 5 minutes. Continue only if the router works normally afterwards.

**Then flash OpenWrt** (second SSH session, with `pack.py` and the built `squashfs-raw.bin`):

    python3 pack.py tl-mr100-fix/tp_recovery.bin openwrt-*squashfs-raw.bin new.bin
    sudo cp new.bin /srv/mr100/tp_recovery.bin    # only if pack.py printed OK

Repeat the reset sequence and do not cut power for at least 5 minutes. Then stop dnsmasq (Ctrl+C):

    sudo nmcli con delete mr100
    sudo nmcli device connect eth0
    ssh root@192.168.10.1

Run `passwd`, then enable Wi-Fi as in step 4. To restore stock, copy the original file back to
`/srv/mr100/tp_recovery.bin` and repeat the sequence.

## 5. Go back to stock
Repeat step 4 (items 1 to 3), serving the **original** `tp_recovery.bin`.
This relies on U-Boot being intact, and the file may be an older firmware version than yours.
