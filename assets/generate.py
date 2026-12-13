"""Generate the original app icons."""
import math
from pathlib import Path
import struct
import zlib

root = Path(__file__).resolve().parent.parent


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


for size in (86, 108, 128, 172):
    pixels = bytearray()
    for row in range(size):
        pixels.append(0)
        for column in range(size):
            x = (column + 0.5) / size - 0.5
            y = (row + 0.5) / size - 0.5
            radius = math.hypot(x, y)
            if radius > 0.46:
                color = (0, 0, 0, 0)
            elif 0.29 < radius < 0.33 or (abs(x) < 0.017 and -0.22 < y < 0.02) or (
                abs(y - x * 0.55) < 0.023 and 0 <= x < 0.16
            ):
                color = (218, 253, 231, 255)
            else:
                color = (20, 92, 82, 255)
            pixels.extend(color)
    directory = root / "icons" / f"{size}x{size}"
    directory.mkdir(parents=True, exist_ok=True)
    header = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    (directory / "harbour-my-timer.png").write_bytes(
        b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
        + chunk(b"IDAT", zlib.compress(pixels)) + chunk(b"IEND", b"")
    )
