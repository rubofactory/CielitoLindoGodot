"""Utilidades comunes para leer proyectos Unity sin tocarlos.

- Parser del subconjunto de YAML que emite Unity (etiquetas !u!, anclas &fileID,
  objetos 'stripped', mapas en línea {..}, escalares partidos en varias líneas).
- Índice GUID -> ruta a partir de los ficheros .meta.
- Tabla de ClassID -> nombre de clase.
- Protección: ninguna salida puede caer dentro del proyecto Unity de origen.

Solo usa la biblioteca estándar.
"""
from __future__ import annotations

import json
import os
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

# ---------------------------------------------------------------------------
# Seguridad: el proyecto de origen es de solo lectura
# ---------------------------------------------------------------------------


class SourceWriteError(RuntimeError):
    pass


def ensure_outside_source(source_root: Path, out_path: Path) -> Path:
    """Aborta si out_path está dentro de source_root. Devuelve la ruta resuelta."""
    src = Path(source_root).resolve()
    out = Path(out_path).resolve()
    if out == src or src in out.parents:
        raise SourceWriteError(
            f"Ruta de salida dentro del proyecto Unity de origen (solo lectura): {out}"
        )
    return out


def find_unity_root(path: Path) -> Path:
    """Sube desde path hasta encontrar una carpeta con Assets/ y ProjectSettings/."""
    p = Path(path).resolve()
    for cand in [p, *p.parents]:
        if (cand / "Assets").is_dir() and (cand / "ProjectSettings").is_dir():
            return cand
    raise FileNotFoundError(f"No es un proyecto Unity (falta Assets/ProjectSettings): {path}")


# ---------------------------------------------------------------------------
# ClassIDs de Unity (https://docs.unity3d.com/Manual/ClassIDReference.html)
# ---------------------------------------------------------------------------

CLASS_IDS = {
    1: "GameObject", 2: "Component", 4: "Transform", 8: "Behaviour",
    20: "Camera", 21: "Material", 23: "MeshRenderer", 25: "Renderer",
    28: "Texture2D", 29: "OcclusionCullingSettings", 33: "MeshFilter",
    43: "Mesh", 48: "Shader", 49: "TextAsset", 50: "Rigidbody2D",
    56: "Collider2D", 58: "CircleCollider2D", 60: "PolygonCollider2D",
    61: "BoxCollider2D", 62: "PhysicsMaterial2D", 66: "CompositeCollider2D",
    68: "EdgeCollider2D", 70: "CapsuleCollider2D", 74: "AnimationClip",
    81: "AudioListener", 82: "AudioSource", 83: "AudioClip", 84: "RenderTexture",
    90: "Avatar", 91: "AnimatorController", 95: "Animator", 96: "TrailRenderer",
    102: "TextMesh", 104: "RenderSettings", 108: "Light", 114: "MonoBehaviour",
    115: "MonoScript", 120: "LineRenderer", 128: "Font", 157: "LightmapSettings",
    196: "NavMeshSettings", 198: "ParticleSystem", 199: "ParticleSystemRenderer",
    210: "SortingGroup", 212: "SpriteRenderer", 213: "Sprite", 221: "AnimatorOverrideController",
    222: "CanvasRenderer", 223: "Canvas", 224: "RectTransform", 225: "CanvasGroup",
    240: "AudioMixer", 241: "AudioMixerController", 243: "AudioMixerGroupController",
    244: "AudioMixerEffectController", 245: "AudioMixerSnapshotController",
    290: "AssetBundle", 319: "AvatarMask", 320: "PlayableDirector", 328: "VideoPlayer",
    329: "VideoClip", 331: "SpriteMask", 687078895: "SpriteAtlas",
    1001: "PrefabInstance", 1101: "AnimatorStateTransition", 1102: "AnimatorState",
    1107: "AnimatorStateMachine", 1109: "AnimatorTransition", 1111: "AnimatorTransitionBase",
    156049354: "Grid", 483693784: "TilemapRenderer", 1839735485: "Tilemap",
    19719996: "TilemapCollider2D", 1660057539: "SceneRoots", 850595691: "LightingSettings",
}


