#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Generate WARD 9 audio assets on Windows.

- Keeps the original 25 procedural WAV assets and their paths.
- Generates four Egyptian-Arabic lore narrations at assets/audio/lore/note_N.ogg.
- Generates all six Phase 9E event sounds at assets/audio/events/.
- Procedural SFX are synthesized locally; narration uses online Edge TTS.

Run from the project root (or from anywhere):
    py tools/generate_ward9_audio.py

Python: 3.10+
"""
from __future__ import annotations

import asyncio
import math
import random
import subprocess
import tempfile
import time
import wave
from pathlib import Path

import edge_tts
import imageio_ffmpeg
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
AUDIO = ROOT / "assets" / "audio"
LORE_AUDIO = AUDIO / "lore"
EVENT_AUDIO = AUDIO / "events"
RATE = 22050
CHANNELS = 1
SAMPLE_WIDTH = 2

# Original paths retained so existing HorrorSFX references keep working.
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

# Voice IDs are Microsoft Edge online neural voices.
# Egyptian Arabic currently has Salma (female) and Shakir (male).
# The three male roles share Shakir, differentiated by rate, pitch and DSP.
VOICE_JOBS = [
    {
        "path": "lore/note_1.ogg",
        "name": "note_1 — الممرضة",
        "text": "الدكتور حسن قالّي أسيب خانة وقت الخروج فاضية، وقال إنه هيظبط الورق بنفسه آخر الوردية. بس أنا مش مرتاحة... أنا لسه في العنبر، ومع ذلك سمعت إن اسمي اتسجل إني مشيت.",
        "voice": "ar-EG-SalmaNeural",
        "rate": "-5%",
        "pitch": "+1Hz",
        "profile": "tape_nurse",
    },
    {
        "path": "lore/note_2.ogg",
        "name": "note_2 — دكتور حسن",
        "text": "لازم أوضح نقطة مهمة: المريض 09 مش شاهد موثوق. عنده عادة غريبة إنه يكرر أصوات الطاقم اللي بيسمعها من السماعات. لو سمعتوا صوتي أو صوت الممرضة بعد فصل الكهرباء، ما تعتمدوش عليه. ممكن يكون تسجيل قديم. وبالمناسبة، السجل الإلكتروني بيتقفل تلقائي ومحدش يقدر يغيّر بياناته.",
        "voice": "ar-EG-ShakirNeural",
        "rate": "-4%",
        "pitch": "-3Hz",
        "profile": "tape_doctor",
    },
    {
        "path": "lore/note_3.ogg",
        "name": "note_3 — المريض 09",
        "text": "أنا ما خرجتش من الأوضة... والله ما خرجت. في حد فتح الباب من برّه وقال لي: استنى هنا ومتردش على حد. وبعدها سمعت صوت الدكتور من السماعة بيقول إن أنا هربت. هو ليه بيقول كده؟",
        "voice": "ar-EG-ShakirNeural",
        "rate": "-12%",
        "pitch": "-8Hz",
        "profile": "tape_patient",
    },
    {
        "path": "lore/note_4.ogg",
        "name": "note_4 — فني الكهرباء",
        "text": "أنا راجعت لوحة B-3 قبل ما النور يقطع. فيه خط كهربا مكمل شغال لوحده، ومش ظاهر في المخطط الرسمي. الخط نازل لمكان مش موجود في خرائط المستشفى. سألت عنه، واتقال لي ما أقربش منه تاني.",
        "voice": "ar-EG-ShakirNeural",
        "rate": "+4%",
        "pitch": "+2Hz",
        "profile": "tape_technician",
    },
    {
        "path": "events/event_01_nurse.ogg",
        "name": "event_01_nurse — نداء الممرضة",
        "text": "إنت لسه هنا؟ المفروض تكون مشيت من زمان.",
        "voice": "ar-EG-SalmaNeural",
        "rate": "-3%",
        "pitch": "+1Hz",
        "profile": "pa_nurse",
    },
    {
        "path": "events/event_05_doctor.ogg",
        "name": "event_05_doctor — نداء دكتور حسن",
        "text": "مش كل حاجة مكتوبة في سجلات المستشفى حقيقية.",
        "voice": "ar-EG-ShakirNeural",
        "rate": "-4%",
        "pitch": "-3Hz",
        "profile": "pa_doctor",
    },
    {
        "path": "events/event_06_patient09.ogg",
        "name": "event_06_patient09 — نداء المريض 09",
        "text": "إنت وصلت... بس السؤال، هتصدق مين؟",
        "voice": "ar-EG-ShakirNeural",
        "rate": "-12%",
        "pitch": "-8Hz",
        "profile": "pa_patient",
    },
]


def synthesize(profile: str, duration: float, seed: int) -> bytes:
    """Original procedural sound generator retained for the existing 25 files."""
    rng = random.Random(seed)
    count = int(RATE * duration)
    raw = [0.0] * count
    noise_state = 0.0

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
            raw[i] = env * (0.8 * math.sin(2 * math.pi * (52 - 12 * t) * t)
                            + 0.55 * math.sin(2 * math.pi * 760 * t)
                            + 0.42 * math.sin(2 * math.pi * 1110 * t) + n * 0.28)
        elif profile == "roar":
            env = min(1.0, t / 0.05) * math.exp(-t * 2.15)
            raw[i] = env * (0.85 * math.sin(2 * math.pi * (82 + 13 * math.sin(2 * math.pi * 24 * t)) * t)
                            + 0.52 * math.sin(2 * math.pi * (310 - 70 * t) * t) + noise_state * 0.7)
        elif profile == "monster_step":
            env = math.exp(-t * 15)
            raw[i] = env * (1.05 * math.sin(2 * math.pi * (48 - 55 * t) * t) + noise_state * 0.72)
        elif profile == "ambience":
            raw[i] = (0.42 * math.sin(2 * math.pi * 42 * t) + 0.32 * math.sin(2 * math.pi * 43.5 * t)
                      + 0.18 * math.sin(2 * math.pi * 63 * t) + noise_state * 0.22)
        elif profile == "slam":
            env = math.exp(-t * 8)
            raw[i] = env * (1.1 * math.sin(2 * math.pi * (58 - 28 * t) * t) + noise_state)
        elif profile == "heartbeat":
            a = math.sin(2 * math.pi * 46 * t) * math.exp(-t * 22) * 0.95
            b = math.sin(2 * math.pi * 52 * (t - 0.16)) * math.exp(-(t - 0.16) * 26) * 0.72 if t > 0.16 else 0
            raw[i] = a + b
        elif profile == "panting":
            env = max(0.0, math.sin(math.pi * t / duration))
            raw[i] = noise_state * env * 0.75
        elif profile == "static":
            mod = 0.45 + 0.55 * abs(math.sin(2 * math.pi * 1.3 * t) * math.sin(2 * math.pi * 4.7 * t))
            raw[i] = (n - noise_state * 0.4) * 0.52 * mod + 0.08 * math.sin(2 * math.pi * 380 * t)
        elif profile == "locker":
            raw[i] = (0.38 * math.sin(2 * math.pi * (260 + 40 * math.sin(2 * math.pi * 14 * t)) * t) * math.exp(-t * 9)
                      + 0.65 * math.sin(2 * math.pi * 95 * t) * math.exp(-t * 24))
        elif profile == "paper":
            env = math.sin(math.pi * t / duration)
            raw[i] = (n - noise_state * 0.75) * env * 0.58
        elif profile == "locked":
            raw[i] = (0.7 * math.sin(2 * math.pi * 140 * t) * math.exp(-t * 28)
                      + (0.6 * math.sin(2 * math.pi * 165 * (t - 0.12)) * math.exp(-(t - 0.12) * 30) if t > 0.12 else 0)
                      + n * math.exp(-t * 20) * 0.2)
        elif profile == "unlock":
            raw[i] = (0.6 * math.sin(2 * math.pi * 420 * t) * math.exp(-t * 18)
                      + 0.5 * math.sin(2 * math.pi * (180 + 140 * t) * t) * math.exp(-t * 7))
        elif profile == "creak":
            env = math.sin(math.pi * t / duration)
            raw[i] = (env * (0.45 * math.sin(2 * math.pi * (210 + 55 * math.sin(2 * math.pi * 7 * t)) * t)
                             + 0.22 * math.sin(2 * math.pi * 425 * t))
                      + 0.5 * math.sin(2 * math.pi * 120 * t) * math.exp(-t * 28))
        elif profile == "glass":
            env = math.exp(-t * 11)
            raw[i] = (n - noise_state * 0.86) * env * 0.9 + env * 0.22 * sum(
                math.sin(2 * math.pi * f * t) for f in (3400, 4750, 6120))
        elif profile == "siren":
            sweep = 420 + math.sin(2 * math.pi * 0.625 * t) * 190
            gate = 0.85 if t % 0.8 < 0.62 else 0.15
            raw[i] = gate * (0.55 * math.sin(2 * math.pi * sweep * t) + 0.2 * math.sin(2 * math.pi * sweep * 1.5 * t))
        elif profile == "power":
            freq = max(24, 180 * math.exp(-t * 1.7))
            raw[i] = 0.8 * math.sin(2 * math.pi * freq * t) * math.exp(-t * 1.2) + n * math.exp(-t * 25) * 0.7
        elif profile == "spark":
            env = math.exp(-t * 12.0)
            crackle = n * (0.75 if rng.random() < 0.42 else 0.18)
            raw[i] = env * (0.52 * math.sin(2 * math.pi * (1250 - 520 * t) * t) + crackle * 0.72)
        elif profile == "key_pickup":
            env = math.exp(-t * 8.5)
            raw[i] = env * (0.48 * math.sin(2 * math.pi * 880 * t) + 0.36 * math.sin(2 * math.pi * 1320 * t)
                            + 0.22 * math.sin(2 * math.pi * 1760 * t))
        elif profile == "battery_pickup":
            sweep = 520.0 + 680.0 * min(1.0, t / max(duration, 0.001))
            env = math.sin(math.pi * min(1.0, t / max(duration, 0.001))) * math.exp(-t * 1.1)
            raw[i] = env * (0.52 * math.sin(2 * math.pi * sweep * t) + 0.24 * math.sin(2 * math.pi * sweep * 1.5 * t))

    # Two quiet corridor reflections, matching the previous generator's sound.
    delay1 = int(RATE * 0.085)
    delay2 = int(RATE * 0.153)
    for i in range(count):
        echo = (raw[i - delay1] * 0.16 if i >= delay1 else 0.0)
        echo += (raw[i - delay2] * 0.07 if i >= delay2 else 0.0)
        raw[i] = math.tanh((raw[i] + echo) * 1.18) * 0.82

    values = np.asarray(raw, dtype=np.float32)
    return float_to_pcm16(values)


def float_to_pcm16(samples: np.ndarray) -> bytes:
    """Convert normalized float samples to little-endian signed 16-bit PCM."""
    clipped = np.clip(np.asarray(samples, dtype=np.float32), -1.0, 1.0)
    return (clipped * 32767.0).astype("<i2").tobytes()


def write_pcm_wav(destination: Path, pcm: bytes) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(destination), "wb") as wav:
        wav.setnchannels(CHANNELS)
        wav.setsampwidth(SAMPLE_WIDTH)
        wav.setframerate(RATE)
        wav.writeframes(pcm)


def write_float_wav(destination: Path, samples: np.ndarray) -> None:
    write_pcm_wav(destination, float_to_pcm16(samples))


def validate_wav(path: Path) -> tuple[float, int]:
    """Validate PCM layout and return (duration_seconds, file_size_bytes)."""
    with wave.open(str(path), "rb") as wav:
        if wav.getnchannels() != CHANNELS:
            raise RuntimeError(f"Bad channel count: {path}")
        if wav.getsampwidth() != SAMPLE_WIDTH:
            raise RuntimeError(f"Bad sample width: {path}")
        if wav.getframerate() != RATE:
            raise RuntimeError(f"Bad sample rate: {path}")
        if wav.getcomptype() != "NONE":
            raise RuntimeError(f"Not uncompressed PCM: {path}")
        frame_count = wav.getnframes()
        if frame_count <= 0:
            raise RuntimeError(f"Empty WAV: {path}")
        wav.readframes(frame_count)
    return frame_count / RATE, path.stat().st_size


def lowpass(samples: np.ndarray, cutoff_hz: float) -> np.ndarray:
    """Simple stable one-pole low-pass filter (no external DSP library)."""
    x = np.asarray(samples, dtype=np.float32)
    if x.size == 0:
        return x.copy()
    cutoff = min(max(float(cutoff_hz), 10.0), RATE * 0.45)
    coeff = 1.0 - math.exp(-2.0 * math.pi * cutoff / RATE)
    y = np.empty_like(x)
    previous = float(x[0])
    y[0] = previous
    for i in range(1, x.size):
        previous += coeff * (float(x[i]) - previous)
        y[i] = previous
    return y


def highpass(samples: np.ndarray, cutoff_hz: float) -> np.ndarray:
    x = np.asarray(samples, dtype=np.float32)
    return x - lowpass(x, cutoff_hz)


def bandpass(samples: np.ndarray, low_hz: float, high_hz: float) -> np.ndarray:
    return highpass(lowpass(samples, high_hz), low_hz)


def add_echo(samples: np.ndarray, delays: tuple[float, ...], gains: tuple[float, ...]) -> np.ndarray:
    x = np.asarray(samples, dtype=np.float32)
    tail = max((int(delay * RATE) for delay in delays), default=0)
    out = np.zeros(x.size + tail, dtype=np.float32)
    out[:x.size] = x
    for delay, gain in zip(delays, gains):
        offset = int(delay * RATE)
        if offset > 0:
            out[offset:offset + x.size] += x * float(gain)
    return out


def fade_edges(samples: np.ndarray, fade_seconds: float = 0.018) -> np.ndarray:
    x = np.asarray(samples, dtype=np.float32).copy()
    fade_n = min(int(fade_seconds * RATE), x.size // 2)
    if fade_n > 0:
        ramp = np.linspace(0.0, 1.0, fade_n, dtype=np.float32)
        x[:fade_n] *= ramp
        x[-fade_n:] *= ramp[::-1]
    return x


def normalize(samples: np.ndarray, target_peak: float = 0.82) -> np.ndarray:
    x = np.asarray(samples, dtype=np.float32)
    peak = float(np.max(np.abs(x))) if x.size else 0.0
    if peak < 1e-7:
        return x
    return x * (target_peak / peak)


def read_mono_wav(path: Path) -> np.ndarray:
    with wave.open(str(path), "rb") as wav:
        if wav.getnchannels() != 1 or wav.getsampwidth() != 2:
            raise RuntimeError(f"FFmpeg did not produce mono 16-bit PCM: {path}")
        raw = wav.readframes(wav.getnframes())
    return np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0


def convert_mp3_to_wav(ffmpeg_exe: str, source: Path, destination: Path) -> None:
    """Decode Edge-TTS MP3 to a consistent PCM WAV using bundled FFmpeg."""
    command = [
        ffmpeg_exe, "-hide_banner", "-loglevel", "error", "-y",
        "-i", str(source), "-vn", "-ac", "1", "-ar", str(RATE),
        "-c:a", "pcm_s16le", str(destination),
    ]
    result = subprocess.run(command, capture_output=True, text=True, check=False)
    if result.returncode != 0:
        detail = result.stderr.strip() or "Unknown FFmpeg conversion error"
        raise RuntimeError(f"MP3-to-WAV conversion failed: {detail}")
    if not destination.exists() or destination.stat().st_size < 1000:
        raise RuntimeError(f"TTS conversion created an empty/invalid file: {destination}")


def convert_wav_to_ogg(ffmpeg_exe: str, source: Path, destination: Path) -> None:
    """Encode a processed PCM WAV as mono Vorbis OGG for Godot's lore reader."""
    destination.parent.mkdir(parents=True, exist_ok=True)
    command = [
        ffmpeg_exe, "-hide_banner", "-loglevel", "error", "-y",
        "-i", str(source), "-vn", "-ac", "1", "-ar", str(RATE),
        "-c:a", "libvorbis", "-q:a", "5", str(destination),
    ]
    result = subprocess.run(command, capture_output=True, text=True, check=False)
    if result.returncode != 0:
        detail = result.stderr.strip() or "Unknown Vorbis encoding error"
        raise RuntimeError(f"WAV-to-OGG encoding failed: {detail}")
    if not destination.exists() or destination.stat().st_size < 1000:
        raise RuntimeError(f"OGG encoding created an empty/invalid file: {destination}")

