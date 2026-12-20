"""Exporta los Tilemaps de una escena/prefab de Unity a JSON para build_tilemaps.gd.

Uso:
  python -I export_tilemaps.py <fichero.unity|.prefab> <proyecto_godot> [--dest assets] [--ppu 16]
         [--index guid_index.json] [-o .port/tilemaps/Main.json]

Por cada Tilemap: ruta del GameObject, posición en el mundo (px, Y hacia abajo), tamaño de celda
(px), sorting layer/orden, capa, tag, si tiene colisión (y si es trigger), si el material es Unlit,
sus celdas ya en coordenadas Godot (y_godot = -y_unity - 1) con sprite res://, tile de origen, flips
y color, y el catálogo de tiles ("tiles": ruta -> datos de export_ruletiles.read_tile) que usan sus
celdas. Los tilemaps salen en el orden de la jerarquía.

--extra-tile Tilemap=Assets/ruta.asset (repetible) añade al catálogo de ese tilemap un tile que no
está en sus celdas pero que el código coloca (p. ej. un tile público de un script).

Después, en Godot:
  godot --headless --path <proyecto> --script <skill>/scripts/godot/build_tilemaps.gd -- \\
        res://.port/tilemaps/Main.json res://scenes/tilemaps
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from dump_asset import AssetModel, _int32  # noqa: E402
from unity_yaml import (  # noqa: E402
    SPRITE_SINGLE_FILEID, ensure_outside_source, find_unity_root, is_ref, load_or_build_index,
    parse_unity_file, sprite_res_path, sprite_sheet_names, texture_meta,
)
from copy_assets import image_size, pivot_of  # noqa: E402
from export_ruletiles import read_tile, tile_sprites  # noqa: E402


def sprite_info(root, idx, ref, res_prefix):
    """Tamaño, pivote y PPU de un sprite referenciado."""
    rel = idx.path(ref.get("guid", ""))
    if not rel:
        return None
    ti = texture_meta(root, rel)
    ppu = float(ti.get("spritePixelsToUnits", 100) or 100)
    fid = int(ref.get("fileID", 0))
    res = sprite_res_path(root, idx, ref, res_prefix)
    if fid != SPRITE_SINGLE_FILEID and fid in sprite_sheet_names(ti):
        for s in ((ti.get("spriteSheet") or {}).get("sprites") or []):
            if isinstance(s, dict) and int(s.get("internalID", 0)) == fid:
                r = s.get("rect") or {}
                return {"res": res, "size": [int(r.get("width", 0)), int(r.get("height", 0))],
                        "pivot": list(pivot_of(s.get("alignment"), s.get("pivot"))), "ppu": ppu}
    size = image_size(Path(root) / rel) or (0, 0)
    return {"res": res, "size": list(size), "pivot": list(pivot_of(ti.get("alignment"), ti.get("spritePivot"))),
            "ppu": ppu}


def material_is_unlit(idx, ref) -> bool:
    """True si el material no recibe luces 2D de URP: Sprite-Unlit-Default (u otro "Unlit") o el
    Sprites-Default integrado (fileID 10754), que en el renderer 2D de URP se dibuja sin luz."""
    if not is_ref(ref):
        return False
    if int(ref.get("fileID", 0)) == 10754:
        return True
    return "Unlit" in (idx.path(ref.get("guid", "")) or "")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("asset")
    ap.add_argument("godot_project")
    ap.add_argument("--dest", default="assets")
    ap.add_argument("--ppu", type=float, default=16)
    ap.add_argument("--index")
    ap.add_argument("-o", "--out")
    ap.add_argument("--extra-tile", action="append", default=[], metavar="TILEMAP=Assets/x.asset")
    args = ap.parse_args()
    extra_tiles: dict[str, list[str]] = {}
    for e in args.extra_tile:
        tm_name, _, rel = e.partition("=")
        extra_tiles.setdefault(tm_name, []).append(rel)

    path = Path(args.asset).resolve()
    root = find_unity_root(path)
    godot = ensure_outside_source(root, Path(args.godot_project))
    idx = load_or_build_index(root, Path(args.index) if args.index else None)
    res_prefix = "res://" + args.dest.strip("/")
    model = AssetModel(path, parse_unity_file(path))

    tm_docs = root / "ProjectSettings" / "TagManager.asset"
    tags = parse_unity_file(tm_docs)[0].data if tm_docs.is_file() else {}
    layers = {i: n for i, n in enumerate(tags.get("layers", []) or []) if n}
    sorting_names = {_int32(s["uniqueID"]): s.get("name") for s in tags.get("m_SortingLayers", []) or []
                     if isinstance(s, dict) and isinstance(s.get("uniqueID"), int)}
    sorting_order = [s.get("name") for s in tags.get("m_SortingLayers", []) or [] if isinstance(s, dict)]

    def comps_of(go_id, class_id):
        return [model.by_id[c] for c in model.go_components.get(go_id, [])
                if c in model.by_id and model.by_id[c].class_id == class_id]

    def chain(go_id):
        """Lista de (go_id, transform) desde el GO hasta la raíz."""
        out = []
        cur = go_id
        while cur:
            t = model.transform_of(cur)
            out.append((cur, t))
            father = (t.data.get("m_Father") or {}).get("fileID") if t else 0
            ft = model.by_id.get(father) if father else None
            cur = (ft.data.get("m_GameObject") or {}).get("fileID") if ft and not ft.stripped else 0
        return out

    def hierarchy_key(go_id):
        """Orden en la jerarquía: índice en los m_Children del padre, de la raíz hacia abajo."""
        key = []
        for g, t in reversed(chain(go_id)):
            father = (t.data.get("m_Father") or {}).get("fileID") if t else 0
            ft = model.by_id.get(father) if father else None
            kids = [(c or {}).get("fileID") for c in (ft.data.get("m_Children") or [])] if ft else []
            tid = t.file_id if t else 0
            key.append(kids.index(tid) if tid in kids else len(kids))
        return key

    result = {"source": path.relative_to(root).as_posix(), "ppu": args.ppu, "tilemaps": []}
    sprite_cache: dict[tuple, dict] = {}
    tile_cache: dict[str, dict | None] = {}
    ordered = []
    for d in model.docs:
        if d.class_id != 1839735485 or d.stripped:
            continue
        go = (d.data.get("m_GameObject") or {}).get("fileID")
        god = model.by_id.get(go)
        ch = chain(go)
        # Posición mundial (sin rotación; escala acumulada)
        wx = wy = 0.0
        for _g, t in reversed(ch):
            if not t:
                continue
            p = t.data.get("m_LocalPosition", {}) or {}
            wx += float(p.get("x", 0))
            wy += float(p.get("y", 0))
        cell = [1.0, 1.0]
        for g, _t in ch:
            grids = comps_of(g, 156049354)
            if grids:
                cs = grids[0].data.get("m_CellSize", {}) or {}
                cell = [float(cs.get("x", 1)), float(cs.get("y", 1))]
                break
        renderer = (comps_of(go, 483693784) or [None])[0]
        collider = (comps_of(go, 19719996) or [None])[0]
        composite = (comps_of(go, 66) or [None])[0]
        trigger = bool((composite or collider).data.get("m_IsTrigger", 0)) if (composite or collider) else False
        sl = renderer.data.get("m_SortingLayerID") if renderer else None
        sl_name = sorting_names.get(_int32(sl), str(sl)) if isinstance(sl, int) else None

        arr = lambda k: [e.get("m_Data") if isinstance(e, dict) else None for e in d.data.get(k, []) or []]  # noqa: E731
        tiles_arr, sprites_arr = arr("m_TileAssetArray"), arr("m_TileSpriteArray")
        mats, cols = arr("m_TileMatrixArray"), arr("m_TileColorArray")
        cells = []
        used_sprites = {}
        for e in d.data.get("m_Tiles", []) or []:
            pos = e.get("first") or {}
            s = e.get("second") or {}
            si = int(s.get("m_TileSpriteIndex", 0))
            ti_ = int(s.get("m_TileIndex", 0))
            ref = sprites_arr[si] if si < len(sprites_arr) else None
            if not is_ref(ref) or not ref.get("guid"):
                continue
            key = (ref.get("guid"), int(ref.get("fileID", 0)))
            if key not in sprite_cache:
                sprite_cache[key] = sprite_info(root, idx, ref, res_prefix) or {}
            sp = sprite_cache[key]
            if not sp.get("res"):
                continue
            used_sprites[sp["res"]] = sp
            m = mats[int(s.get("m_TileMatrixIndex", 0))] if mats else None
            cell_out = {"x": int(pos.get("x", 0)), "y": -int(pos.get("y", 0)) - 1, "sprite": sp["res"]}
            tref = tiles_arr[ti_] if ti_ < len(tiles_arr) else None
            if is_ref(tref) and tref.get("guid"):
                cell_out["tile"] = idx.path(tref["guid"])
            if isinstance(m, dict):
                e00, e01, e10, e11 = (float(m.get(k, 0)) for k in ("e00", "e01", "e10", "e11"))
                if e01 or e10:
                    cell_out["transpose"] = True
                if e00 < 0 or e10 < 0:
                    cell_out["flip_h"] = True
                if e11 < 0 or e01 < 0:
                    cell_out["flip_v"] = True
            c = cols[int(s.get("m_TileColorIndex", 0))] if cols else None
            if isinstance(c, dict) and any(abs(float(c.get(k, 1)) - 1) > 1e-4 for k in "rgba"):
                cell_out["color"] = [float(c.get(k, 1)) for k in "rgba"]
            cells.append(cell_out)

        # Catálogo de tiles: los de las celdas y los añadidos con --extra-tile
        tm_name = str(god.data.get("m_Name")) if god else "?"
        tile_paths = [idx.path(t["guid"]) for t in tiles_arr if is_ref(t) and t.get("guid")]
        tile_paths += extra_tiles.get(tm_name, []) + extra_tiles.get(model.go_path(go), [])
        tiles = {}
        for rel in dict.fromkeys(p for p in tile_paths if p):
            if rel not in tile_cache:
                tile_cache[rel] = read_tile(root, idx, rel, res_prefix, keep_refs=True)
            t = tile_cache[rel]
            if not t:
                continue
            for res in tile_sprites(t):
                ref = t["_refs"].get(res)
                key = (ref.get("guid"), int(ref.get("fileID", 0))) if ref else None
                if key and key not in sprite_cache:
                    sprite_cache[key] = sprite_info(root, idx, ref, res_prefix) or {}
                if key and sprite_cache[key].get("res"):
                    used_sprites[res] = sprite_cache[key]
            tiles[rel] = {k: v for k, v in t.items() if k != "_refs"}
        unlit = any(material_is_unlit(idx, m) for m in (renderer.data.get("m_Materials") or [])) if renderer else False

        ppu = args.ppu
        ordered.append((hierarchy_key(go), {
            "name": tm_name,
            "path": model.go_path(go),
            "active": bool(god.data.get("m_IsActive", 1)) if god else True,
            "tag": god.data.get("m_TagString") if god else None,
            "unity_layer": god.data.get("m_Layer", 0) if god else 0,
            "unity_layer_name": layers.get(god.data.get("m_Layer", 0)) if god else None,
            "position": [wx * ppu, -wy * ppu],
            "cell_size": [int(round(cell[0] * ppu)), int(round(cell[1] * ppu))],
            "tile_anchor": [float((d.data.get("m_TileAnchor") or {}).get(k, 0.5)) for k in "xy"],
            "color": [float((d.data.get("m_Color") or {}).get(k, 1)) for k in "rgba"],
            "sorting_layer": sl_name,
            "sorting_layer_index": sorting_order.index(sl_name) if sl_name in sorting_order else None,
            "sorting_order": renderer.data.get("m_SortingOrder", 0) if renderer else 0,
            "collision": bool(collider),
            "trigger": trigger,
            "unlit": unlit,
            "sprites": used_sprites,
            "tiles": tiles,
            "cells": cells,
        }))
    ordered.sort(key=lambda e: e[0])
    result["tilemaps"] = [t for _k, t in ordered]
    for name in extra_tiles:
        if not any(name in (t["name"], t["path"]) for t in result["tilemaps"]):
            print(f"AVISO --extra-tile: no hay ningún tilemap {name}", file=sys.stderr)

    out = Path(args.out) if args.out else godot / ".port" / "tilemaps" / (path.stem + ".json")
    if not out.is_absolute():
        out = godot / out
    out = ensure_outside_source(root, out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(result, indent=1, ensure_ascii=False), encoding="utf-8")
    for t in result["tilemaps"]:
        print(f"  {t['path']}: {len(t['cells'])} celdas, {len(t['sprites'])} sprites"
              f"{', colisión' if t['collision'] else ''}{' (trigger)' if t['trigger'] else ''}"
              f"{', inactivo' if not t['active'] else ''}", file=sys.stderr)
    print(f"OK -> {out}", file=sys.stderr)


if __name__ == "__main__":
    main()
