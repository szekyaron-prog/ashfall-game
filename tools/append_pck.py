"""Append a Godot .pck to an executable as a self-contained pack.
Layout read by Godot: [exe][pck][u64 pck size][u32 'GDPC']"""
import struct
import sys

exe, pck = sys.argv[1], sys.argv[2]
data = open(pck, 'rb').read()
with open(exe, 'ab') as f:
    pad = (-f.tell()) % 64
    f.write(b'\0' * pad)
    f.write(data)
    f.write(struct.pack('<Q', len(data)))
    f.write(b'GDPC')
print(f'appended {len(data)} bytes')
