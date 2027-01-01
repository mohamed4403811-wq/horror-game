#!/usr/bin/env python3
"""Generate WARD 9's 25 small, original horror WAV assets.

Run with Python 3: python tools/generate_ward9_audio.py
Only Python's standard library is used.
"""
from pathlib import Path
import math
import random
import struct
import wave

ROOT = Path(__file__).resolve().parent.parent
AUDIO = ROOT / "assets" / "audio"
RATE = 22050
CHANNELS = 1
SAMPLE_WIDTH = 2

# (relative path, sound profile, duration)
ASSETS = [
    ("footsteps/step_1.wav", "footstep", 0.16),
    ("footsteps/step_2.wav", "footstep", 0.15),
    ("footsteps/step_3.wav", "footstep", 0.17),
    ("footsteps/step_4.wav", "footstep", 0.14),
    ("footstep.wav", "footstep", 0.15),
    ("jumpscare.wav", "stinger", 1.15),
    ("monster_roar.wav", "roar", 1.20),
    ("monster_step.wav", "monster_step", 0.30),
    ("ambience.wav", "ambience", 4.00),
    ("door_slam.wav", "slam", 0.75),
    ("heartbeat.wav", "heartbeat", 0.44),
    ("panting.wav", "panting", 0.48),
    ("radio_static.wav", "static", 2.40),
    ("locker.wav", "locker", 0.40),
    ("paper.wav", "paper", 0.25),
    ("door_locked.wav", "locked", 0.32),
    ("door_unlock.wav", "unlock", 0.55),
    ("door_open.wav", "creak", 0.58),
    ("glass_step.wav", "glass_step", 0.18),
    ("glass_shatter.wav", "glass", 0.58),
    ("alarm_siren.wav", "siren", 1.60),
    ("power_down.wav", "power", 1.40),
    ("spark.wav", "spark", 0.32),
    ("key_pickup.wav", "key_pickup", 0.36),
    ("battery_pickup.wav", "battery_pickup", 0.42),
]