def class_name(class_id: int) -> str:
    return CLASS_IDS.get(class_id, f"Class{class_id}")


# ---------------------------------------------------------------------------
# Parser YAML de Unity
# ---------------------------------------------------------------------------

_DOC_RE = re.compile(r"^--- !u!(\d+) &(-?\d+)( stripped)?")
_KEY_RE = re.compile(r"^([^\s'\"{\[\-][^:]*?|-[^\s][^:]*?):(?: |$)")
_INT_RE = re.compile(r"^-?\d+$")
_FLOAT_RE = re.compile(r"^-?(\d+\.\d*|\.\d+|\d+)([eE][-+]?\d+)?$")
_HEX32_RE = re.compile(r"^[0-9a-fA-F]{32}$")


@dataclass
class UnityDoc:
    class_id: int
    file_id: int
    stripped: bool
    type_name: str          # p.ej. "GameObject", "MonoBehaviour"
    data: dict = field(default_factory=dict)

    @property
    def class_name(self) -> str:
        return class_name(self.class_id)


def _convert_scalar(s: str):
    if s == "":
        return ""
    if s[0] == "'":
        return s[1:-1].replace("''", "'") if s.endswith("'") and len(s) > 1 else s[1:]
    if s[0] == '"':
        body = s[1:-1] if s.endswith('"') and len(s) > 1 else s[1:]
        try:
            return json.loads('"' + body + '"')
        except json.JSONDecodeError:
            return body.encode("utf-8").decode("unicode_escape", errors="replace")
    if _HEX32_RE.match(s):          # GUIDs: nunca convertir a número
        return s
    if _INT_RE.match(s):
        return int(s)
    if _FLOAT_RE.match(s):
        return float(s)
    return s


class _FlowParser:
    """Parser de colecciones en línea: {a: 1, b: {c: 2}}, [1, 2]."""

    def __init__(self, text: str):
        self.t = text
        self.i = 0

    def ws(self):
        while self.i < len(self.t) and self.t[self.i] in " \t\n":
            self.i += 1

    def value(self):
        self.ws()
        if self.i >= len(self.t):
            return ""
        c = self.t[self.i]
        if c == "{":
            return self.mapping()
        if c == "[":
            return self.sequence()
        if c in "'\"":
            return self.quoted()
        return self.plain()

    def mapping(self):
        self.i += 1
        out = {}
        while True:
            self.ws()
            if self.i >= len(self.t):
                return out
            if self.t[self.i] == "}":
                self.i += 1
                return out
            if self.t[self.i] == ",":
                self.i += 1
                continue
            key = self.key()
            self.ws()
            if self.i < len(self.t) and self.t[self.i] == ":":
                self.i += 1
                out[key] = self.value()
            else:
                out[key] = None

    def sequence(self):
        self.i += 1
        out = []
        while True:
            self.ws()
            if self.i >= len(self.t):
                return out
            if self.t[self.i] == "]":
                self.i += 1
                return out
            if self.t[self.i] == ",":
                self.i += 1
                continue
            out.append(self.value())

    def key(self):
        if self.t[self.i] in "'\"":
            return str(self.quoted())
        start = self.i
        while self.i < len(self.t) and self.t[self.i] not in ":,}":
            self.i += 1
        return self.t[start:self.i].strip()

    def quoted(self):
        q = self.t[self.i]
        start = self.i
        self.i += 1
        while self.i < len(self.t):
            ch = self.t[self.i]
            if q == '"' and ch == "\\":
                self.i += 2
                continue
            if ch == q:
                if q == "'" and self.i + 1 < len(self.t) and self.t[self.i + 1] == "'":
                    self.i += 2
                    continue
                self.i += 1
                break
            self.i += 1
        return _convert_scalar(self.t[start:self.i])

    def plain(self):
        start = self.i
        while self.i < len(self.t) and self.t[self.i] not in ",}]":
            self.i += 1
        return _convert_scalar(self.t[start:self.i].strip())


