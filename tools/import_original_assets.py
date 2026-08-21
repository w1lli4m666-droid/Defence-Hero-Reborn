#!/usr/bin/env python3
"""Extract a curated, read-only copy of original APK assets and decode .sprite metadata.

The APK itself is never modified. Generated files live below assets_local/, which is
excluded from source control because redistribution rights may differ from code rights.
"""

from __future__ import annotations

import argparse
import json
import struct
import zipfile
from pathlib import Path


CURATED_PREFIXES = (
    "assets/battle/",
    "assets/boss/",
    "assets/eff/",
    "assets/hero/",
    "assets/obj/",
    "assets/prj/",
    "assets/sound/",
    "assets/title/",
    "assets/unit/",
    "assets/wm/",
    "assets/card/b/",
    "assets/card/cardimg_",
)

CURATED_FILES = {
    "assets/string_data_en.txt",
    "assets/unitdata.dat",
    "assets/ui/battleui_maxunit.png",
    "assets/ui/battleui_card_maxunit.png",
    "assets/ui/battle_ui_herohp.png",
    "assets/ui/battle_ui_herocooltime.png",
    "assets/ui/battlecard_mana_human.png",
    "assets/ui/battlecard_mana_undead.png",
    "assets/ui/ui_killcnt_kill0.png",
    "assets/ui/ui_killcnt_kill1.png",
    "assets/ui/board_gold.png",
    "assets/ui/result_gold.png",
    "assets/ui/resulttxt_killpoint.png",
    "assets/ui/castleupgrade_icon_human_volunteer.png",
    "assets/card/cardicon_mana.png",
    "assets/card/cardicon_gold.png",
    "assets/card/cardicon_gem_blue.png",
    "assets/card/cardicon_eco.png",
    "assets/achieve/07.Killer.png",
    "assets/card/b/battle_ui_card_militia.png",
    "assets/card/b/battle_ui_card_archer.png",
    "assets/card/b/battle_ui_card_protector.png",
    "assets/card/b/battle_ui_card_priest.png",
    "assets/card/b/battle_ui_card_wizard.png",
    "assets/card/cardimg_population.png",
}


class Reader:
    def __init__(self, data: bytes):
        self.data = data
        self.offset = 0

    def take(self, size: int) -> bytes:
        if self.offset + size > len(self.data):
            raise ValueError(f"unexpected EOF at {self.offset}, need {size} bytes")
        value = self.data[self.offset : self.offset + size]
        self.offset += size
        return value

    def u8(self) -> int:
        return self.take(1)[0]

    def u32(self) -> int:
        return struct.unpack("<I", self.take(4))[0]

    def i32(self) -> int:
        return struct.unpack("<i", self.take(4))[0]

    def f32(self) -> float:
        return struct.unpack("<f", self.take(4))[0]

    def text8(self) -> str:
        return self.take(self.u8()).decode("ascii", errors="replace")


def parse_sprite(data: bytes, source: str) -> dict:
    r = Reader(data)
    version = r.text8()
    texture_path = r.text8().replace("\\", "/")
    rectangle_count = r.u32()
    rectangles = []
    for _ in range(rectangle_count):
        left, top, right, bottom = (r.u32(), r.u32(), r.u32(), r.u32())
        rectangles.append({"x": left, "y": top, "width": right - left + 1, "height": bottom - top + 1})

    animation_count = r.u32()
    declarations = []
    for _ in range(animation_count):
        declarations.append({"name": r.text8(), "speed_scale": r.f32(), "frame_interval": r.f32()})

    animations = []
    try:
        for declaration in declarations:
            parts = []
            for _ in range(r.u32()):
                part = {
                    "name": r.text8(),
                    "canvas_width": r.i32(),
                    "canvas_height": r.i32(),
                    "origin_x": r.i32(),
                    "origin_y": r.i32(),
                    "frames": [],
                }
                for _ in range(r.u32()):
                    texture_slot = r.i32()
                    parent_slot = r.i32()
                    left, top, right, bottom = r.i32(), r.i32(), r.i32(), r.i32()
                    offset_x, offset_y = r.i32(), r.i32()
                    rotation = r.f32()
                    scale_x, scale_y = r.f32(), r.f32()
                    time_ms, alpha = r.i32(), r.i32()
                    part["frames"].append({
                        "texture_slot": texture_slot,
                        "parent_slot": parent_slot,
                        "region": {"x": left, "y": top, "width": right - left, "height": bottom - top},
                        "offset": {"x": offset_x, "y": offset_y},
                        "rotation": rotation,
                        "scale": {"x": scale_x, "y": scale_y},
                        "time_ms": time_ms,
                        "alpha": alpha,
                    })
                parts.append(part)
            animations.append({**declaration, "parts": parts})
    except (ValueError, struct.error) as exc:
        # Keep the fully useful header even if a future format variant has a new tail.
        return {
            "schema_version": 1,
            "source": source,
            "version": version,
            "texture_path": texture_path,
            "rectangles": rectangles,
            "animation_declarations": declarations,
            "parse_warning": str(exc),
            "parsed_bytes": r.offset,
            "total_bytes": len(data),
        }

    return {
        "schema_version": 1,
        "source": source,
        "version": version,
        "texture_path": texture_path,
        "rectangles": rectangles,
        "animations": animations,
        "parsed_bytes": r.offset,
        "total_bytes": len(data),
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("apk", type=Path)
    parser.add_argument("--output", type=Path, default=Path("assets_local/original"))
    args = parser.parse_args()
    apk = args.apk.resolve()
    output = args.output.resolve()
    if not apk.is_file():
        parser.error(f"APK not found: {apk}")
    output.mkdir(parents=True, exist_ok=True)

    extracted = []
    sprite_metadata = []
    with zipfile.ZipFile(apk) as archive:
        for name in archive.namelist():
            if not (name.startswith(CURATED_PREFIXES) or name in CURATED_FILES):
                continue
            if name.endswith("/"):
                continue
            target = output / name
            target.parent.mkdir(parents=True, exist_ok=True)
            data = archive.read(name)
            target.write_bytes(data)
            extracted.append(name)
            if name.endswith(".sprite"):
                metadata = parse_sprite(data, name)
                metadata_target = target.with_suffix(".sprite.json")
                metadata_target.write_text(json.dumps(metadata, ensure_ascii=False, indent=2), encoding="utf-8")
                sprite_metadata.append(str(metadata_target.relative_to(output)).replace("\\", "/"))

    manifest = {
        "schema_version": 1,
        "source_apk": apk.name,
        "extracted_count": len(extracted),
        "sprite_metadata_count": len(sprite_metadata),
        "files": extracted,
        "sprite_metadata": sprite_metadata,
    }
    (output / "import_manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Imported {len(extracted)} files and decoded {len(sprite_metadata)} sprite files into {output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
