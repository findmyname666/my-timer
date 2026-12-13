"""Generate the original app icon and four PCM cue sounds."""
import math
from pathlib import Path
import struct
import wave
import zlib

root = Path(__file__).resolve().parent.parent
rate = 44100
tones = {
    "start": [(520, 0.17), (780, 0.24)],
    "first": [(1000, 0.28)],
    "second": [(1240, 0.16), (0, 0.09), (1240, 0.16)],
    "end": [(620, 0.65)],
}

for name, notes in tones.items():
    samples = bytearray()
    for frequency, length in notes:
        count = round(rate * length)
        for sample in range(count):
            time = sample / rate
            envelope = min(1.0, time / 0.008, (count - sample) / (rate * 0.06))
            signal = math.sin(2 * math.pi * frequency * time)
            samples.extend(struct.pack("<h", round(23000 * envelope * signal)))
    with wave.open(str(root / "sounds" / (name + ".wav")), "wb") as track:
        track.setparams((1, 2, rate, 0, "NONE", "not compressed"))
        track.writeframes(samples)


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
