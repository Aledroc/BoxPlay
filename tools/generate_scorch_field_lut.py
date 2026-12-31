"""Regenerate the immutable 5-phase cold scorch field. No art is copied or changed."""
import math, struct, zlib, pathlib
N = 128
W = 5*N
rows = bytearray()
for y in range(N):
    rows.append(0)
    for x in range(W):
        phase = (x//N)*.17
        qx = (x%N)/(N-1)*4 + phase
        qy = y/(N-1)*5
        f = .25*math.sin(2.4*qx+qy)+.22*math.cos(2.7*qy-qx)+.16*math.sin(4.2*(qx+qy))
        rows.append(max(0,min(255,math.floor((f+.63)/1.26*255+.5))))
def chunk(kind, data):
    return struct.pack(">I",len(data))+kind+data+struct.pack(">I",zlib.crc32(kind+data)&0xffffffff)
png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR",struct.pack(">IIBBBBB",W,N,8,0,0,0,0)) + chunk(b"IDAT",zlib.compress(rows,0)) + chunk(b"IEND",b"")
pathlib.Path("assets/characters/scorch_field_lut.png").write_bytes(png)
