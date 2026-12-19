"""Inventario de un proyecto Unity 2D para planificar su port a Godot.

Uso:
  python -I inventory.py <proyecto_unity> <carpeta_salida>

Genera en <carpeta_salida> (que NO puede estar dentro del proyecto Unity):
  inventory.md       informe legible: versión, paquetes, escenas, scripts, APIs usadas...
  port-checklist.md  lista de comprobación por escena/prefab/script
  guid_index.json    GUID -> ruta (lo reutilizan los demás scripts)
  usage.json         qué scripts y clases de componente usa cada escena/prefab
"""
from __future__ import annotations

import argparse
import collections
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from unity_yaml import (  # noqa: E402
    GuidIndex, class_name, ensure_outside_source, find_unity_root,
    parse_meta, parse_unity_file, parse_yaml_text,
)

# Patrones de API de Unity que condicionan el port (nombre -> regex sobre C#)
API_PATTERNS = {
    "Corrutinas": r"\bStartCoroutine\b|\bIEnumerator\b",
    "Invoke/InvokeRepeating": r"\bInvoke(Repeating)?\s*\(",
    "Input (legacy)": r"\bInput\.(GetKey|GetButton|GetAxis|GetMouse|touch)",
    "Input System (nuevo)": r"UnityEngine\.InputSystem|InputAction\b",
    "Física 2D (raycast/overlap)": r"Physics2D\.\w+",
    "Colisiones/triggers 2D": r"OnCollision\w*2D|OnTrigger\w*2D",
    "Rigidbody2D": r"\bRigidbody2D\b",
    "SceneManager": r"\bSceneManager\.\w+",
    "DontDestroyOnLoad": r"\bDontDestroyOnLoad\b",
    "PlayerPrefs": r"\bPlayerPrefs\.\w+",
    "Resources.Load": r"\bResources\.Load",
    "JsonUtility": r"\bJsonUtility\.\w+",
    "BinaryFormatter": r"\bBinaryFormatter\b",
    "File/Directory IO": r"\b(File|Directory)\.\w+|persistentDataPath",
    "Tilemap": r"\bTilemap\b|\bTileBase\b|\bTile\b",
    "Light2D (URP)": r"\bLight2D\b",
    "Cinemachine": r"Cinemachine",
    "TextMeshPro": r"\bTMP_\w+|TextMeshPro",
    "TextMesh (legacy)": r"\bTextMesh\b",
    "UI (uGUI)": r"UnityEngine\.UI\b|\bButton\b|\bImage\b|\bCanvas\b",
    "UI Toolkit": r"UnityEngine\.UIElements",
    "Animator": r"\bAnimator\b|\.SetTrigger|\.SetBool|\.SetFloat|\.SetInteger",
    "AudioSource/Mixer": r"\bAudioSource\b|\bAudioMixer\b",
    "ParticleSystem": r"\bParticleSystem\b",
    "Shader/Material en código": r"\bShader\.\w+|\.material\b|\bMaterialPropertyBlock\b",
    "Time.timeScale": r"Time\.timeScale",
    "Random": r"\bRandom\.\w+",
    "Mathf.RoundToInt (redondeo bancario)": r"Mathf\.RoundToInt|Mathf\.Round\b|Math\.Round",
    "Directivas #if": r"^\s*#if\b",
    "static (estado global)": r"\bpublic\s+static\b",
    "Eventos/delegados": r"\bevent\b|\bAction<|\bUnityEvent\b|\bdelegate\b",
    "async/Task": r"\basync\b|\bTask\b",
    "Reflexión/LINQ": r"System\.Reflection|System\.Linq",
    "Editor (UnityEditor)": r"\bUnityEditor\b",
}

SKIP_DIRS = {"Library", "Temp", "Logs", "obj", "UserSettings", "Build", "Builds"}


def human(n: int) -> str:
    for unit in ("B", "KB", "MB", "GB"):
        if n < 1024:
            return f"{n:.0f}{unit}"
        n /= 1024
    return f"{n:.1f}TB"


