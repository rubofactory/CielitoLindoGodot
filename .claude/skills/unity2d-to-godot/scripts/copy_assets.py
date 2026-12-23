"""Copia los recursos de un proyecto Unity a un proyecto Godot, con la misma estructura.

Uso:
  python -I copy_assets.py <proyecto_unity> <proyecto_godot> [--dest assets] [--ppu 16]
         [--exclude "Addons/TextMesh Pro/*" ...] [--meta-dir .port] [--dry-run] [--force]

- Assets/<ruta> -> <proyecto_godot>/<dest>/<ruta> (texturas, audio, fuentes, texto/datos).
- Hojas de sprites (modo Multiple) -> un AtlasTexture por sub-sprite en <hoja>.sprites/<nombre>.tres.
- .csv -> se escribe <fichero>.csv.import con importer="keep" para que Godot NO lo convierta
  en traducción y se pueda leer con FileAccess como en Resources.Load<TextAsset>.
- <meta-dir>/sprites.json: por textura, PPU, pivote, tamaño, filtro, borde 9-slice y los valores
  Godot equivalentes (centered=false + offset, escala = ppu_mundo / ppu_sprite).
- <meta-dir>/asset_map.json: GUID de Unity -> ruta res://.
Nunca borra nada; no sobrescribe si el destino es igual (o con --force).
"""
from __future__ import annotations

import argparse
import fnmatch
import json
import shutil
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from unity_yaml import (  # noqa: E402
    ensure_outside_source, find_unity_root, parse_meta, safe_name, unity_to_res,
)

TEXTURES = {".png", ".jpg", ".jpeg", ".tga", ".bmp", ".webp", ".svg"}
AUDIO = {".wav", ".ogg", ".mp3"}
FONTS = {".ttf", ".otf", ".woff", ".woff2", ".fnt"}
DATA = {".txt", ".json", ".csv", ".xml", ".md", ".yaml", ".yml"}
# Carpetas especiales de Unity que no llegan al juego. "Editor" no está: en Unity solo hace de editor el código que
# contiene, y sus texturas pueden usarlas los prefabs del juego (Sprites/Dead/Editor/deadEditor.png en el editor de
# niveles); aquí solo se copian texturas, audio, fuentes y datos, nunca scripts.
SKIP_PARTS = {"Gizmos", "Editor Default Resources"}

# Alineación de sprites de Unity -> pivote normalizado (origen abajo-izquierda)
ALIGN = {0: (0.5, 0.5), 1: (0, 1), 2: (0.5, 1), 3: (1, 1), 4: (0, 0.5), 5: (1, 0.5),
         6: (0, 0), 7: (0.5, 0), 8: (1, 0)}


def image_size(p: Path) -> tuple[int, int] | None:
    try:
        with open(p, "rb") as f:
            head = f.read(32)
        if head[:8] == b"\x89PNG\r\n\x1a\n":
            w, h = struct.unpack(">II", head[16:24])
            return w, h
    except OSError:
        pass
    return None


def pivot_of(alignment, custom) -> tuple[float, float]:
    a = int(alignment or 0)
    if a == 9 and isinstance(custom, dict):
        return float(custom.get("x", 0.5)), float(custom.get("y", 0.5))
    return ALIGN.get(a, (0.5, 0.5))