def validate_ogg(ffmpeg_exe: str, path: Path, temp_dir: Path) -> tuple[float, int]:
    """Decode the OGG once to prove it is readable and has the target PCM layout."""
    decoded = temp_dir / f"verify_{path.stem}.wav"
    command = [
        ffmpeg_exe, "-hide_banner", "-loglevel", "error", "-y",
        "-i", str(path), "-vn", "-ac", "1", "-ar", str(RATE),
        "-c:a", "pcm_s16le", str(decoded),
    ]
    result = subprocess.run(command, capture_output=True, text=True, check=False)
    if result.returncode != 0:
        detail = result.stderr.strip() or "Unknown OGG decoding error"
        raise RuntimeError(f"OGG validation failed for {path.name}: {detail}")
    duration, _ = validate_wav(decoded)
    return duration, path.stat().st_size


def process_voice(samples: np.ndarray, profile: str, seed: int) -> np.ndarray:
    """Apply character-specific cassette or hospital-PA processing."""
    rng = np.random.default_rng(seed)
    x = np.asarray(samples, dtype=np.float32).copy()

    if profile.startswith("tape_"):
        # Cassette/radio band-limiting plus a quiet tape hiss.
        x = highpass(lowpass(x, 4300.0), 155.0)
        hiss = rng.normal(0.0, 1.0, x.size).astype(np.float32)
        hiss = lowpass(hiss, 5200.0)
        x += hiss * 0.0045
        time = np.arange(x.size, dtype=np.float32) / RATE
        x *= (1.0 + 0.0025 * np.sin(2.0 * math.pi * 0.65 * time))

        if profile == "tape_patient":
            # Small enclosed-room reflections make Patient 09 sound boxed-in.
            x = add_echo(x, (0.095, 0.205, 0.335), (0.21, 0.12, 0.065))
            x = np.tanh(x * 1.35) * 0.82
        elif profile == "tape_doctor":
            # Restrained, steady archive recording; only light saturation.
            x = np.tanh(x * 1.12) * 0.88
        elif profile == "tape_technician":
            # Slightly brighter radio band for a practical, alert delivery.
            x = highpass(lowpass(x, 4900.0), 175.0)
            x = np.tanh(x * 1.16) * 0.86
        else:
            # Nurse: a touch more top-end softness, still clearly intelligible.
            x = lowpass(x, 3900.0)
            x = np.tanh(x * 1.12) * 0.88

    elif profile.startswith("pa_"):
        # Old ceiling-speaker tone: narrow bandwidth and faint cabinet echo.
        x = bandpass(x, 300.0, 3450.0)
        x = add_echo(x, (0.075, 0.145), (0.10, 0.045))
        edge = min(int(0.16 * RATE), max(1, x.size // 3))
        static = rng.normal(0.0, 1.0, x.size).astype(np.float32)
        static = lowpass(static, 6500.0)
        gate = np.zeros(x.size, dtype=np.float32)
        gate[:edge] = np.linspace(1.0, 0.0, edge, dtype=np.float32)
        gate[-edge:] = np.maximum(gate[-edge:], np.linspace(0.0, 1.0, edge, dtype=np.float32))
        x += static * gate * 0.055
        x = np.tanh(x * 1.28) * 0.84
        if profile == "pa_patient":
            x = add_echo(x, (0.11, 0.24), (0.12, 0.055))
    else:
        raise ValueError(f"Unknown voice profile: {profile}")

    return normalize(fade_edges(x), 0.78)


async def save_edge_tts(text: str, voice: str, rate: str, pitch: str, output_mp3: Path) -> None:
    """Generate a spoken line through Edge TTS (requires an internet connection)."""
    last_error: Exception | None = None
    for attempt in range(1, 5):
        try:
            communicator = edge_tts.Communicate(
                text=text,
                voice=voice,
                rate=rate,
                pitch=pitch,
                volume="+0%",
            )
            await communicator.save(str(output_mp3))
            if output_mp3.exists() and output_mp3.stat().st_size >= 1000:
                return
            last_error = RuntimeError(f"Edge TTS wrote an empty file: {output_mp3.name}")
        except Exception as exc:
            last_error = exc
        if output_mp3.exists():
            output_mp3.unlink()
        if attempt < 4:
            wait_s = 3.0 * attempt
            print(f"[TTS] retry {attempt}/3 in {wait_s:.0f}s ({last_error})")
            await asyncio.sleep(wait_s)
    raise RuntimeError(f"Edge TTS failed after 4 attempts: {last_error}") from last_error


def generate_voice_assets(ffmpeg_exe: str, temp_dir: Path) -> list[Path]:
    generated: list[Path] = []
    for index, job in enumerate(VOICE_JOBS, start=1):
        relative = str(job["path"])
        destination = AUDIO / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        safe_stem = relative.replace("/", "_").replace("\\", "_").replace(".ogg", "")
        mp3_path = temp_dir / f"{safe_stem}.mp3"
        clean_wav = temp_dir / f"{safe_stem}_clean.wav"
        processed_wav = temp_dir / f"{safe_stem}_processed.wav"

        print(f"[TTS] {job['name']} ({job['voice']})")
        if index > 1:
            time.sleep(1.5)
        asyncio.run(save_edge_tts(
            text=str(job["text"]),
            voice=str(job["voice"]),
            rate=str(job["rate"]),
            pitch=str(job["pitch"]),
            output_mp3=mp3_path,
        ))
        if not mp3_path.exists() or mp3_path.stat().st_size < 1000:
            raise RuntimeError(f"Edge TTS returned no usable audio for {relative}")

        convert_mp3_to_wav(ffmpeg_exe, mp3_path, clean_wav)
        clean_samples = read_mono_wav(clean_wav)
        processed = process_voice(clean_samples, str(job["profile"]), 51000 + index)
        write_float_wav(processed_wav, processed)
        convert_wav_to_ogg(ffmpeg_exe, processed_wav, destination)
        validate_ogg(ffmpeg_exe, destination, temp_dir)
        generated.append(destination)
        print(f"[OK] {relative}")

    return generated


def make_lock_sound() -> np.ndarray:
    """Heavy electronic lock thunk, relay clicks, then a clear silent tail."""
    duration = 1.75
    count = int(RATE * duration)
    t = np.arange(count, dtype=np.float32) / RATE
    rng = np.random.default_rng(6202)
    noise = rng.normal(0.0, 1.0, count).astype(np.float32)
    out = np.zeros(count, dtype=np.float32)

    # Main mechanical thud.
    impact_t = np.maximum(0.0, t - 0.055)
    impact_env = np.where(t >= 0.055, np.exp(-impact_t * 27.0), 0.0)
    out += impact_env * (0.62 * np.sin(2 * math.pi * 72.0 * impact_t)
                         + 0.19 * np.sin(2 * math.pi * 118.0 * impact_t)
                         + noise * 0.20)

    # Two metal relay clacks.
    for when, level in ((0.31, 0.55), (0.43, 0.30)):
        local = np.maximum(0.0, t - when)
        env = np.where(t >= when, np.exp(-local * 72.0), 0.0)
        out += level * env * (0.55 * np.sin(2 * math.pi * 1380.0 * local)
                              + 0.25 * np.sin(2 * math.pi * 710.0 * local)
                              + noise * 0.22)

    # Short motor winding-down sound.
    motor_t = np.maximum(0.0, t - 0.53)
    motor_env = np.where(t >= 0.53, np.exp(-motor_t * 8.5), 0.0)
    motor_freq = 310.0 - 220.0 * np.clip(motor_t / 0.72, 0.0, 1.0)
    out += motor_env * 0.22 * np.sin(2 * math.pi * motor_freq * motor_t)

    # The last ~0.45 seconds are intentionally silent.
    out[t > 1.22] = 0.0
    return normalize(fade_edges(out, 0.008), 0.82)


def make_cctv_glitch() -> np.ndarray:
    """Two-second burst of surveillance-video static and brief sync artifacts."""
    duration = 2.0
    count = int(RATE * duration)
    rng = np.random.default_rng(6303)
    t = np.arange(count, dtype=np.float32) / RATE
    raw = rng.normal(0.0, 1.0, count).astype(np.float32)
    raw = bandpass(raw, 500.0, 7200.0)
    gate = np.zeros(count, dtype=np.float32)

    # Short, irregular glitch bursts; gaps stay almost silent.
    for start, end, level in ((0.025, 0.16, 0.85), (0.39, 0.54, 0.55),
                              (0.92, 1.12, 0.95), (1.42, 1.55, 0.62),
                              (1.78, 1.93, 0.88)):
        a = int(start * RATE)
        b = min(count, int(end * RATE))
        gate[a:b] = level
    out = raw * gate * 0.55
    # A faint horizontal-sync-like whine appears only during two bursts.
    sync_gate = ((t > 0.94) & (t < 1.10)) | ((t > 1.80) & (t < 1.90))
    out += sync_gate.astype(np.float32) * 0.13 * np.sin(2 * math.pi * (940.0 + 110.0 * np.sin(2 * math.pi * 8.0 * t)) * t)
    return normalize(fade_edges(out, 0.006), 0.78)


def make_pen_clock() -> np.ndarray:
    """Fast pen scratching followed by four clear wall-clock ticks."""
    duration = 4.85
    count = int(RATE * duration)
    rng = np.random.default_rng(6404)
    t = np.arange(count, dtype=np.float32) / RATE
    out = np.zeros(count, dtype=np.float32)

    # Pen scratch: granular friction, with several short strokes.
    pen_noise = rng.normal(0.0, 1.0, count).astype(np.float32)
    pen_noise = bandpass(pen_noise, 900.0, 6700.0)
    scratch_gate = np.zeros(count, dtype=np.float32)
    strokes = ((0.08, 0.31), (0.37, 0.62), (0.68, 0.91), (0.98, 1.22), (1.28, 1.42))
    for stroke_index, (start, end) in enumerate(strokes):
        a, b = int(start * RATE), int(end * RATE)
        length = max(1, b - a)
        envelope = np.sin(np.linspace(0.0, math.pi, length, dtype=np.float32))
        scratch_gate[a:b] = np.maximum(scratch_gate[a:b], envelope * (0.82 if stroke_index % 2 == 0 else 0.62))
    out += pen_noise * scratch_gate * 0.30

    # Mechanical wall-clock ticks begin after the pen stops.
    for tick_index, when in enumerate((1.80, 2.56, 3.32, 4.08)):
        local = np.maximum(0.0, t - when)
        env = np.where(t >= when, np.exp(-local * 46.0), 0.0)
        fundamental = 1760.0 if tick_index % 2 == 0 else 1320.0
        out += env * (0.43 * np.sin(2 * math.pi * fundamental * local)
                      + 0.21 * np.sin(2 * math.pi * (fundamental * 1.51) * local))
        # A small wooden body resonance makes the tick less synthetic.
        out += env * 0.10 * np.sin(2 * math.pi * 620.0 * local)

    return normalize(fade_edges(out, 0.012), 0.80)


def generate_original_sfx() -> list[Path]:
    generated: list[Path] = []
    print("\nGenerating original game SFX (25 retained assets)...")
    for index, (relative, profile, duration) in enumerate(ASSETS, start=1):
        destination = AUDIO / relative
        pcm = synthesize(profile, duration, 9000 + index)
        write_pcm_wav(destination, pcm)
        validate_wav(destination)
        generated.append(destination)
        print(f"[OK] {relative}")
    return generated


def generate_phase_9e_sfx() -> list[Path]:
    jobs = [
        ("event_02_lock.wav", make_lock_sound),
        ("event_03_cctv_glitch.wav", make_cctv_glitch),
        ("event_04_pen_clock.wav", make_pen_clock),
    ]
    generated: list[Path] = []
    print("\nGenerating Phase 9E procedural effects (local/offline)...")
    for filename, builder in jobs:
        destination = EVENT_AUDIO / filename
        write_float_wav(destination, builder())
        validate_wav(destination)
        generated.append(destination)
        print(f"[OK] events/{filename}")
    return generated


def main() -> None:
    if not ROOT.exists():
        raise SystemExit(f"Project root not found: {ROOT}")

    AUDIO.mkdir(parents=True, exist_ok=True)
    LORE_AUDIO.mkdir(parents=True, exist_ok=True)
    EVENT_AUDIO.mkdir(parents=True, exist_ok=True)

    try:
        ffmpeg_exe = imageio_ffmpeg.get_ffmpeg_exe()
    except Exception as exc:
        raise SystemExit(
            "Could not locate the bundled FFmpeg executable. Reinstall with:\n"
            "py -m pip install --upgrade imageio-ffmpeg\n"
            f"Details: {exc}"
        ) from exc

    print("WARD 9 — full audio generation")
    print(f"Project: {ROOT}")
    print(f"Format: {RATE} Hz | 16-bit PCM | Mono WAV")
    print("Note: procedural effects are offline; Edge-TTS narration requires internet.")
    print("-" * 68)

    generated = generate_original_sfx()
    generated.extend(generate_phase_9e_sfx())

    # Temporary MP3 intermediates are deleted automatically; only final WAVs remain.
    with tempfile.TemporaryDirectory(prefix="ward9_tts_") as temp_name:
        generated.extend(generate_voice_assets(ffmpeg_exe, Path(temp_name)))

    print("\n" + "-" * 68)
    total_bytes = 0
    # Reopen every final WAV and decode every final OGG for a full integrity check.
    with tempfile.TemporaryDirectory(prefix="ward9_verify_") as verify_name:
        verify_dir = Path(verify_name)
        for path in generated:
            if path.suffix.lower() == ".ogg":
                duration, size = validate_ogg(ffmpeg_exe, path, verify_dir)
            else:
                duration, size = validate_wav(path)
            total_bytes += size
            try:
                relative = path.relative_to(AUDIO).as_posix()
            except ValueError:
                relative = str(path)
            print(f"[VALID] {relative:<34} {duration:6.2f}s  {size:>9,} bytes")

    expected_total = len(ASSETS) + 3 + len(VOICE_JOBS)
    print("-" * 68)
    print(f"Generated and validated: {len(generated)} / {expected_total} audio assets")
    print(f"Total size: {total_bytes:,} bytes ({total_bytes / (1024 * 1024):.2f} MiB)")
    print("Procedural SFX: mono 16-bit PCM WAV; spoken assets: mono Vorbis OGG at 22050 Hz.")
    print("Godot lore paths: assets/audio/lore/note_1.ogg ... note_4.ogg (preferred by lore_note.gd)")
    print("Phase 9E paths: assets/audio/events/ (3 spoken OGG files + 3 procedural WAV effects)")


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        raise SystemExit("\nGeneration cancelled by user.")
    except Exception as exc:
        raise SystemExit(f"\nERROR: {exc}") from exc