def script_info(path: Path) -> dict:
    src = path.read_text(encoding="utf-8", errors="replace")
    classes = re.findall(r"\b(?:class|struct|enum|interface)\s+(\w+)(?:\s*:\s*([\w\.<>, ]+))?", src)
    apis = [name for name, rx in API_PATTERNS.items() if re.search(rx, src, re.M)]
    ns = re.search(r"\bnamespace\s+([\w\.]+)", src)
    return {
        "lines": src.count("\n") + 1,
        "types": [{"name": c, "base": (b or "").strip()} for c, b in classes],
        "apis": apis,
        "namespace": ns.group(1) if ns else "",
        "usings": sorted(set(re.findall(r"^\s*using\s+([\w\.]+)\s*;", src, re.M))),
    }


def project_settings(root: Path) -> dict:
    ps = root / "ProjectSettings"
    out: dict = {}

    def load(name):
        p = ps / name
        if not p.is_file():
            return {}
        try:
            docs = parse_unity_file(p)
            return docs[0].data if docs else {}
        except Exception:  # noqa: BLE001
            return {}

    ver = ps / "ProjectVersion.txt"
    if ver.is_file():
        out["version"] = (parse_yaml_text(ver.read_text(encoding="utf-8")) or {}).get("m_EditorVersion", "?")
    tags = load("TagManager.asset")
    out["tags"] = [t for t in tags.get("tags", []) or [] if t]
    layers = tags.get("layers", []) or []
    out["layers"] = {i: n for i, n in enumerate(layers) if n}
    out["sorting_layers"] = [s.get("name") for s in tags.get("m_SortingLayers", []) or [] if isinstance(s, dict)]
    player = load("ProjectSettings.asset")
    out["player"] = {k: player.get(k) for k in (
        "companyName", "productName", "defaultScreenWidth", "defaultScreenHeight",
        "fullscreenMode", "resizableWindow", "runInBackground", "bundleVersion",
    ) if k in player}
    sym = player.get("scriptingDefineSymbols")
    if sym:
        out["player"]["scriptingDefineSymbols"] = sym
    time_m = load("TimeManager.asset")
    out["time"] = {k: time_m.get(k) for k in ("Fixed Timestep", "Maximum Allowed Timestep", "m_TimeScale") if k in time_m}
    phys = load("Physics2DSettings.asset")
    out["physics2d"] = {k: phys.get(k) for k in ("m_Gravity", "m_QueriesHitTriggers", "m_QueriesStartInColliders") if k in phys}
    lcm = phys.get("m_LayerCollisionMatrix")
    if lcm:
        out["physics2d"]["m_LayerCollisionMatrix"] = lcm
    qual = load("QualitySettings.asset")
    out["quality"] = []
    for q in qual.get("m_QualitySettings", []) or []:
        if isinstance(q, dict):
            out["quality"].append({k: q.get(k) for k in ("name", "vSyncCount", "antiAliasing") if k in q})
    inp = load("InputManager.asset")
    axes = []
    for a in inp.get("m_Axes", []) or []:
        if isinstance(a, dict):
            axes.append({k: a.get(k) for k in ("m_Name", "positiveButton", "negativeButton", "altPositiveButton", "altNegativeButton", "type")})
    out["input_axes"] = axes
    build = load("EditorBuildSettings.asset")
    out["build_scenes"] = [
        {"path": s.get("path"), "enabled": s.get("enabled"), "guid": s.get("guid")}
        for s in build.get("m_Scenes", []) or [] if isinstance(s, dict)
    ]
    return out