def synthesize(profile, duration, seed):
    rng = random.Random(seed)
    count = int(RATE * duration)
    raw = [0.0] * count
    noise_state = 0.0
    phase = 0.0

    for i in range(count):
        t = i / RATE
        n = rng.uniform(-1.0, 1.0)
        noise_state = noise_state * 0.78 + n * 0.22
        if profile in ("footstep", "glass_step"):
            env = math.exp(-t * (27.0 if profile == "footstep" else 34.0))
            tone = math.sin(2 * math.pi * (82 - 170 * t) * t) * 0.78
            raw[i] = env * (tone + noise_state * (0.48 if profile == "footstep" else 0.72))
        elif profile == "stinger":
            env = min(1.0, t / 0.018) * math.exp(-t * 3.0)
            raw[i] = env * (0.8 * math.sin(2 * math.pi * (52 - 12*t) * t)
                            + 0.55 * math.sin(2 * math.pi * 760 * t)
                            + 0.42 * math.sin(2 * math.pi * 1110 * t) + n * 0.28)
        elif profile == "roar":
            env = min(1.0, t / 0.05) * math.exp(-t * 2.15)
            raw[i] = env * (0.85 * math.sin(2*math.pi*(82+13*math.sin(2*math.pi*24*t))*t)
                            + 0.52 * math.sin(2*math.pi*(310-70*t)*t) + noise_state*0.7)
        elif profile == "monster_step":
            env = math.exp(-t * 15)
            raw[i] = env * (1.05*math.sin(2*math.pi*(48-55*t)*t) + noise_state*0.72)
        elif profile == "ambience":
            raw[i] = (0.42*math.sin(2*math.pi*42*t) + 0.32*math.sin(2*math.pi*43.5*t)
                      + 0.18*math.sin(2*math.pi*63*t) + noise_state*0.22)
        elif profile == "slam":
            env = math.exp(-t * 8)
            raw[i] = env * (1.1*math.sin(2*math.pi*(58-28*t)*t) + noise_state*1.0)
        elif profile == "heartbeat":
            a = math.sin(2*math.pi*46*t)*math.exp(-t*22)*0.95
            b = math.sin(2*math.pi*52*(t-0.16))*math.exp(-(t-0.16)*26)*0.72 if t > 0.16 else 0
            raw[i] = a+b
        elif profile == "panting":
            env = max(0.0, math.sin(math.pi*t/duration))
            raw[i] = noise_state * env * 0.75
        elif profile == "static":
            mod = 0.45 + 0.55*abs(math.sin(2*math.pi*1.3*t)*math.sin(2*math.pi*4.7*t))
            raw[i] = (n-noise_state*0.4)*0.52*mod + 0.08*math.sin(2*math.pi*380*t)
        elif profile == "locker":
            raw[i] = (0.38*math.sin(2*math.pi*(260+40*math.sin(2*math.pi*14*t))*t)*math.exp(-t*9)
                      + 0.65*math.sin(2*math.pi*95*t)*math.exp(-t*24))
        elif profile == "paper":
            env = math.sin(math.pi*t/duration)
            raw[i] = (n-noise_state*0.75)*env*0.58
        elif profile == "locked":
            raw[i] = (0.7*math.sin(2*math.pi*140*t)*math.exp(-t*28)
                      + (0.6*math.sin(2*math.pi*165*(t-0.12))*math.exp(-(t-0.12)*30) if t > 0.12 else 0)
                      + n*math.exp(-t*20)*0.2)
        elif profile == "unlock":
            raw[i] = (0.6*math.sin(2*math.pi*420*t)*math.exp(-t*18)
                      + 0.5*math.sin(2*math.pi*(180+140*t)*t)*math.exp(-t*7))
        elif profile == "creak":
            env = math.sin(math.pi*t/duration)
            raw[i] = env*(0.45*math.sin(2*math.pi*(210+55*math.sin(2*math.pi*7*t))*t)
                          + 0.22*math.sin(2*math.pi*425*t)) + 0.5*math.sin(2*math.pi*120*t)*math.exp(-t*28)
        elif profile == "glass":
            env = math.exp(-t*11)
            raw[i] = (n-noise_state*0.86)*env*0.9 + env*0.22*sum(
                math.sin(2*math.pi*f*t) for f in (3400, 4750, 6120))
        elif profile == "siren":
            sweep = 420 + math.sin(2*math.pi*0.625*t)*190
            gate = 0.85 if t % 0.8 < 0.62 else 0.15
            raw[i] = gate*(0.55*math.sin(2*math.pi*sweep*t)+0.2*math.sin(2*math.pi*sweep*1.5*t))
        elif profile == "power":
            freq = max(24, 180*math.exp(-t*1.7))
            raw[i] = 0.8*math.sin(2*math.pi*freq*t)*math.exp(-t*1.2) + n*math.exp(-t*25)*0.7
        elif profile == "spark":
            env = math.exp(-t*12.0)
            crackle = n * (0.75 if rng.random() < 0.42 else 0.18)
            raw[i] = env * (0.52*math.sin(2*math.pi*(1250-520*t)*t) + crackle*0.72)
        elif profile == "key_pickup":
            env = math.exp(-t*8.5)
            raw[i] = env * (0.48*math.sin(2*math.pi*880*t) + 0.36*math.sin(2*math.pi*1320*t) + 0.22*math.sin(2*math.pi*1760*t))
        elif profile == "battery_pickup":
            sweep = 520.0 + 680.0*min(1.0, t/max(duration, 0.001))
            env = math.sin(math.pi*min(1.0, t/max(duration, 0.001))) * math.exp(-t*1.1)
            raw[i] = env * (0.52*math.sin(2*math.pi*sweep*t) + 0.24*math.sin(2*math.pi*sweep*1.5*t))
        phase += 0.0

    # Short corridor reflections: two quiet, progressively darker echoes.
    delay1 = int(RATE * 0.085)
    delay2 = int(RATE * 0.153)
    for i in range(count):
        echo = (raw[i-delay1]*0.16 if i >= delay1 else 0.0)
        echo += (raw[i-delay2]*0.07 if i >= delay2 else 0.0)
        # Gentle saturation prevents harsh digital peaks.
        raw[i] = math.tanh((raw[i] + echo) * 1.18) * 0.82

    pcm = bytearray()
    for value in raw:
        sample = max(-32768, min(32767, int(value * 32767)))
        pcm.extend(struct.pack("<h", sample))
    return bytes(pcm)


def main():
    AUDIO.mkdir(parents=True, exist_ok=True)
    total_bytes = 0
    print("WARD 9 audio generation")
    print(f"Project: {ROOT}")
    print(f"Format: {RATE} Hz | 16-bit PCM | Mono")
    print("-" * 64)

    for index, (relative, profile, duration) in enumerate(ASSETS, start=1):
        destination = AUDIO / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        frames = synthesize(profile, duration, 9000 + index)
        with wave.open(str(destination), "wb") as wav:
            wav.setnchannels(CHANNELS)
            wav.setsampwidth(SAMPLE_WIDTH)
            wav.setframerate(RATE)
            wav.writeframes(frames)

        # Re-open every output and validate its WAV header and PCM layout.
        with wave.open(str(destination), "rb") as check:
            assert check.getnchannels() == CHANNELS, f"Bad channel count: {relative}"
            assert check.getsampwidth() == SAMPLE_WIDTH, f"Bad sample width: {relative}"
            assert check.getframerate() == RATE, f"Bad sample rate: {relative}"
            assert check.getcomptype() == "NONE", f"Not uncompressed PCM: {relative}"
            assert check.getnframes() == len(frames) // SAMPLE_WIDTH, f"Bad frame count: {relative}"
            check.readframes(check.getnframes())

        size = destination.stat().st_size
        total_bytes += size
        print(f"[OK] {relative:<30} {size:>8,} bytes")

    print("-" * 64)
    print(f"Generated and validated: {len(ASSETS)} / {len(ASSETS)} WAV files")
    print(f"Total size: {total_bytes:,} bytes ({total_bytes / (1024*1024):.2f} MiB)")
    if total_bytes >= 5 * 1024 * 1024:
        raise SystemExit("ERROR: generated audio exceeds the 5 MB limit.")
    print("All files are valid 16-bit PCM Mono WAV at 22050 Hz.")


if __name__ == "__main__":
    main()
