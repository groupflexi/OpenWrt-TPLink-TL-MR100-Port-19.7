#!/usr/bin/env python3
"""Usage: pack.py stock_tp_recovery.bin openwrt-raw.bin tp_recovery.bin"""
import struct, sys

stock = open(sys.argv[1], 'rb').read()
raw = open(sys.argv[2], 'rb').read()
ROOT = 0x160000          # rootfs offset inside the firmware area
SIZE = 0x3d0000          # what U-Boot writes to flash at 0x10000
hdr = bytearray(stock[0x20000:0x20200])

def need(ok, msg):
    if not ok:
        sys.exit('ERROR: ' + msg)

need(hdr[:4] == bytes.fromhex('03000003'), 'unexpected stock header')
need(struct.unpack_from('<I', hdr, 0x70)[0] == SIZE, 'stock size differs')
need(raw[ROOT-0x200:ROOT-0x1fc] == b'hsqs', 'rootfs not where expected (kernel too big?)')
need(0x200 + len(raw) <= SIZE, 'image too big')

kernel_len = len(raw[:ROOT-0x200].rstrip(b'\0')) + 8
struct.pack_into('<I', hdr, 0x6c, 0x80000000)          # entry point
struct.pack_into('<I', hdr, 0x78, kernel_len)
struct.pack_into('<I', hdr, 0x7c, ROOT)
struct.pack_into('<I', hdr, 0x80, len(raw) - (ROOT-0x200))

fw = (bytes(hdr) + raw).ljust(SIZE, b'\xff')
open(sys.argv[3], 'wb').write(stock[:0x20000] + fw)
print('OK: kernel %d bytes, image written' % kernel_len)