def asset_usage(path: Path, idx: GuidIndex) -> dict:
    """Clases de componente, scripts y prefabs que usa una escena/prefab."""
    docs = parse_unity_file(path)
    classes = collections.Counter(d.class_name for d in docs if not d.stripped)
    scripts = collections.Counter()
    prefabs = collections.Counter()
    for d in docs:
        if d.class_id == 114:
            s = d.data.get("m_Script") or {}
            p = idx.path(s.get("guid", "")) if isinstance(s, dict) else None
            scripts[Path(p).stem if p else f"?{s.get('guid', '')}"] += 1
        elif d.class_id == 1001:
            s = d.data.get("m_SourcePrefab") or {}
            p = idx.path(s.get("guid", "")) if isinstance(s, dict) else None
            prefabs[p or "?"] += 1
    return {"classes": dict(classes), "scripts": dict(scripts), "prefabs": dict(prefabs), "objects": len(docs)}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("unity_project")
    ap.add_argument("out_dir")
    args = ap.parse_args()

    root = find_unity_root(Path(args.unity_project))
    out = ensure_outside_source(root, Path(args.out_dir))
    out.mkdir(parents=True, exist_ok=True)
    assets = root / "Assets"

    print("Indexando GUIDs...", file=sys.stderr)
    idx = GuidIndex.build(root)
    idx.save(out / "guid_index.json")

    settings = project_settings(root)
    manifest = {}
    mp = root / "Packages" / "manifest.json"
    if mp.is_file():
        manifest = json.loads(mp.read_text(encoding="utf-8")).get("dependencies", {})
    packages = {k: v for k, v in manifest.items() if not k.startswith("com.unity.modules.")}

    files = [p for p in assets.rglob("*") if p.is_file() and p.suffix != ".meta"
             and not any(part in SKIP_DIRS for part in p.relative_to(root).parts)]
    by_ext = collections.defaultdict(lambda: [0, 0])
    for p in files:
        e = by_ext[p.suffix.lower() or "(sin)"]
        e[0] += 1
        e[1] += p.stat().st_size

    scripts = sorted(p for p in files if p.suffix == ".cs")
    sinfo = {p.relative_to(root).as_posix(): script_info(p) for p in scripts}

    scenes = sorted(p for p in files if p.suffix == ".unity")
    prefabs = sorted(p for p in files if p.suffix == ".prefab")
    usage = {}
    for p in scenes + prefabs:
        rel = p.relative_to(root).as_posix()
        try:
            usage[rel] = asset_usage(p, idx)
        except Exception as ex:  # noqa: BLE001
            usage[rel] = {"error": str(ex)}
    (out / "usage.json").write_text(json.dumps(usage, indent=1, ensure_ascii=False), encoding="utf-8")

    # Dónde se usa cada script (por nombre de clase = nombre de fichero)
    used_in = collections.defaultdict(list)
    for asset, u in usage.items():
        for s in u.get("scripts", {}):
            used_in[s].append(Path(asset).name)

    # Texturas: modos de sprite, PPU, filtro
    tex_stats = collections.Counter()
    ppu = collections.Counter()
    filters = collections.Counter()
    for p in files:
        if p.suffix.lower() in (".png", ".jpg", ".jpeg", ".psd", ".tga"):
            meta = Path(str(p) + ".meta")
            if not meta.is_file():
                continue
            ti = parse_meta(meta).get("TextureImporter", {}) or {}
            tex_stats[{0: "none", 1: "single", 2: "multiple", 3: "polygon"}.get(ti.get("spriteMode"), str(ti.get("spriteMode")))] += 1
            ppu[ti.get("spritePixelsToUnits")] += 1
            filters[{0: "Point", 1: "Bilinear", 2: "Trilinear"}.get((ti.get("textureSettings") or {}).get("filterMode"), "?")] += 1

    all_classes = collections.Counter()
    for u in usage.values():
        for c, n in u.get("classes", {}).items():
            all_classes[c] += n

    api_totals = collections.Counter(a for i in sinfo.values() for a in i["apis"])

    # ---------------- inventory.md ----------------
    L = []
    L.append(f"# Inventario Unity: {root.name}\n")
    L.append(f"- Versión: **{settings.get('version', '?')}**")
    pl = settings.get("player", {})
    if pl:
        L.append("- Player: " + ", ".join(f"{k}={v}" for k, v in pl.items()))
    rp = "URP" if any("render-pipelines.universal" in k for k in manifest) else ("HDRP" if any("high-definition" in k for k in manifest) else "Built-in")
    L.append(f"- Render pipeline: **{rp}**")
    L.append(f"- Ficheros en Assets (sin .meta): {len(files)}\n")

    L.append("## Paquetes (sin módulos)\n")
    for k, v in sorted(packages.items()):
        L.append(f"- `{k}` {v}")
    L.append("")

    L.append("## Escenas del build (orden)\n")
    for i, s in enumerate(settings.get("build_scenes", [])):
        L.append(f"{i}. {'' if s['enabled'] else '~~'}`{s['path']}`{'' if s['enabled'] else '~~ (desactivada)'}")
    in_build = {s["path"] for s in settings.get("build_scenes", [])}
    extra = [p.relative_to(root).as_posix() for p in scenes if p.relative_to(root).as_posix() not in in_build]
    if extra:
        L.append("\nEscenas fuera del build: " + ", ".join(f"`{e}`" for e in extra))
    L.append("")

    L.append("## Ficheros por extensión\n")
    L.append("| Ext | Nº | Tamaño |\n|---|---|---|")
    for e, (n, sz) in sorted(by_ext.items(), key=lambda kv: -kv[1][0]):
        L.append(f"| {e} | {n} | {human(sz)} |")
    L.append("")

    L.append("## Texturas\n")
    L.append(f"- Modo de sprite: {dict(tex_stats)}")
    L.append(f"- Pixels Per Unit: {dict(ppu)}")
    L.append(f"- Filtro: {dict(filters)}\n")

    L.append("## Clases de componente usadas (escenas + prefabs)\n")
    for c, n in all_classes.most_common():
        L.append(f"- {c}: {n}")
    L.append("")

    L.append("## APIs de Unity usadas por los scripts\n")
    for a, n in api_totals.most_common():
        L.append(f"- {a}: {n} scripts")
    L.append("")

    L.append("## Scripts\n")
    L.append("| Script | Líneas | Tipos (base) | Usado en | APIs |\n|---|---|---|---|---|")
    for rel, i in sorted(sinfo.items(), key=lambda kv: -kv[1]["lines"]):
        stem = Path(rel).stem
        types = ", ".join(f"{t['name']}" + (f" : {t['base']}" if t['base'] else "") for t in i["types"][:4])
        uses = ", ".join(sorted(set(used_in.get(stem, []))))[:120] or "—"
        L.append(f"| `{rel.replace('Assets/', '')}` | {i['lines']} | {types} | {uses} | {', '.join(i['apis'])} |")
    L.append(f"\nTotal: {len(sinfo)} scripts, {sum(i['lines'] for i in sinfo.values())} líneas.\n")

    L.append("## Escenas y prefabs\n")
    L.append("| Asset | Objetos | Scripts | Prefabs anidados |\n|---|---|---|---|")
    for rel, u in usage.items():
        if "error" in u:
            L.append(f"| `{rel}` | ERROR {u['error']} | | |")
            continue
        L.append(f"| `{rel.replace('Assets/', '')}` | {u['objects']} | {', '.join(sorted(u['scripts']))} | "
                 f"{', '.join(Path(p).name for p in u['prefabs'])} |")
    L.append("")

    L.append("## Ajustes del proyecto\n")
    L.append(f"- Tags: {settings.get('tags')}")
    L.append(f"- Capas: {settings.get('layers')}")
    L.append(f"- Sorting layers: {settings.get('sorting_layers')}")
    L.append(f"- Tiempo: {settings.get('time')}")
    L.append(f"- Física 2D: {settings.get('physics2d')}")
    L.append(f"- Calidad: {settings.get('quality')}")
    axes = settings.get("input_axes", [])
    if axes:
        L.append("- Ejes de Input: " + ", ".join(sorted({a['m_Name'] for a in axes if a.get('m_Name')})))
    L.append("")
    (out / "inventory.md").write_text("\n".join(L), encoding="utf-8")

    # ---------------- port-checklist.md ----------------
    C = ["# Checklist del port\n", "## Escenas\n"]
    for p in scenes:
        C.append(f"- [ ] `{p.relative_to(assets).as_posix()}`")
    C.append("\n## Prefabs\n")
    for p in prefabs:
        C.append(f"- [ ] `{p.relative_to(assets).as_posix()}`")
    C.append("\n## Scripts (de mayor a menor)\n")
    for rel, i in sorted(sinfo.items(), key=lambda kv: -kv[1]["lines"]):
        ed = " (editor: normalmente no se porta)" if "/Editor/" in rel else ""
        C.append(f"- [ ] `{rel.replace('Assets/', '')}` ({i['lines']} líneas){ed}")
    (out / "port-checklist.md").write_text("\n".join(C) + "\n", encoding="utf-8")

    print(f"OK -> {out}", file=sys.stderr)


if __name__ == "__main__":
    main()
