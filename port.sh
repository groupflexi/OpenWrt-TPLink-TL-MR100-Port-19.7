#!/bin/sh
# Usage: ./port.sh /path/to/openwrt   (checked out at v19.07.10, run once)
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$1"
R=target/linux/ramips
grep -q tl-mr100 $R/image/mt76x8.mk && { echo "already applied"; exit 0; }
cp "$HERE/TL-MR100V1.dts" $R/dts/

cat >> $R/image/mt76x8.mk <<'EOF'

define Device/tplink_tl-mr100-v1
  DTS := TL-MR100V1
  DEVICE_TITLE := TP-Link TL-MR100 v1
  IMAGE_SIZE := 3903k
  KERNEL := $(KERNEL_DTB)
  KERNEL_INITRAMFS := $(KERNEL_DTB) | uImage lzma
  IMAGES := raw.bin
  IMAGE/raw.bin := append-kernel | pad-to 1441280 | append-rootfs | pad-rootfs | check-size $$$$(IMAGE_SIZE)
  DEVICE_PACKAGES := kmod-usb2 kmod-usb-net-rndis kmod-usb-net-cdc-ether
endef
TARGET_DEVICES += tplink_tl-mr100-v1
EOF

sed -i 's/^\t\*"TL-WR840N v5")/\t*"TL-MR100 v1")\n\t\tname="tl-mr100-v1"\n\t\t;;\n&/' $R/base-files/lib/ramips.sh
sed -i '0,/^\ttl-wr840n-v4|/s//\ttl-mr100-v1)\n\t\tucidef_set_interfaces_lan_wan "eth0" "usb0"\n\t\t;;\n&/' $R/base-files/etc/board.d/02_network
grep -q tl-mr100-v1 $R/base-files/lib/ramips.sh
grep -q tl-mr100-v1 $R/base-files/etc/board.d/02_network

mkdir -p $R/base-files/etc/uci-defaults
cat > $R/base-files/etc/uci-defaults/99-mr100-lan <<'EOF'
# The modem side may already use 192.168.0.x or 192.168.1.x
uci set network.lan.ipaddr='192.168.10.1'
uci commit network
EOF

cat > .config <<'EOF'
CONFIG_TARGET_ramips=y
CONFIG_TARGET_ramips_mt76x8=y
CONFIG_TARGET_ramips_mt76x8_DEVICE_tplink_tl-mr100-v1=y
CONFIG_TARGET_ROOTFS_INITRAMFS=y
# CONFIG_PACKAGE_ppp is not set
# CONFIG_PACKAGE_ppp-mod-pppoe is not set
# CONFIG_PACKAGE_ip6tables is not set
# CONFIG_PACKAGE_odhcp6c is not set
# CONFIG_PACKAGE_odhcpd-ipv6only is not set
# CONFIG_PACKAGE_opkg is not set
EOF
echo "Applied. Next: make defconfig && make -j\$(nproc)"