def _parse_value_text(text: str):
    text = text.strip()
    if text.startswith("{") or text.startswith("["):
        return _FlowParser(text).value()
    return _convert_scalar(text)


def _quote_closed(s: str) -> bool:
    """s empieza por comilla; ¿está cerrada?"""
    q = s[0]
    i = 1
    while i < len(s):
        ch = s[i]
        if q == '"' and ch == "\\":
            i += 2
            continue
        if ch == q:
            if q == "'" and i + 1 < len(s) and s[i + 1] == "'":
                i += 2
                continue
            return True
        i += 1
    return False


def _brackets_balanced(s: str) -> bool:
    depth = 0
    quote = None
    i = 0
    while i < len(s):
        ch = s[i]
        if quote:
            if quote == '"' and ch == "\\":
                i += 2
                continue
            if ch == quote:
                quote = None
        elif ch in "'\"":
            quote = ch
        elif ch in "{[":
            depth += 1
        elif ch in "}]":
            depth -= 1
        i += 1
    return depth <= 0


def _split_value(content: str) -> str | None:
    """Devuelve el texto de valor de una línea 'key: value' o '- value'."""
    if content.startswith("- ") or content == "-":
        rest = content[2:] if content.startswith("- ") else ""
        m = _KEY_RE.match(rest)
        if m:
            return rest[m.end():]
        return rest
    m = _KEY_RE.match(content)
    if m:
        return content[m.end():]
    return None


def _logical_lines(raw_lines: list[str]) -> list[tuple[int, str]]:
    """Une líneas de continuación (escalares partidos, comillas, mapas en línea)."""
    out: list[tuple[int, str]] = []
    i = 0
    n = len(raw_lines)
    while i < n:
        raw = raw_lines[i].rstrip("\r\n")
        if not raw.strip():
            i += 1
            continue
        indent = len(raw) - len(raw.lstrip(" "))
        content = raw.strip()
        i += 1
        val = _split_value(content)
        if val is not None and val.strip():
            v = val.strip()
            if v[0] in "'\"" and not _quote_closed(v):
                while i < n and not _quote_closed(v):
                    nxt = raw_lines[i].rstrip("\r\n").strip()
                    content += ("\\n" if not nxt and v[0] == '"' else ("\n" if not nxt else " ")) + nxt
                    v += " " + nxt
                    i += 1
            elif v[0] in "{[" and not _brackets_balanced(v):
                while i < n and not _brackets_balanced(v):
                    nxt = raw_lines[i].rstrip("\r\n").strip()
                    content += " " + nxt
                    v += " " + nxt
                    i += 1
            elif v[0] not in "{['\"":
                # Escalar plano: las líneas más indentadas que la clave son continuación.
                # En '- clave: valor' la clave está en la columna indent+2.
                key_col = indent
                if content.startswith("- ") and _KEY_RE.match(content[2:]):
                    key_col = indent + 2
                while i < n:
                    nraw = raw_lines[i].rstrip("\r\n")
                    if not nraw.strip():
                        break
                    nind = len(nraw) - len(nraw.lstrip(" "))
                    if nind <= key_col:
                        break
                    content += " " + nraw.strip()
                    i += 1
        out.append((indent, content))
    return out


def _parse_block(lines, i, indent):
    if i >= len(lines):
        return None, i
    ind, content = lines[i]
    if ind == indent and (content.startswith("- ") or content == "-"):
        return _parse_seq(lines, i, indent)
    return _parse_map(lines, i, indent)


