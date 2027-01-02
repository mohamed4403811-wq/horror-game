#!/usr/bin/env python3
import math
import os
import random
import struct
import wave

SAMPLE_RATE = 44100
OUTPUT_DIR = os.path.join("assets", "audio", "scares")


def _write_wav(name, duration, synthesizer):
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    path = os.path.join(OUTPUT_DIR, name + ".wav")
    with wave.open(path, "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for index in range(int(duration * SAMPLE_RATE)):
            time = index / SAMPLE_RATE
            sample = max(-1.0, min(1.0, synthesizer(time, index)))
            frames.extend(struct.pack("<h", int(sample * 32767)))
        output.writeframes(frames)


def metallic_knock(time, index):
    envelope = math.exp(-time * 8.0)
    tone = math.sin(2 * math.pi * 174.0 * time) + 0.55 * math.sin(2 * math.pi * 311.0 * time)
    noise = random.Random(index).uniform(-1.0, 1.0) * math.exp(-time * 24.0)
    return (tone * 0.42 + noise * 0.22) * envelope


def glass_tap(time, index):
    envelope = math.exp(-time * 11.0)
    tone = math.sin(2 * math.pi * 720.0 * time) + 0.45 * math.sin(2 * math.pi * 1130.0 * time)
    noise = random.Random(index).uniform(-1.0, 1.0) * math.exp(-time * 32.0)
    return (tone * 0.32 + noise * 0.10) * envelope


def pipe_clang(time, index):
    envelope = math.exp(-time * 4.5)
    tone = sum(math.sin(2 * math.pi * frequency * time) for frequency in (96.0, 143.0, 211.0, 337.0))
    noise = random.Random(index).uniform(-1.0, 1.0) * math.exp(-time * 16.0)
    return (tone * 0.14 + noise * 0.12) * envelope


def cctv_static(time, index):
    rng = random.Random(index)
    burst = 1.0 if 0.18 < time < 0.72 else 0.18
    noise = rng.uniform(-1.0, 1.0)
    crack = 0.7 if rng.random() < 0.035 else 0.0
    return noise * burst * 0.24 + crack


def nurse_bell(time, index):
    envelope = math.exp(-time * 2.8)
    tone = math.sin(2 * math.pi * 880.0 * time) + 0.6 * math.sin(2 * math.pi * 1320.0 * time)
    return tone * 0.22 * envelope


def fluorescent_hum(time, index):
    hum = math.sin(2 * math.pi * 120.0 * time)
    buzz = 0.18 * math.sin(2 * math.pi * 360.0 * time)
    ripple = 0.04 * math.sin(2 * math.pi * 3.1 * time)
    noise = random.Random(index).uniform(-1.0, 1.0) * 0.012
    return (hum * 0.10 + buzz + ripple + noise) * 0.35


def cold_ambience(time, index):
    rng = random.Random(index)
    low = math.sin(2 * math.pi * 38.0 * time) * 0.12
    drift = math.sin(2 * math.pi * 0.07 * time) * 0.035
    air = rng.uniform(-1.0, 1.0) * 0.018
    return low + drift + air


def main():
    _write_wav("metallic_knock", 1.1, metallic_knock)
    _write_wav("muffled_glass_tap", 0.8, glass_tap)
    _write_wav("distant_pipe_clang", 1.5, pipe_clang)
    _write_wav("cctv_static_burst", 1.0, cctv_static)
    _write_wav("nurse_bell_chime", 1.2, nurse_bell)
    _write_wav("fluorescent_hum", 3.0, fluorescent_hum)
    _write_wav("cold_hospital_ambience", 8.0, cold_ambience)

    source_by_scare = {
        "SC_1F_01": ("cctv_static_burst", cctv_static, 1.0),
        "SC_1F_02": ("cctv_static_burst", cctv_static, 1.0),
        "SC_1F_03": ("muffled_glass_tap", glass_tap, 0.8),
        "SC_B1_01": ("distant_pipe_clang", pipe_clang, 1.5),
        "SC_B1_02": ("distant_pipe_clang", pipe_clang, 1.5),
        "SC_S09_01": ("distant_pipe_clang", pipe_clang, 1.5),
        "SC_2F_01": ("muffled_glass_tap", glass_tap, 0.8),
        "SC_2F_02": ("nurse_bell_chime", nurse_bell, 1.2),
        "SC_2F_03": ("metallic_knock", metallic_knock, 1.1),
        "SC_3F_01": ("fluorescent_hum", fluorescent_hum, 3.0),
        "SC_3F_02": ("fluorescent_hum", fluorescent_hum, 3.0),
        "SC_3F_03": ("muffled_glass_tap", glass_tap, 0.8),
    }
    for name in [
        "SC_1F_01", "SC_1F_02", "SC_1F_03",
        "SC_B1_01", "SC_B1_02", "SC_S09_01",
        "SC_2F_01", "SC_2F_02", "SC_2F_03",
        "SC_3F_01", "SC_3F_02", "SC_3F_03",
    ]:
        _, synthesizer, duration = source_by_scare[name]
        _write_wav(name, duration, synthesizer)


if __name__ == "__main__":
    main()