def godot_sprite(w, h, pivot, ppu, world_ppu) -> dict:
    """Equivalente Godot de un sprite: Sprite2D con centered=false."""
    px, py = pivot
    return {
        "centered": False,
        "offset": [round(-px * w, 3), round(-(1 - py) * h, 3)],
        "scale": round(world_ppu / ppu, 6) if ppu else 1,
    }


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("unity_project")
    ap.add_argument("godot_project")
    ap.add_argument("--dest", default="assets")
    ap.add_argument("--ppu", type=float, default=16, help="píxeles por unidad del mundo")
    ap.add_argument("--exclude", action="append", default=[], help="glob sobre la ruta relativa a Assets/")
    ap.add_argument("--meta-dir", default=".port", help="carpeta (relativa al proyecto Godot) para los JSON")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--force", action="store_true")
    args = ap.parse_args()

    root = find_unity_root(Path(args.unity_project))
    godot = ensure_outside_source(root, Path(args.godot_project))
    if not (godot / "project.godot").is_file():
        sys.exit(f"No es un proyecto Godot: {godot}")
    assets = root / "Assets"
    res_prefix = "res://" + args.dest.strip("/")
    meta_dir = ensure_outside_source(root, godot / args.meta_dir)

    sprites: dict[str, dict] = {}
    asset_map: dict[str, str] = {}
    copied = skipped = 0
    ignored: dict[str, int] = {}
    filters = {}

    def write(path: Path, text: str):
        path = ensure_outside_source(root, path)
        if args.dry_run:
            return
        path.parent.mkdir(parents=True, exist_ok=True)
        if path.exists() and not args.force and path.read_text(encoding="utf-8", errors="replace") == text:
            return
        path.write_text(text, encoding="utf-8")

    for src in sorted(assets.rglob("*")):
        if not src.is_file() or src.suffix == ".meta":
            continue
        rel = src.relative_to(assets).as_posix()
        ext = src.suffix.lower()
        if any(fnmatch.fnmatch(rel, pat) for pat in args.exclude) or SKIP_PARTS & set(src.relative_to(assets).parts[:-1]):
            continue
        if ext not in TEXTURES | AUDIO | FONTS | DATA:
            ignored[ext] = ignored.get(ext, 0) + 1
            continue
        res = unity_to_res("Assets/" + rel, res_prefix)
        dst = ensure_outside_source(root, godot / res[len("res://"):])
        meta_p = Path(str(src) + ".meta")
        meta = parse_meta(meta_p) if meta_p.is_file() else {}
        if meta.get("guid"):
            asset_map[meta["guid"]] = res

        same = dst.exists() and dst.stat().st_size == src.stat().st_size and dst.stat().st_mtime >= src.stat().st_mtime
        if same and not args.force:
            skipped += 1
        else:
            copied += 1
            if not args.dry_run:
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(src, dst)

        if ext == ".csv":
            write(Path(str(dst) + ".import"), '[remap]\n\nimporter="keep"\n')

        if ext in TEXTURES:
            ti = meta.get("TextureImporter", {}) or {}
            ts = ti.get("textureSettings", {}) or {}
            ppu = float(ti.get("spritePixelsToUnits", 100) or 100)
            size = image_size(src)
            mode = int(ti.get("spriteMode", 0) or 0)
            # -1 = "por defecto" del importador de Unity, que es Bilinear
            filt = {-1: "linear", 0: "nearest", 1: "linear", 2: "linear"}.get(ts.get("filterMode"), "linear")
            filters[filt] = filters.get(filt, 0) + 1
            info = {
                "unity": "Assets/" + rel,
                "textureType": ti.get("textureType"),
                "spriteMode": {0: "none", 1: "single", 2: "multiple", 3: "polygon"}.get(mode, mode),
                "ppu": ppu, "filter": filt, "wrapU": ts.get("wrapU"),
                "size": list(size) if size else None,
            }
            border = ti.get("spriteBorder") or {}
            if any(float(border.get(k, 0) or 0) for k in "xyzw"):
                # Unity: x=izq, y=abajo, z=dcha, w=arriba -> NinePatchRect patch_margin_*
                info["nine_patch"] = {"left": border.get("x"), "bottom": border.get("y"),
                                      "right": border.get("z"), "top": border.get("w")}
            if mode in (1, 3) and size:
                piv = pivot_of(ti.get("alignment"), ti.get("spritePivot"))
                info["pivot"] = list(piv)
                info["godot"] = godot_sprite(size[0], size[1], piv, ppu, args.ppu)
            if mode == 2:
                subs = []
                sheet_dir = dst.with_suffix(".sprites")
                for s in ((ti.get("spriteSheet") or {}).get("sprites") or []):
                    if not isinstance(s, dict):
                        continue
                    r = s.get("rect") or {}
                    x, y = float(r.get("x", 0)), float(r.get("y", 0))
                    w, h = float(r.get("width", 0)), float(r.get("height", 0))
                    if not size:
                        subs.append({"name": s.get("name"), "error": "tamaño de imagen desconocido"})
                        continue
                    gy = size[1] - y - h        # Unity: origen abajo; Godot: arriba
                    name = safe_name(str(s.get("name")))
                    piv = pivot_of(s.get("alignment"), s.get("pivot"))
                    tres = sheet_dir / f"{name}.tres"
                    write(tres,
                          '[gd_resource type="AtlasTexture" load_steps=2 format=3]\n\n'
                          f'[ext_resource type="Texture2D" path="{res}" id="1_r"]\n\n'
                          "[resource]\n"
                          'atlas = ExtResource("1_r")\n'
                          f"region = Rect2({x:g}, {gy:g}, {w:g}, {h:g})\n")
                    sb = s.get("border") or {}
                    sub = {"name": s.get("name"), "res": res[:-len(src.suffix)] + f".sprites/{name}.tres",
                           "region": [x, gy, w, h], "pivot": list(piv),
                           "godot": godot_sprite(w, h, piv, ppu, args.ppu)}
                    if any(float(sb.get(k, 0) or 0) for k in "xyzw"):
                        sub["nine_patch"] = {"left": sb.get("x"), "bottom": sb.get("y"),
                                             "right": sb.get("z"), "top": sb.get("w")}
                    subs.append(sub)
                info["sprites"] = subs
            sprites[res] = info

    if not args.dry_run:
        meta_dir.mkdir(parents=True, exist_ok=True)
        (meta_dir / "sprites.json").write_text(json.dumps(sprites, indent=1, ensure_ascii=False), encoding="utf-8")
        (meta_dir / "asset_map.json").write_text(json.dumps(asset_map, indent=1, sort_keys=True), encoding="utf-8")

    print(f"{'(simulación) ' if args.dry_run else ''}copiados {copied}, sin cambios {skipped}, "
          f"texturas {len(sprites)} -> {godot / args.dest}", file=sys.stderr)
    print(f"Filtros de textura: {filters}  (si casi todo es nearest, pon "
          "rendering/textures/canvas_textures/default_texture_filter=0)", file=sys.stderr)
    if ignored:
        print("No copiados (convertir a mano o no necesarios): " +
              ", ".join(f"{k or '(sin ext)'} x{v}" for k, v in sorted(ignored.items())), file=sys.stderr)


if __name__ == "__main__":
    main()
