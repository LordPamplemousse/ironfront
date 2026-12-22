"""Remplace l'icône Godot de l'exe Windows exporté par icon.png, sans rcedit.

Usage : python3 tools/patch_exe_icon.py export/DEADFRAME.exe icon.png
Les icônes 16 à 128 px sont réécrites à taille identique (DIB 32 bits) et la
256 px en PNG (plus petit que l'original) : le pack de jeu collé à la fin de
l'exe ne bouge pas.
"""
import io
import struct
import sys

import pefile
from PIL import Image


def dib(img: Image.Image, n: int) -> bytes:
    im = img.resize((n, n), Image.NEAREST if n >= 32 else Image.LANCZOS).convert("RGBA")
    head = struct.pack("<IiiHHIIiiII", 40, n, n * 2, 1, 32, 0, 0, 0, 0, 0, 0)
    px = bytearray()
    for y in range(n - 1, -1, -1):
        for x in range(n):
            r, g, b, a = im.getpixel((x, y))
            px += bytes((b, g, r, a))
    mask = bytes(((n + 31) // 32) * 4 * n)
    return head + bytes(px) + mask


def main(exe: str, png: str) -> None:
    src = Image.open(png)
    pe = pefile.PE(exe, fast_load=True)
    pe.parse_data_directories(directories=[pefile.DIRECTORY_ENTRY["IMAGE_DIRECTORY_ENTRY_RESOURCE"]])
    icons = {}
    group = None
    for t in pe.DIRECTORY_ENTRY_RESOURCE.entries:
        if t.id == 3:
            for e in t.directory.entries:
                icons[e.id] = e.directory.entries[0].data.struct
        elif t.id == 14:
            group = t.directory.entries[0].directory.entries[0].data.struct
    gdata = bytearray(pe.get_data(group.OffsetToData, group.Size))
    count = struct.unpack("<H", gdata[4:6])[0]
    for i in range(count):
        off = 6 + i * 14
        w, h, _, _, _, _, size, rid = struct.unpack("<BBBBHHIH", gdata[off:off + 14])
        n = w or 256
        st = icons[rid]
        if n == 256:
            buf = io.BytesIO()
            src.resize((256, 256), Image.NEAREST).save(buf, "PNG", optimize=True)
            data = buf.getvalue()
        else:
            data = dib(src, n)
        if len(data) > st.Size:
            raise SystemExit("icône %d px trop grande (%d > %d)" % (n, len(data), st.Size))
        pe.set_bytes_at_rva(st.OffsetToData, data + bytes(st.Size - len(data)))
        st.Size = len(data)
        struct.pack_into("<I", gdata, off + 8, len(data))
    pe.set_bytes_at_rva(group.OffsetToData, bytes(gdata))
    out = pe.write()
    pe.close()
    open(exe, "wb").write(out)
    print("icône remplacée dans", exe)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
