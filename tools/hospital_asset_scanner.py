#!/usr/bin/env python3
"""Scan dropped Fab packs and build the unified WARD 9 hospital asset manifest."""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import sys
import zipfile
from pathlib import Path
from typing import Iterable

ROOT = Path(__file__).resolve().parent.parent
DROP = ROOT / "DROP_PACKS_HERE"
UNIFIED = ROOT / "assets" / "hospital_pack" / "unified"
SOURCE = UNIFIED / "source"
REPORTS = UNIFIED / "reports"
MODEL_EXTS = {".glb", ".gltf", ".fbx"}
TEXTURE_EXTS = {".png", ".jpg", ".jpeg", ".tga", ".webp", ".bmp"}

SLOTS: tuple[str, ...] = (
    "ARCH_WALL_STRAIGHT", "ARCH_WALL_CORNER", "ARCH_FLOOR_TILE", "ARCH_CEILING",
    "ARCH_DOOR_MEDICAL", "ARCH_DOOR_FIRE", "ARCH_GLASS_PANEL", "ARCH_ELEVATOR",
    "FURN_RECEPTION_DESK", "FURN_SECURITY_DESK", "MED_EXAM_BED",
    "MED_PHARMACY_SHELF", "MED_PATIENT_BED", "MED_NURSE_STATION", "MED_LOCKER",
    "MED_DOCTOR_DESK", "MED_XRAY_MACHINE", "MED_OPERATION_TABLE",
    "MED_SURGICAL_LIGHT", "MED_ISOLATION_PANEL", "B1_GENERATOR", "B1_PIPES",
    "B1_MORGUE_STORAGE", "B1_METAL_GATE", "B1_CONTROL_PANEL",
)

SLOT_RULES: dict[str, tuple[str, ...]] = {
    "ARCH_WALL_STRAIGHT": ("wall", "straight", "partition"),
    "ARCH_WALL_CORNER": ("wall", "corner"),
    "ARCH_FLOOR_TILE": ("floor", "tile", "flooring"),
    "ARCH_CEILING": ("ceiling", "drop ceiling", "tile"),
    "ARCH_DOOR_MEDICAL": ("medical", "door"),
    "ARCH_DOOR_FIRE": ("fire", "door"),
    "ARCH_GLASS_PANEL": ("glass", "panel", "window"),
    "ARCH_ELEVATOR": ("elevator", "lift"),
    "FURN_RECEPTION_DESK": ("reception", "desk"),
    "FURN_SECURITY_DESK": ("security", "desk"),
    "MED_EXAM_BED": ("exam", "bed"),
    "MED_PHARMACY_SHELF": ("pharmacy", "shelf", "cabinet"),
    "MED_PATIENT_BED": ("patient", "bed"),
    "MED_NURSE_STATION": ("nurse", "station"),
    "MED_LOCKER": ("locker", "lockers"),
    "MED_DOCTOR_DESK": ("doctor", "desk", "office"),
    "MED_XRAY_MACHINE": ("xray", "x-ray"),
    "MED_OPERATION_TABLE": ("operation", "operating", "table"),
    "MED_SURGICAL_LIGHT": ("surgical", "operating", "light"),
    "MED_ISOLATION_PANEL": ("isolation", "panel"),
    "B1_GENERATOR": ("generator", "relay"),
    "B1_PIPES": ("pipe", "piping"),
    "B1_MORGUE_STORAGE": ("morgue", "drawer", "storage"),
    "B1_METAL_GATE": ("metal", "gate"),
    "B1_CONTROL_PANEL": ("control", "panel", "electrical"),
}


