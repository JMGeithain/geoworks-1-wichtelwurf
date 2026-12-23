#!/usr/bin/env python3
"""Zeichnet icon/icon_wichtel.pcx (64 x 40, 8-Bit-PCX): ein Wichtel hinter
einem Schneewall, daneben ein Schneeball. Farbe 13 (durchsichtig) wird Index 0,
1..16 = GEOS-Farbe + 1. Copyright 2026 Johannes Möller, Syhra - Apache License 2.0"""
from pathlib import Path
import struct
import numpy as np
import make_art as ma

W, H = 64, 40
c = ma.C(W, H)
ma.head(c, 23, 26, .88, tip=3, look=1)
c.ell(22, 41, 24, 7, ma.WHITE, ma.BLUE); c.ell(46, 42, 17, 6, ma.WHITE, ma.BLUE); c.rect(8, 37, 56, 40, ma.WHITE)
c.line([12, 38, 30, 38.6], 1.2, ma.LCYAN)
c.line([36, 7, 41, 9], 1.2, ma.LBLUE); c.line([35, 14, 40, 14], 1.2, ma.LBLUE); c.line([37, 21, 42, 19], 1.2, ma.LBLUE)
c.ell(52, 14, 8, 8, ma.WHITE, ma.BLUE); c.d.arc(c.b((46, 8, 58, 20)), 0, 100, fill=ma.LCYAN, width=16)
a = c.done(); img = np.where(a == ma.T, 0, a + 1).tolist()

def rle(row):
    out, i = bytearray(), 0
    while i < len(row):
        n = 1
        while i + n < len(row) and row[i + n] == row[i] and n < 63: n += 1
        if n > 1 or row[i] >= 0xC0: out += bytes((0xC0 | n, row[i]))
        else: out.append(row[i])
        i += n
    return out

hdr = struct.pack('<BBBBHHHHHH', 10, 5, 1, 8, 0, 0, W - 1, H - 1, 72, 72)
hdr += b'\0' * 48 + bytes((0, 1)) + struct.pack('<HH', W, 1) + b'\0' * 58
pal = bytearray(768)
for i, rgb in enumerate(ma.PAL): pal[3 * i + 3:3 * i + 6] = bytes(rgb)
out = Path(__file__).resolve().parent.parent / 'icon' / 'icon_wichtel.pcx'
out.write_bytes(hdr + b''.join(rle(r) for r in img) + b'\x0c' + pal)
ma.rgb(np.where(a == ma.T, 7, a)).resize((512, 320), 0).save(out.parent.parent / 'out' / 'icon.png')
