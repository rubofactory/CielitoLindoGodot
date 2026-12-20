"""Exporta tiles de Unity (Tile y RuleTile de 2D Tilemap Extras) a JSON para build_tilemaps.gd y RuleTile.gd.

Uso:
  python -I export_ruletiles.py <fichero.asset> [<fichero.asset> ...] [--index guid_index.json] [--dest assets]
         [-o salida.json]

Por cada tile:
  Tile:     {"name", "path", "kind": "Tile", "sprite", "color", "collider"}
  RuleTile: {"name", "path", "kind": "RuleTile", "default_sprite", "default_collider",
             "rules": [{"neighbors": [8 enteros], "sprite", "sprites", "output", "transform", "collider"}]}

Vecinos en el orden de RuleTile.GetMatchingNeighboringTiles: fila de arriba (y + 1) de izquierda a derecha,
la fila central sin la celda propia y la fila de abajo (y - 1); 0 = DontCare, 1 = This, 2 = NotThis.
collider: 0 None, 1 Sprite, 2 Grid (Tile.ColliderType). output: 0 Single, 1 Random, 2 Animation.
transform: 0 Fixed, 1 Rotated, 2 MirrorX, 3 MirrorY.

Avisa (stderr) de lo que RuleTile.gd no reproduce: reglas con transformación, salida aleatoria o animada,
GameObjects por regla y posiciones de vecino propias (m_NeighborPositions de versiones nuevas).
El módulo también lo usa export_tilemaps.py (read_tile).
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from unity_yaml import (  # noqa: E402
    ensure_outside_source, find_unity_root, is_ref, load_or_build_index, parse_unity_file, sprite_res_path,
)

NEIGHBOR_COUNT = 8


def _neighbors(raw) -> list[int]:
    """m_Neighbors: int[8] serializado como hexadecimal (4 bytes little-endian por entero) o como lista.

    El lector YAML convierte en número la cadena si solo tiene dígitos: se rellena con ceros a la izquierda.
    """
    if isinstance(raw, list):
        return [int(v) for v in raw]
    text = str(raw)
    text = text.zfill(NEIGHBOR_COUNT * 8) if isinstance(raw, int) else text
    out = []
    for i in range(0, len(text) - len(text) % 8, 8):
        out.append(int.from_bytes(bytes.fromhex(text[i:i + 8]), "little", signed=True))
    return out


def _color(c) -> list[float]:
    c = c or {}
    return [float(c.get(k, 1)) for k in "rgba"]


def read_tile(root: Path, idx, rel: str, res_prefix: str = "res://assets", warn=None,
              keep_refs: bool = False) -> dict | None:
    """Lee un .asset de tile (ruta relativa al proyecto Unity). None si no es un Tile ni un RuleTile.

    Con keep_refs, añade "_refs": {res: referencia del sprite} (no va al JSON).
    """
    warn = warn or (lambda m: print("AVISO " + m, file=sys.stderr))
    path = Path(root) / rel
    if not path.is_file():
        warn(f"{rel}: no existe")
        return None
    docs = parse_unity_file(path)
    data = next((d.data for d in docs if d.class_id == 114), None)
    if data is None:
        warn(f"{rel}: no es un MonoBehaviour")
        return None
    name = str(data.get("m_Name") or Path(rel).stem)
    refs: dict[str, dict] = {}  # res -> referencia {fileID, guid}, para que export_tilemaps lea tamaño y pivote

    def sprite(ref):
        res = sprite_res_path(root, idx, ref, res_prefix) if is_ref(ref) else None
        if res:
            refs[res] = ref
        return res

    tile = _read_tile_data(data, name, rel, sprite, warn)
    if tile is not None and keep_refs:
        tile["_refs"] = refs
    return tile


def _read_tile_data(data: dict, name: str, rel: str, sprite, warn) -> dict | None:
    if "m_TilingRules" in data:
        if data.get("m_NeighborPositions"):
            warn(f"{name}: usa m_NeighborPositions (vecindad propia); RuleTile.gd solo admite la 3x3 estándar")
        rules = []
        for i, r in enumerate(data.get("m_TilingRules") or []):
            sprites = [sprite(s) for s in (r.get("m_Sprites") or [])]
            rule = {
                "neighbors": _neighbors(r.get("m_Neighbors", "")),
                "sprite": sprites[0] if sprites else None,
                "sprites": sprites,
                "output": int(r.get("m_Output", 0) or 0),
                "transform": int(r.get("m_RuleTransform", 0) or 0),
                "collider": int(r.get("m_ColliderType", 1) or 0),
            }
            if len(rule["neighbors"]) != NEIGHBOR_COUNT:
                warn(f"{name} regla {i}: {len(rule['neighbors'])} vecinos en lugar de {NEIGHBOR_COUNT}")
            if any(v not in (0, 1, 2) for v in rule["neighbors"]):
                warn(f"{name} regla {i}: vecinos con valores propios {rule['neighbors']}")
            if rule["transform"]:
                warn(f"{name} regla {i}: transformación {rule['transform']} (Rotated/Mirror) no soportada")
            if rule["output"]:
                warn(f"{name} regla {i}: salida {rule['output']} (Random/Animation) no soportada; se usa el primer sprite")
            if is_ref(r.get("m_GameObject")) and r["m_GameObject"].get("guid"):
                warn(f"{name} regla {i}: instancia un GameObject; no se porta")
            rules.append(rule)
        return {
            "name": name, "path": rel, "kind": "RuleTile",
            "default_sprite": sprite(data.get("m_DefaultSprite")),
            "default_collider": int(data.get("m_DefaultColliderType", 1) or 0),
            "rules": rules,
        }
    if "m_Sprite" in data:
        return {
            "name": name, "path": rel, "kind": "Tile",
            "sprite": sprite(data.get("m_Sprite")),
            "color": _color(data.get("m_Color")),
            "collider": int(data.get("m_ColliderType", 1) or 0),
        }
    warn(f"{name}: tipo de tile no soportado")
    return None


def tile_sprites(tile: dict) -> list[str]:
    """Sprites que puede mostrar un tile (el de un Tile, o el por defecto y los de las reglas de un RuleTile)."""
    if tile["kind"] == "Tile":
        return [tile["sprite"]] if tile.get("sprite") else []
    out = [tile["default_sprite"]] if tile.get("default_sprite") else []
    for r in tile["rules"]:
        out += [s for s in r["sprites"] if s]
    return list(dict.fromkeys(out))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("assets", nargs="+")
    ap.add_argument("--index")
    ap.add_argument("--dest", default="assets")
    ap.add_argument("-o", "--out")
    args = ap.parse_args()
    first = Path(args.assets[0]).resolve()
    root = find_unity_root(first)
    idx = load_or_build_index(root, Path(args.index) if args.index else None)
    res_prefix = "res://" + args.dest.strip("/")
    tiles = []
    for a in args.assets:
        rel = Path(a).resolve().relative_to(root).as_posix()
        t = read_tile(root, idx, rel, res_prefix)
        if t:
            tiles.append(t)
            extra = f", {len(t['rules'])} reglas" if t["kind"] == "RuleTile" else ""
            print(f"  {t['name']}: {t['kind']}{extra}", file=sys.stderr)
    text = json.dumps(tiles, indent=1, ensure_ascii=False)
    if args.out:
        out = ensure_outside_source(root, Path(args.out))
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(text, encoding="utf-8")
        print(f"OK -> {out}", file=sys.stderr)
    else:
        print(text)


if __name__ == "__main__":
    main()