def atomic_json(path: Path, data: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    tmp.replace(path)


def safe_extract(zip_path: Path, destination: Path, dry_run: bool) -> bool:
    if not zip_path.is_file():
        return False
    if destination.exists() and any(destination.iterdir()):
        return False
    if dry_run:
        return True
    destination.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(zip_path, "r") as archive:
        destination_resolved = destination.resolve()
        for member in archive.namelist():
            target = (destination / member).resolve()
            if destination_resolved not in target.parents and target != destination_resolved:
                continue
        archive.extractall(destination)
    return True


def unique_copy(source: Path, destination_dir: Path) -> Path:
    destination_dir.mkdir(parents=True, exist_ok=True)
    candidate = destination_dir / source.name
    if not candidate.exists():
        shutil.copy2(source, candidate)
        return candidate
    digest = hashlib.sha256(source.read_bytes()).hexdigest()[:8]
    candidate = destination_dir / f"{source.stem}_{digest}{source.suffix.lower()}"
    if not candidate.exists():
        shutil.copy2(source, candidate)
    return candidate


def map_slot(path: Path) -> str:
    name = path.stem.lower().replace("_", " ").replace("-", " ")
    best_slot = "UNMAPPED"
    best_score = -1
    for slot, words in SLOT_RULES.items():
        score = sum(1 for word in words if word in name)
        if score > best_score:
            best_slot = slot
            best_score = score
    return best_slot if best_score > 0 else "UNMAPPED"


def texture_kind(path: Path) -> str:
    name = path.stem.lower().replace("_", "").replace("-", "")
    if "orm" in name:
        return "orm"
    if "normal" in name or "nor_gl" in name:
        return "normal"
    if "rough" in name:
        return "roughness"
    if "metal" in name:
        return "metallic"
    if "albedo" in name or "basecolor" in name or "diffuse" in name or "color" in name:
        return "albedo"
    return "other"


def iter_supported_files(root: Path) -> Iterable[Path]:
    if not root.exists():
        return []
    return (path for path in root.rglob("*") if path.is_file())


def main() -> int:
    parser = argparse.ArgumentParser(description="Scan and merge dropped Fab hospital asset packs.")
    parser.add_argument("--dry-run", action="store_true", help="report and organize paths without extracting or copying")
    args = parser.parse_args()

    DROP.mkdir(parents=True, exist_ok=True)
    SOURCE.mkdir(parents=True, exist_ok=True)
    REPORTS.mkdir(parents=True, exist_ok=True)

    extract_status: dict[str, object] = {}
    zip_files = sorted(DROP.rglob("*.zip"))
    for index, pack_name in enumerate(("pack_01", "pack_02"), start=1):
        matching = zip_files[index - 1:index]
        destination = SOURCE / pack_name
        status: dict[str, object] = {"zip": str(matching[0]) if matching else None, "extracted": False}
        if matching:
            status["extracted"] = safe_extract(matching[0], destination, args.dry_run)
        elif destination.exists() and any(destination.iterdir()):
            status["extracted"] = True
        extract_status[pack_name] = status

    scan_roots = [SOURCE]
    for child in sorted(DROP.iterdir()):
        if child.is_dir():
            scan_roots.append(child)

    catalog: dict[str, object] = {
        "version": "1.0",
        "source_packs": ["pack_01", "pack_02"],
        "models": {},
        "textures": {},
    }
    models: dict[str, list[str]] = catalog["models"]  # type: ignore[assignment]
    textures: dict[str, list[str]] = catalog["textures"]  # type: ignore[assignment]
    source_map: dict[str, object] = {"extraction": extract_status, "models": {}, "textures": {}}

    for root in scan_roots:
        for path in iter_supported_files(root):
            suffix = path.suffix.lower()
            if suffix in MODEL_EXTS:
                slot = map_slot(path)
                if args.dry_run:
                    relative = path.relative_to(ROOT).as_posix() if path.is_relative_to(ROOT) else str(path)
                    destination = f"assets/hospital_pack/unified/models/{slot}/{path.name}"
                else:
                    copied = unique_copy(path, UNIFIED / "models" / slot)
                    destination = copied.relative_to(ROOT).as_posix()
                models.setdefault(slot, []).append(destination)
                source_map["models"][destination] = path.as_posix()  # type: ignore[index]
            elif suffix in TEXTURE_EXTS:
                kind = texture_kind(path)
                if args.dry_run:
                    relative = path.relative_to(ROOT).as_posix() if path.is_relative_to(ROOT) else str(path)
                    destination = f"assets/hospital_pack/unified/textures/{kind}/{path.name}"
                else:
                    copied = unique_copy(path, UNIFIED / "textures" / kind)
                    destination = copied.relative_to(ROOT).as_posix()
                textures.setdefault(kind, []).append(destination)
                source_map["textures"][destination] = path.as_posix()  # type: ignore[index]

    assigned: set[str] = set(models.keys()) - {"UNMAPPED"}
    missing = [slot for slot in SLOTS if slot not in assigned]
    catalog["unmapped"] = models.pop("UNMAPPED", [])
    catalog["missing_slots"] = missing
    catalog["slot_count"] = len(SLOTS)
    catalog["assigned_slot_count"] = len([slot for slot in SLOTS if slot in assigned])

    if not args.dry_run:
        atomic_json(UNIFIED / "catalog.generated.json", catalog)
        atomic_json(UNIFIED / "source_map.json", source_map)
        atomic_json(REPORTS / "missing_slots.json", {
            "missing": missing,
            "assigned": [slot for slot in SLOTS if slot in assigned],
            "packs_present": any(value.get("extracted") for value in extract_status.values()),
        })
    print("HOSPITAL_ASSET_SCAN_OK")
    print("models=%d textures=%d missing_slots=%d dry_run=%s" % (
        sum(len(paths) for paths in models.values()),
        sum(len(paths) for paths in textures.values()),
        len(missing),
        str(args.dry_run).lower(),
    ))
    return 0


if __name__ == "__main__":
    sys.exit(main())
