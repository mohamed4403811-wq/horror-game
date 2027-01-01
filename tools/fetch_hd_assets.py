#!/usr/bin/env python3
"""WARD 9 HD asset fetcher: Poly Haven CC0 textures/models + procedural 48 kHz room tones.

Python 3.10+. Network code is standard library only; audio needs numpy.
Assets powered by Poly Haven (https://polyhaven.com). API use requires a unique
User-Agent and a visible "Powered by Poly Haven" credit.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
import re
import shutil
import struct
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import wave
from pathlib import Path, PurePosixPath
from typing import Any

API = "https://api.polyhaven.com"
USER_AGENT = "WARD9-AssetFetcher/1.0 (https://github.com/mohamed4403811-wq/horror-game; game asset setup)"
ROOT = Path(__file__).resolve().parent.parent
HD = ROOT / "assets" / "hd"
MANIFEST = HD / "manifest.json"
SR = 48_000
SECONDS = 60

# require: every group needs at least one matching word. prefer/avoid only adjust ranking.
SURFACES: dict[str, dict[str, Any]] = {
    "hospital_wall": {"require": [{"plaster", "plastered", "wall", "painted"}, {"plaster", "plastered", "paint", "painted"}],
                      "prefer": {"dirty", "old", "worn", "damaged", "peeling", "grunge", "stained"},
                      "avoid": {"brick", "wood", "roof", "outdoor"}},
    "concrete_floor": {"require": [{"concrete"}, {"floor", "ground", "pavement"}],
                       "prefer": {"dirty", "worn", "old", "grunge", "stained", "cracked"},
                       "avoid": {"brick", "tiles", "moss", "leaves"}},
    "old_tiles": {"require": [{"tile", "tiles", "tiled"}],
                  "prefer": {"floor", "old", "worn", "cracked", "dirty", "broken", "damaged"},
                  "avoid": {"roof", "roofing", "wood", "brick"}},
    "medical_steel": {"require": [{"metal", "steel", "iron"}],
                      "prefer": {"steel", "rust", "rusty", "rusted", "scratched", "worn", "plate"},
                      "avoid": {"roof", "roofing", "corrugated", "grate", "fence"}},
    "dark_wood": {"require": [{"wood", "wooden", "planks"}],
                  "prefer": {"dark", "old", "worn", "dirty", "table", "veneer"},
                  "avoid": {"bark", "roof", "chips", "tree"}},
    "dirty_fabric": {"require": [{"fabric", "cloth", "linen", "cotton", "canvas", "denim"}],
                     "prefer": {"dirty", "stained", "old", "worn", "linen", "cotton"},
                     "avoid": {"leather", "floral", "carpet"}},
    "basement_wet_concrete": {"require": [{"concrete"}],
                              "prefer": {"wet", "damp", "dark", "stained", "mold", "moss", "dirty", "cracked"},
                              "avoid": {"brick", "tiles", "clean"}},
}

# Matched against asset NAME/ID only, so a loose tag cannot turn a teapot into a fuse box.
MODELS: dict[str, dict[str, Any]] = {
    "doctor_office": {"require": [{"office"}, {"room", "interior", "set"}], "prefer": {"old", "doctor"}},
    "overturned_guard_chair": {"require": [{"chair"}], "prefer": {"office", "metal", "old", "school", "industrial"}},
    "electrical_panel_s09": {"require": [{"fuse", "electric", "electrical", "breaker", "utility"}, {"box", "panel", "cabinet"}],
                             "prefer": {"fuse", "old", "industrial"}},
    "nurse_station": {"require": [{"desk", "counter"}], "prefer": {"metal", "office", "reception", "old"}},
    "instrument_trolley": {"require": [{"trolley", "cart"}], "prefer": {"metal", "medical", "utility", "tool"}},
}
EXTRA_MODEL_WORDS = {"industrial", "metal", "old", "rusty", "cabinet", "shelf", "barrel", "crate",
                     "lamp", "desk", "chair", "bucket", "pipe", "locker", "table", "box", "medical"}

MAPS: dict[str, tuple[str, ...]] = {
    "albedo": ("diffuse", "albedo", "diff"),
    "normal_gl": ("nor_gl",),  # OpenGL only; DirectX normals are never requested.
    "roughness": ("rough", "roughness"),
    "ao": ("ao",),
}

stats = {"downloaded": 0, "bytes": 0, "skipped": 0, "failed": 0, "planned": 0}
rows: list[tuple[str, str, str]] = []


def mb(n: float) -> str:
    return f"{n / 1e9:.2f} GB" if n >= 1e9 else f"{n / 1e6:.1f} MB"


def open_url(url: str, headers: dict[str, str] | None = None):
    if urllib.parse.urlparse(url).scheme != "https":
        raise ValueError(f"refusing non-HTTPS URL: {url}")
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, **(headers or {})})
    return urllib.request.urlopen(req, timeout=60)


def get_json(url: str) -> Any:
    for attempt in range(4):
        try:
            with open_url(url) as resp:
                return json.load(resp)
        except (urllib.error.URLError, TimeoutError, OSError, json.JSONDecodeError):
            if attempt == 3:
                raise
            time.sleep(2 ** attempt)


def md5_of(path: Path) -> str:
    digest = hashlib.md5()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def is_valid(path: Path, info: dict[str, Any]) -> bool:
    if not path.is_file() or path.stat().st_size != info.get("size", -1):
        return False
    return not info.get("md5") or md5_of(path) == info["md5"]


def download(info: dict[str, Any], dest: Path) -> None:
    """Resumable, checksum-verified, atomic download."""
    if is_valid(dest, info):
        stats["skipped"] += 1
        return
    dest.parent.mkdir(parents=True, exist_ok=True)
    part = dest.with_name(dest.name + ".part")
    size = info.get("size", 0)
    for attempt in range(4):
        try:
            have = part.stat().st_size if part.exists() else 0
            if size and have >= size:
                part.unlink()
                have = 0
            headers = {"Range": f"bytes={have}-"} if have else {}
            with open_url(info["url"], headers) as resp:
                mode = "ab" if have and resp.status == 206 else "wb"
                done = have if mode == "ab" else 0
                with part.open(mode) as fh:
                    while chunk := resp.read(1 << 18):
                        fh.write(chunk)
                        done += len(chunk)
                        stats["bytes"] += len(chunk)
                        print(f"\r    {dest.name[:38]:38} {mb(done)} / {mb(size)} | session {mb(stats['bytes'])}   ",
                              end="", flush=True)
            print()
            if not is_valid(part, info):
                if part.stat().st_size >= size:
                    part.unlink()
                raise OSError("size/checksum mismatch")
            os.replace(part, dest)
            stats["downloaded"] += 1
            return
        except (urllib.error.URLError, TimeoutError, OSError) as exc:
            print(f"\n    retry {attempt + 1}/4: {exc}")
            time.sleep(2 ** attempt)
    raise OSError(f"failed to download {info['url']}")


def words(*texts: Any) -> set[str]:
    return set(re.findall(r"[a-z]+", " ".join(str(t) for t in texts).lower()))


def rank(catalog: dict[str, Any], rule: dict[str, Any], name_only: bool) -> list[str]:
    scored: list[tuple[float, int, str]] = []
    for asset_id, meta in catalog.items():
        title = words(asset_id.replace("_", " "), meta.get("name", ""))
        everything = title | words(*meta.get("tags", []), *meta.get("categories", []))
        required_in = title if name_only else everything
        if not all(required_in & group for group in rule["require"]):
            continue
        score = 2 * len(everything & rule.get("prefer", set())) + len(title & rule.get("prefer", set()))
        score -= 4 * len(everything & rule.get("avoid", set()))
        scored.append((score, meta.get("download_count", 0), asset_id))
    return [asset_id for _, _, asset_id in sorted(scored, reverse=True)]


def find_key(data: dict[str, Any], names: tuple[str, ...]) -> dict[str, Any] | None:
    lowered = {k.lower(): v for k, v in data.items()}
    return next((lowered[n] for n in names if n in lowered), None)


def texture_files(asset_id: str, res: str, fmt: str) -> dict[str, tuple[str, dict[str, Any]]] | None:
    """Return {canonical: (ext, file_info)} only if all four maps really exist."""
    data = get_json(f"{API}/files/{urllib.parse.quote(asset_id)}")
    out: dict[str, tuple[str, dict[str, Any]]] = {}
    for canonical, keys in MAPS.items():
        formats = (find_key(data, keys) or {}).get(res, {})
        preferred = fmt if fmt != "mixed" else ("jpg" if canonical == "albedo" else "png")
        ext = next((e for e in (preferred, "png", "jpg") if e in formats), None)
        if ext is None:
            return None
        out[canonical] = (ext, formats[ext])
    return out


def load_manifest() -> dict[str, Any]:
    try:
        return json.loads(MANIFEST.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return {"credit": "Powered by Poly Haven (https://polyhaven.com)", "assets": {}}


def save_manifest(manifest: dict[str, Any]) -> None:
    HD.mkdir(parents=True, exist_ok=True)
    tmp = MANIFEST.with_suffix(".tmp")
    tmp.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    os.replace(tmp, MANIFEST)


def record(manifest: dict[str, Any], path: Path, url: str, asset_id: str, extra: dict[str, Any] | None = None) -> None:
    manifest["assets"][path.relative_to(HD).as_posix()] = {
        "asset_id": asset_id, "source_url": url, "license": "CC0",
        "bytes": path.stat().st_size, **(extra or {})}


def install_texture(manifest: dict[str, Any], folder: Path, asset_id: str,
                    files: dict[str, tuple[str, dict[str, Any]]], dry: bool) -> None:
    for canonical, (ext, info) in files.items():
        dest = folder / f"{canonical}.{ext}"
        if dry:
            stats["planned"] += info.get("size", 0)
            continue
        download(info, dest)
        # Remove a stale sibling format so the loader cannot pick up an old map.
        other = folder / f"{canonical}.{'jpg' if ext == 'png' else 'png'}"
        other.unlink(missing_ok=True)
        other.with_name(other.name + ".import").unlink(missing_ok=True)
        manifest["assets"].pop(other.relative_to(HD).as_posix(), None)
        record(manifest, dest, info["url"], asset_id)


def fetch_textures(args: argparse.Namespace, manifest: dict[str, Any]) -> None:
    catalog = get_json(f"{API}/assets?t=textures")
    picks: dict[str, str] = manifest.setdefault("texture_picks", {})
    used: set[str] = set() if args.reselect else set(picks.values())
    for surface, rule in SURFACES.items():
        label = f"texture/{surface}"
        print(f"\n[{label}]")
        try:
            pinned = args.override.get(surface) or (None if args.reselect else picks.get(surface))
            ranked = [a for a in rank(catalog, rule, False) if a not in used]
            chosen, files = None, None
            for asset_id in ([pinned] if pinned else ranked[:12]):
                if asset_id in catalog and (files := texture_files(asset_id, args.resolution, args.texture_format)):
                    chosen = asset_id
                    break
            if not chosen or not files:
                rows.append((label, "-", "NO MATCH"))
                stats["failed"] += 1
                continue
            used.add(chosen)
            picks[surface] = chosen
            print(f"  selected: {chosen}")
            folder = HD / "textures" / surface
            install_texture(manifest, folder, chosen, files, args.dry_run)
            count = 0
            for asset_id in ranked:
                if count >= args.variants:
                    break
                if asset_id == chosen or asset_id in used:
                    continue
                extra = texture_files(asset_id, args.resolution, args.texture_format)
                if extra:
                    print(f"  variant: {asset_id}")
                    install_texture(manifest, folder / "variants" / asset_id, asset_id, extra, args.dry_run)
                    used.add(asset_id)
                    count += 1
            rows.append((label, chosen, "planned" if args.dry_run else "OK"))
        except Exception as exc:  # one bad asset must not abort the run
            print(f"\n  ERROR: {exc}")
            rows.append((label, "-", "FAILED"))
            stats["failed"] += 1
        if not args.dry_run:
            save_manifest(manifest)


def safe_relative(name: str) -> Path:
    pure = PurePosixPath(name)
    if pure.is_absolute() or ".." in pure.parts or ":" in name or "\\" in name:
        raise ValueError(f"unsafe include path: {name}")
    return Path(*pure.parts)


def pack_glb(gltf_path: Path, out: Path) -> None:
    """Pack a .gltf plus its buffers and images into one self-contained .glb."""
    doc = json.loads(gltf_path.read_text(encoding="utf-8"))
    blob = bytearray()

    def read_uri(uri: str) -> bytes:
        if uri.startswith("data:"):
            return base64.b64decode(uri.split(",", 1)[1])
        return (gltf_path.parent / safe_relative(urllib.parse.unquote(uri))).read_bytes()

    def append(data: bytes) -> int:
        blob.extend(b"\0" * (-len(blob) % 4))
        offset = len(blob)
        blob.extend(data)
        return offset

    offsets = [append(read_uri(buf["uri"])) for buf in doc.get("buffers", [])]
    views = doc.setdefault("bufferViews", [])
    for view in views:
        view["byteOffset"] = view.get("byteOffset", 0) + offsets[view["buffer"]]
        view["buffer"] = 0
    for image in doc.get("images", []):
        if "uri" not in image:
            continue
        uri = image.pop("uri")
        data = read_uri(uri)
        image["mimeType"] = "image/png" if data.startswith(b"\x89PNG") else "image/jpeg"
        views.append({"buffer": 0, "byteOffset": append(data), "byteLength": len(data)})
        image["bufferView"] = len(views) - 1
    blob.extend(b"\0" * (-len(blob) % 4))
    doc["buffers"] = [{"byteLength": len(blob)}]
    text = json.dumps(doc, separators=(",", ":")).encode("utf-8")
    text += b" " * (-len(text) % 4)
    tmp = out.with_name(out.name + ".part")
    with tmp.open("wb") as fh:
        fh.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(text) + 8 + len(blob)))
        fh.write(struct.pack("<I4s", len(text), b"JSON") + text)
        fh.write(struct.pack("<I4s", len(blob), b"BIN\0") + blob)
    os.replace(tmp, out)


def glb_ok(path: Path) -> bool:
    if not path.is_file() or path.stat().st_size < 20:
        return False
    with path.open("rb") as fh:
        magic, version, length = struct.unpack("<4sII", fh.read(12))
    return magic == b"glTF" and version == 2 and length == path.stat().st_size


def model_bundle(asset_id: str, res: str) -> dict[str, Any] | None:
    data = get_json(f"{API}/files/{urllib.parse.quote(asset_id)}")
    return data.get("gltf", {}).get(res, {}).get("gltf")


def install_model(args: argparse.Namespace, manifest: dict[str, Any], dest: Path, asset_id: str) -> bool:
    key = dest.relative_to(HD).as_posix()
    old = manifest["assets"].get(key, {})
    if old.get("asset_id") == asset_id and old.get("resolution") == args.resolution and glb_ok(dest):
        stats["skipped"] += 1
        return True
    bundle = model_bundle(asset_id, args.resolution)
    if not bundle:
        return False
    includes: dict[str, Any] = bundle.get("include", {})
    if args.dry_run:
        stats["planned"] += bundle.get("size", 0) + sum(i.get("size", 0) for i in includes.values())
        return True
    cache = HD / "_cache" / asset_id
    cache.mkdir(parents=True, exist_ok=True)
    (HD / "_cache" / ".gdignore").touch()
    main_file = cache / f"{asset_id}.gltf"
    download(bundle, main_file)
    for name, info in includes.items():
        download(info, cache / safe_relative(name))
    dest.parent.mkdir(parents=True, exist_ok=True)
    pack_glb(main_file, dest)
    record(manifest, dest, bundle["url"], asset_id, {"resolution": args.resolution})
    shutil.rmtree(cache, ignore_errors=True)
    save_manifest(manifest)
    return True


def fetch_models(args: argparse.Namespace, manifest: dict[str, Any]) -> None:
    catalog = get_json(f"{API}/assets?t=models")
    picks: dict[str, str] = manifest.setdefault("model_picks", {})
    used: set[str] = set() if args.reselect else set(picks.values())
    jobs: list[tuple[str, Path, list[str]]] = []
    for target, rule in MODELS.items():
        pinned = args.override.get(target) or (None if args.reselect else picks.get(target))
        ranked = [pinned] if pinned else rank(catalog, rule, True)[:8]
        jobs.append((target, HD / "models" / f"{target}.glb", ranked))
    extras = rank(catalog, {"require": [EXTRA_MODEL_WORDS], "prefer": {"industrial", "rusty", "old", "metal"}}, False)

    def attempt(label: str, dest: Path, candidates: list[str]) -> str | None:
        print(f"\n[model/{label}]")
        for asset_id in candidates:
            if asset_id not in catalog:
                continue
            try:
                if install_model(args, manifest, dest, asset_id):
                    print(f"  selected: {asset_id}")
                    rows.append((f"model/{label}", asset_id, "planned" if args.dry_run else "OK"))
                    return asset_id
            except Exception as exc:
                print(f"\n  ERROR {asset_id}: {exc}")
                stats["failed"] += 1
        rows.append((f"model/{label}", "-", "NO MATCH (procedural kept)"))
        return None

    for target, dest, candidates in jobs:
        if chosen := attempt(target, dest, [c for c in candidates if c not in used or c == picks.get(target)]):
            picks[target] = chosen
            used.add(chosen)
    count = 0
    for asset_id in extras:
        if count >= args.extra_models:
            break
        if asset_id in used:
            continue
        if attempt(f"extra/{asset_id}", HD / "models" / "extra" / f"{asset_id}.glb", [asset_id]):
            used.add(asset_id)
            count += 1
    if not args.dry_run:
        save_manifest(manifest)


def make_bed(np: Any, seed: int, noise_bands: list[tuple[float, float, float]],
             tones: list[tuple[float, float]], mod_depth: float) -> Any:
    """Build a loop that is periodic by construction: FFT noise + whole-cycle tones."""
    n = SR * SECONDS
    rng = np.random.default_rng(seed)
    freqs = np.fft.rfftfreq(n, 1 / SR)
    shape = np.zeros_like(freqs)
    for centre, width_oct, gain in noise_bands:
        shape[1:] += gain * np.exp(-0.5 * (np.log2(freqs[1:] / centre) / width_oct) ** 2) / np.sqrt(freqs[1:])
    shape[freqs < 20] = 0

    def noise() -> Any:
        spec = shape * np.exp(2j * np.pi * rng.random(len(freqs)))
        x = np.fft.irfft(spec, n)
        return x / np.std(x)

    t = np.arange(n) / SR
    common = noise()
    channels = []
    for ch in range(2):
        x = 0.75 * common + 0.66 * noise()
        for freq, amp in tones:
            cycles = round(freq * SECONDS)
            x += amp * np.sin(2 * np.pi * cycles * t / SECONDS + rng.random() * 2 * np.pi + ch * 0.3)
        swell = 1 + mod_depth * np.sin(2 * np.pi * (3 + ch) * t / SECONDS + rng.random() * 2 * np.pi)
        channels.append(x * swell)
    out = np.stack(channels)
    return out / np.max(np.abs(out))


def lufs(np: Any, x: Any) -> float:
    """Gated integrated loudness (ITU-R BS.1770 K-weighting at 48 kHz)."""
    n = x.shape[1]
    z = np.exp(-2j * np.pi * np.fft.rfftfreq(n))

    def biquad(b: tuple[float, ...], a: tuple[float, ...]) -> Any:
        return (b[0] + b[1] * z + b[2] * z * z) / (a[0] + a[1] * z + a[2] * z * z)

    k = biquad((1.53512485958697, -2.69169618940638, 1.19839281085285), (1.0, -1.69065929318241, 0.73248077421585))
    k *= biquad((1.0, -2.0, 1.0), (1.0, -1.99004745483398, 0.99007225036621))
    y = np.fft.irfft(np.fft.rfft(x, axis=1) * k, n, axis=1)
    block, hop = int(0.4 * SR), int(0.1 * SR)
    power = np.array([np.mean(y[:, i:i + block] ** 2, axis=1).sum() for i in range(0, n - block + 1, hop)])
    level = -0.691 + 10 * np.log10(power + 1e-12)
    gated = power[level > -70]
    relative = -0.691 + 10 * np.log10(gated.mean()) - 10
    return float(-0.691 + 10 * np.log10(power[(level > -70) & (level > relative)].mean()))


def master(np: Any, x: Any, target: float) -> Any:
    ceiling = 10 ** (-3.3 / 20)
    gain = 0.25
    for _ in range(12):
        y = ceiling * np.tanh(x * gain / ceiling)  # memoryless soft limiter keeps the loop seamless
        gain *= 10 ** ((target - lufs(np, y)) / 20)
    return ceiling * np.tanh(x * gain / ceiling)


def write_loop_wav(np: Any, path: Path, x: Any) -> None:
    rng = np.random.default_rng(9)
    dither = rng.random(x.shape) - rng.random(x.shape)
    pcm = np.clip(np.round(x * 32767 + dither), -32768, 32767).astype("<i2").T
    tmp = path.with_name(path.name + ".part")
    with wave.open(str(tmp), "wb") as wav:
        wav.setnchannels(2)
        wav.setsampwidth(2)
        wav.setframerate(SR)
        wav.writeframes(pcm.tobytes())
    # "smpl" chunk: Godot's default "Detect From WAV" import then loops the file.
    smpl = struct.pack("<9I6I", 0, 0, 1_000_000_000 // SR, 60, 0, 0, 0, 1, 0,
                       0, 0, 0, x.shape[1] - 1, 0, 0)
    with tmp.open("r+b") as fh:
        fh.seek(0, os.SEEK_END)
        fh.write(b"smpl" + struct.pack("<I", len(smpl)) + smpl)
        size = fh.tell()
        fh.seek(4)
        fh.write(struct.pack("<I", size - 8))
    os.replace(tmp, path)


def generate_audio(args: argparse.Namespace, manifest: dict[str, Any]) -> None:
    try:
        import numpy as np
    except ImportError:
        print("\nnumpy missing: run  py -m pip install numpy  (audio skipped)")
        rows.append(("audio", "-", "SKIPPED (no numpy)"))
        stats["failed"] += 1
        return
    # name: (seed, [(centre Hz, width in octaves, gain)], [(tone Hz, amplitude)], swell)
    beds = {
        "ward_roomtone_hq": (11, [(120, 1.6, 1.0), (700, 1.8, 0.8), (3000, 1.5, 0.3)], [(60.0, 0.15)], 0.08),
        "electrical_buzz_hq": (23, [(900, 1.2, 0.4), (4000, 1.0, 0.3)],
                               [(100, 1.0), (200, 0.7), (300, 0.55), (500, 0.35), (700, 0.25), (1100, 0.15)], 0.05),
        "fluorescent_drone_hq": (37, [(2500, 1.4, 0.35), (7000, 0.8, 0.15)],
                                 [(100, 0.6), (200, 0.9), (400, 0.4), (1200, 0.12), (2400.2, 0.07)], 0.04),
        "basement_hum_hq": (51, [(80, 1.2, 1.0), (300, 1.6, 0.6), (1500, 1.5, 0.15)],
                            [(50, 0.9), (50.1, 0.5), (100, 0.6), (150, 0.25)], 0.12),
    }
    for name, (seed, bands, tones, swell) in beds.items():
        label = f"audio/{name}"
        path = HD / "audio" / f"{name}.wav"
        expected = SR * SECONDS * 4 + 44 + 68
        if path.is_file() and path.stat().st_size == expected:
            stats["skipped"] += 1
            rows.append((label, "procedural", "OK (cached)"))
            continue
        if args.dry_run:
            stats["planned"] += expected
            rows.append((label, "procedural", "planned"))
            continue
        print(f"\n[{label}] synthesising...")
        path.parent.mkdir(parents=True, exist_ok=True)
        audio = master(np, make_bed(np, seed, bands, tones, swell), -14.0)
        write_loop_wav(np, path, audio)
        peak = 20 * np.log10(np.max(np.abs(audio)))
        print(f"  {lufs(np, audio):.1f} LUFS, peak {peak:.1f} dBFS")
        record(manifest, path, "procedural", name)
        rows.append((label, "procedural", "OK"))
        save_manifest(manifest)


def ensure_gitignore() -> None:
    path = ROOT / ".gitignore"
    text = path.read_text(encoding="utf-8") if path.exists() else ""
    if "assets/hd/" not in text.splitlines():
        with path.open("a", encoding="utf-8") as fh:
            fh.write(("" if not text or text.endswith("\n") else "\n") + "assets/hd/\n")


def main() -> int:
    parser = argparse.ArgumentParser(description="Fetch WARD 9 HD assets (CC0, powered by Poly Haven).")
    parser.add_argument("--resolution", choices=("2k", "4k"), default="4k")
    parser.add_argument("--texture-format", choices=("mixed", "png", "jpg"), default="mixed",
                        help="mixed = JPG albedo, PNG data maps (default); png = largest")
    parser.add_argument("--variants", type=int, default=3, help="extra texture sets per surface")
    parser.add_argument("--extra-models", type=int, default=20, help="extra dressing props")
    parser.add_argument("--with-hq-audio", action=argparse.BooleanOptionalAction, default=True)
    parser.add_argument("--only", choices=("textures", "models", "audio"))
    parser.add_argument("--override", action="append", default=[], metavar="TARGET=ASSET_ID")
    parser.add_argument("--reselect", action="store_true", help="ignore previously pinned picks")
    parser.add_argument("--dry-run", action="store_true", help="show picks and size, download nothing")
    args = parser.parse_args()
    bad = [o for o in args.override if "=" not in o]
    if bad:
        parser.error(f"--override needs TARGET=ASSET_ID, got {bad[0]}")
    args.override = dict(o.split("=", 1) for o in args.override)

    if not args.dry_run:
        HD.mkdir(parents=True, exist_ok=True)
        ensure_gitignore()
    manifest = load_manifest()
    stages = [("textures", fetch_textures), ("models", fetch_models), ("audio", generate_audio)]
    try:
        for name, stage in stages:
            if args.only and args.only != name:
                continue
            if name == "audio" and not args.with_hq_audio:
                continue
            try:
                stage(args, manifest)
            except Exception as exc:
                print(f"\n{name} stage failed: {exc}")
                rows.append((name, "-", "FAILED"))
                stats["failed"] += 1
    except KeyboardInterrupt:
        print("\nInterrupted. Run the same command again to resume.")
        return 130
    if not args.dry_run:
        save_manifest(manifest)

    print(f"\n{'TARGET':46} {'SOURCE ASSET':32} STATUS")
    for target, source, status in rows:
        print(f"{target[:46]:46} {source[:32]:32} {status}")
    total = sum(p.stat().st_size for p in HD.rglob("*") if p.is_file()) if HD.exists() else 0
    print(f"\ndownloaded {stats['downloaded']} files ({mb(stats['bytes'])}), skipped {stats['skipped']}, "
          f"failed {stats['failed']}; assets/hd on disk: {mb(total)}")
    if args.dry_run:
        print(f"planned size (before resume skips): {mb(stats['planned'])}")
    print("Assets powered by Poly Haven (https://polyhaven.com). Open the project in Godot to import.")
    return 1 if stats["failed"] else 0


if __name__ == "__main__":
    sys.exit(main())