def _parse_map(lines, i, indent):
    out = {}
    while i < len(lines):
        ind, content = lines[i]
        if ind < indent or (ind == indent and (content.startswith("- ") or content == "-")):
            break
        if ind > indent:      # indentación inesperada: se ignora con tolerancia
            i += 1
            continue
        m = _KEY_RE.match(content)
        if not m:
            i += 1
            continue
        key = m.group(1).strip()
        rest = content[m.end():].strip()
        i += 1
        if rest:
            out[key] = _parse_value_text(rest)
            continue
        if i < len(lines):
            nind, ncontent = lines[i]
            if nind > indent:
                out[key], i = _parse_block(lines, i, nind)
                continue
            if nind == indent and (ncontent.startswith("- ") or ncontent == "-"):
                out[key], i = _parse_seq(lines, i, indent)
                continue
        out[key] = ""
    return out, i


def _parse_seq(lines, i, indent):
    out = []
    while i < len(lines):
        ind, content = lines[i]
        if ind != indent or not (content.startswith("- ") or content == "-"):
            break
        rest = content[2:].strip() if content.startswith("- ") else ""
        if not rest:
            i += 1
            if i < len(lines) and lines[i][0] > indent:
                val, i = _parse_block(lines, i, lines[i][0])
                out.append(val)
            else:
                out.append(None)
            continue
        if _KEY_RE.match(rest) and rest[0] not in "{['\"":
            # Elemento que es un mapa: su primera clave va en la columna indent+2
            lines[i] = (indent + 2, rest)
            val, i = _parse_map(lines, i, indent + 2)
            out.append(val)
            continue
        out.append(_parse_value_text(rest))
        i += 1
    return out, i


def parse_yaml_text(text: str):
    """Parsea un bloque YAML simple (sin cabeceras !u!). Útil para .meta y ProjectSettings."""
    lines = _logical_lines(text.splitlines())
    if not lines:
        return {}
    val, _ = _parse_block(lines, 0, lines[0][0])
    return val


def parse_unity_file(path: Path) -> list[UnityDoc]:
    """Parsea un .unity/.prefab/.asset/.anim/.controller en una lista de documentos."""
    text = Path(path).read_text(encoding="utf-8", errors="replace")
    docs: list[UnityDoc] = []
    header = None
    body: list[str] = []

    def flush():
        if header is None:
            return
        cid, fid, stripped = header
        lines = _logical_lines(body)
        data, _ = _parse_map(lines, 0, 0) if lines else ({}, 0)
        type_name = next(iter(data), class_name(cid))
        inner = data.get(type_name) if isinstance(data.get(type_name), dict) else {}
        docs.append(UnityDoc(cid, fid, stripped, type_name, inner or {}))

    for line in text.splitlines():
        m = _DOC_RE.match(line)
        if m:
            flush()
            header = (int(m.group(1)), int(m.group(2)), bool(m.group(3)))
            body = []
        elif line.startswith("%"):
            continue
        elif header is not None:
            body.append(line)
    flush()
    return docs


def parse_meta(path: Path) -> dict:
    return parse_yaml_text(Path(path).read_text(encoding="utf-8", errors="replace")) or {}


# ---------------------------------------------------------------------------
# Referencias e índice GUID
# ---------------------------------------------------------------------------

BUILTIN_GUIDS = {
    "0000000000000000e000000000000000": "builtin_extra",
    "0000000000000000f000000000000000": "builtin_default",
    "0000000000000000d000000000000000": "builtin_editor",
}


def is_ref(v) -> bool:
    return isinstance(v, dict) and "fileID" in v and set(v) <= {"fileID", "guid", "type"}


