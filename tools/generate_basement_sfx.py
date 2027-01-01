#!/usr/bin/env python3
"""Synthesize the S-09 basement SFX into assets/audio/events/ (Python 3.10+, numpy)."""
from __future__ import annotations

import argparse
import os
import struct
import sys
import wave
from pathlib import Path

try:
    import numpy as np
except ImportError:
    sys.exit("numpy is missing. Run: py -m pip install numpy")

SR = 48_000
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio" / "events"


def band_noise(rng: np.random.Generator, n: int, low: float, high: float) -> np.ndarray:
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    spec *= 1 / np.sqrt(1 + (low / np.maximum(f, 1)) ** 6) / np.sqrt(1 + (f / high) ** 6)
    x = np.fft.irfft(spec, n)
    return x / (np.max(np.abs(x)) + 1e-12)


def room_ir(rng: np.random.Generator, seconds: float, decay: float, cutoff: float) -> np.ndarray:
    n = int(seconds * SR)
    t = np.arange(n) / SR
    ir = band_noise(rng, n, 90, cutoff) * np.exp(-t / decay) * np.clip((t - 0.02) / 0.03, 0, 1)
    ir *= 0.55 / np.sqrt(np.sum(ir ** 2))
    for delay, gain in [(0.017, 0.35), (0.031, 0.26), (0.047, 0.2), (0.083, 0.14)]:
        ir[int(delay * SR)] += gain
    ir[0] = 1.0
    return ir


def normalize(x: np.ndarray, peak_db: float) -> np.ndarray:
    return x * (10 ** (peak_db / 20) / np.max(np.abs(x)))


def iron_door() -> np.ndarray:
    rng = np.random.default_rng(909)
    n = int(1.6 * SR)
    dry = np.zeros(n)

    def add(start: float, sound: np.ndarray, gain: float) -> None:
        i = int(start * SR)
        length = min(len(sound), n - i)
        dry[i:i + length] += sound[:length] * gain

    def clank(freqs: tuple[float, ...], decay: float) -> np.ndarray:
        t = np.arange(int(0.6 * SR)) / SR
        ring = sum(np.sin(2 * np.pi * f * t + rng.random() * 6.28) * np.exp(-t / (decay / (1 + i * 0.35)))
                   for i, f in enumerate(freqs))
        hit = band_noise(rng, len(t), 700, 7000) * np.exp(-t / 0.012)
        return normalize(ring / len(freqs) * 2 + hit, 0) * np.clip(t / 0.001, 0, 1)

    add(0.03, clank((417, 1093, 1741, 2683, 3920), 0.16), 0.55)
    add(0.16, clank((173, 461, 887, 1519, 2311), 0.28), 0.95)

    m = int(1.05 * SR)
    t = np.arange(m) / SR
    rate = np.interp(t, [0, 0.25, 0.6, 1.05], [38, 74, 55, 29])
    rate = rate * (1 + 0.18 * band_noise(rng, m, 2, 14))
    phase = np.cumsum(rate) / SR
    pulses = np.zeros(m)
    hits = np.flatnonzero(np.diff(np.floor(phase)) > 0)
    pulses[hits] = rng.uniform(0.5, 1.0, len(hits))
    ir_t = np.arange(int(0.12 * SR)) / SR
    body = sum(g * np.sin(2 * np.pi * f * ir_t) * np.exp(-ir_t / d)
               for f, g, d in [(112, 1.0, 0.05), (236, 0.8, 0.035), (590, 0.5, 0.018), (1270, 0.25, 0.009)])
    groan = np.convolve(pulses, body)[:m] + 0.12 * band_noise(rng, m, 150, 900)
    groan *= np.interp(t, [0, 0.12, 0.5, 0.75, 1.05], [0, 1, 0.65, 0.9, 0])
    add(0.34, normalize(groan, 0), 0.6)

    wet = np.convolve(dry, room_ir(rng, 1.1, 0.28, 2600))[:n]
    wet *= np.clip((1.6 - np.arange(n) / SR) / 0.18, 0, 1)
    return normalize(wet, -4.0)


def water_drip() -> np.ndarray:
    rng = np.random.default_rng(13)
    n = 8 * SR
    dry = np.zeros(n)

    def drop(size: float) -> np.ndarray:
        t = np.arange(int(0.09 * SR)) / SR
        impact = band_noise(rng, len(t), 1500, 9000) * np.exp(-t / 0.0015)
        start = rng.uniform(520, 900) / size
        freq = start * (1 + 7 * t)
        bubble = np.sin(2 * np.pi * np.cumsum(freq) / SR) * np.exp(-t / (0.011 * size))
        bubble *= np.clip((t - 0.004) / 0.002, 0, 1)
        splash = band_noise(rng, len(t), 500, 3200) * np.exp(-t / 0.018)
        return (0.7 * impact + 0.55 * bubble + 0.3 * splash) * np.clip((0.09 - t) / 0.01, 0, 1)

    for when, gain, size in [(0.42, 1.0, 1.0), (1.93, 0.45, 0.75), (2.21, 0.22, 0.7), (3.70, 0.75, 1.35),
                             (5.06, 0.35, 0.9), (6.48, 0.9, 1.15), (7.35, 0.25, 0.8)]:
        sound = drop(size)
        idx = (int(when * SR) + np.arange(len(sound))) % n
        dry[idx] += gain * sound

    ir = room_ir(rng, 2.2, 0.48, 3200)
    wet = np.fft.irfft(np.fft.rfft(dry) * np.fft.rfft(ir, n), n)
    wet = normalize(wet, 0) + 0.006 * band_noise(rng, n, 40, 350)
    return normalize(wet, -6.0)


def write_wav(path: Path, x: np.ndarray, loop: bool) -> None:
    dither = np.random.default_rng(1)
    noise = dither.random(len(x)) - dither.random(len(x))
    pcm = np.clip(np.round(x * 32767 + noise), -32768, 32767).astype("<i2")
    tmp = path.with_name(path.name + ".part")
    with wave.open(str(tmp), "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(SR)
        wav.writeframes(pcm.tobytes())
    if loop:
        smpl = struct.pack("<9I6I", 0, 0, 1_000_000_000 // SR, 60, 0, 0, 0, 1, 0,
                           0, 0, 0, len(x) - 1, 0, 0)
        with tmp.open("r+b") as fh:
            fh.seek(0, os.SEEK_END)
            fh.write(b"smpl" + struct.pack("<I", len(smpl)) + smpl)
            size = fh.tell()
            fh.seek(4)
            fh.write(struct.pack("<I", size - 8))
    os.replace(tmp, path)


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate S-09 basement SFX.")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    for name, build, loop in [("s09_iron_door.wav", iron_door, False), ("basement_water_drip.wav", water_drip, True)]:
        x = build()
        if not args.dry_run:
            OUT.mkdir(parents=True, exist_ok=True)
            write_wav(OUT / name, x, loop)
        print(f"{name}: {len(x)/SR:.2f}s peak {20*np.log10(np.max(np.abs(x))):.1f} dBFS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