class GuidIndex:
    """GUID -> ruta relativa al proyecto (Assets/..., Packages/..., Library/PackageCache/...)."""

    def __init__(self, root: Path):
        self.root = Path(root)
        self.paths: dict[str, str] = {}

    @classmethod
    def build(cls, root: Path, include_packages: bool = True) -> "GuidIndex":
        idx = cls(root)
        bases = [root / "Assets"]
        if include_packages:
            bases += [root / "Packages", root / "Library" / "PackageCache"]
        for base in bases:
            if not base.is_dir():
                continue
            for dirpath, _dirs, files in os.walk(base):
                for f in files:
                    if not f.endswith(".meta"):
                        continue
                    mp = Path(dirpath) / f
                    try:
                        with open(mp, encoding="utf-8", errors="replace") as fh:
                            for _ in range(4):
                                line = fh.readline()
                                if line.startswith("guid:"):
                                    guid = line.split(":", 1)[1].strip()
                                    rel = mp.relative_to(root).as_posix()[:-5]
                                    idx.paths.setdefault(guid, rel)
                                    break
                    except OSError:
                        pass
        return idx

    def path(self, guid: str) -> str | None:
        if guid in BUILTIN_GUIDS:
            return BUILTIN_GUIDS[guid]
        return self.paths.get(guid)

    def save(self, out: Path):
        Path(out).write_text(json.dumps(self.paths, indent=1, sort_keys=True), encoding="utf-8")

    @classmethod
    def load(cls, root: Path, path: Path) -> "GuidIndex":
        idx = cls(root)
        idx.paths = json.loads(Path(path).read_text(encoding="utf-8"))
        return idx


def load_or_build_index(root: Path, cache: Path | None) -> GuidIndex:
    if cache and Path(cache).is_file():
        return GuidIndex.load(root, cache)
    idx = GuidIndex.build(root)
    if cache:
        idx.save(cache)
    return idx


# ---------------------------------------------------------------------------
# Conversión de rutas Unity -> res://
# ---------------------------------------------------------------------------


def unity_to_res(unity_rel: str, res_prefix: str = "res://assets") -> str:
    """Assets/Sprites/a.png -> res://assets/Sprites/a.png (misma estructura de carpetas)."""
    rel = unity_rel
    if rel.startswith("Assets/"):
        rel = rel[len("Assets/"):]
    return res_prefix.rstrip("/") + "/" + rel


SPRITE_SINGLE_FILEID = 21300000


def texture_meta(root: Path, unity_rel: str) -> dict:
    """TextureImporter del .meta de una textura ({} si no hay)."""
    p = Path(root) / (unity_rel + ".meta")
    if not p.is_file():
        return {}
    return parse_meta(p).get("TextureImporter", {}) or {}


def sprite_sheet_names(ti: dict) -> dict[int, str]:
    """internalID (fileID) -> nombre de sub-sprite de una textura en modo Multiple."""
    out: dict[int, str] = {}
    for e in ti.get("internalIDToNameTable", []) or []:
        if isinstance(e, dict):
            first = e.get("first") or {}
            for _k, v in (first.items() if isinstance(first, dict) else []):
                out[int(v)] = str(e.get("second"))
    for s in ((ti.get("spriteSheet") or {}).get("sprites") or []):
        if isinstance(s, dict) and "internalID" in s:
            out[int(s["internalID"])] = str(s.get("name"))
    return out


def safe_name(name: str) -> str:
    return re.sub(r"[^\w\-\.]", "_", name)


def sprite_res_path(root: Path, idx: "GuidIndex", ref: dict, res_prefix: str = "res://assets") -> str | None:
    """Referencia de sprite {fileID, guid} -> ruta res:// de la textura o de su AtlasTexture.

    Convención (la crea copy_assets.py): el sub-sprite 'nombre' de 'dir/hoja.png' está en
    'dir/hoja.sprites/nombre.tres'.
    """
    if not is_ref(ref) or not ref.get("guid"):
        return None
    rel = idx.path(ref["guid"])
    if not rel or not rel.startswith("Assets/"):
        return None
    fid = int(ref.get("fileID", 0))
    if fid in (SPRITE_SINGLE_FILEID, 2800000):
        return unity_to_res(rel, res_prefix)
    names = sprite_sheet_names(texture_meta(root, rel))
    if fid in names:
        stem = Path(rel)
        sheet_dir = unity_to_res(str(stem.with_suffix("")).replace("\\", "/") + ".sprites", res_prefix)
        return f"{sheet_dir}/{safe_name(names[fid])}.tres"
    return unity_to_res(rel, res_prefix)


def eprint(*a):
    print(*a, file=sys.stderr)
