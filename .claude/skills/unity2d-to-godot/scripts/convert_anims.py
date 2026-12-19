"""Convierte AnimationClips (.anim) y AnimatorControllers (.controller) de Unity a Godot 4.

Uso:
  python -I convert_anims.py <proyecto_unity> <proyecto_godot> [--dest assets] [--ppu 16]
         [--renderer-path .] [--only Animations/Walking.anim ...] [--report informe.md]

Por cada .anim genera <proyecto_godot>/<dest>/<ruta>/<Nombre>.tres (Animation) con:
  - cambio de sprite      -> pista de valor ':texture' (discreta)
  - posición/escala/giro  -> ':position' / ':scale' / ':rotation' (px, eje Y invertido)
  - color/alpha           -> ':modulate'
  - m_IsActive/m_Enabled  -> ':visible'
  - eventos               -> pista de métodos (mismo nombre de función)
  - Light2D.m_Intensity   -> ':energy'
Las curvas no lineales se hornean a la frecuencia de muestreo del clip con interpolación lineal,
así la forma coincide con la curva Hermite de Unity.

Por cada .controller genera <Nombre>_lib.tres (AnimationLibrary con sus clips) y añade al informe
la máquina de estados (parámetros, estados, transiciones) para portarla a código o AnimationTree.

Convención de nodos: el AnimationPlayer es hijo del nodo equivalente al GameObject con Animator
(root_node = ".."); las rutas de Unity se mantienen ("" = ese nodo). Si el sprite vive en un
hijo (p.ej. "Sprite2D"), pasa --renderer-path Sprite2D.
"""
from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from unity_yaml import (  # noqa: E402
    GuidIndex, ensure_outside_source, find_unity_root, is_ref, parse_unity_file,
    sprite_res_path, unity_to_res,
)

INF = float("inf")


def num(v) -> float:
    if isinstance(v, (int, float)):
        return float(v)
    try:
        return float(v)
    except (TypeError, ValueError):
        return 0.0


# ---------------------------------------------------------------------------
# Curvas Hermite de Unity
# ---------------------------------------------------------------------------

class Curve1D:
    def __init__(self, keys: list[tuple[float, float, float, float]]):
        # (time, value, inSlope, outSlope)
        self.keys = sorted(keys, key=lambda k: k[0])

    def eval(self, t: float) -> float:
        k = self.keys
        if not k:
            return 0.0
        if t <= k[0][0]:
            return k[0][1]
        if t >= k[-1][0]:
            return k[-1][1]
        for a, b in zip(k, k[1:]):
            if a[0] <= t <= b[0]:
                dt = b[0] - a[0]
                if dt <= 0:
                    return b[1]
                if math.isinf(a[3]) or math.isinf(b[2]):
                    return a[1]
                s = (t - a[0]) / dt
                h00 = 2 * s**3 - 3 * s**2 + 1
                h10 = s**3 - 2 * s**2 + s
                h01 = -2 * s**3 + 3 * s**2
                h11 = s**3 - s**2
                return h00 * a[1] + h10 * dt * a[3] + h01 * b[1] + h11 * dt * b[2]
        return k[-1][1]

    def kind(self) -> str:
        """'step', 'linear' o 'curve'."""
        k = self.keys
        if len(k) < 2:
            return "linear"
        steps = linear = True
        for a, b in zip(k, k[1:]):
            dt = b[0] - a[0]
            stepped = math.isinf(a[3]) or math.isinf(b[2])
            steps &= stepped
            if not stepped and dt > 0:
                slope = (b[1] - a[1]) / dt
                tol = 1e-3 * max(1.0, abs(slope))
                linear &= abs(a[3] - slope) < tol and abs(b[2] - slope) < tol
            elif not stepped:
                linear = False
        if steps:
            return "step"
        return "linear" if linear else "curve"


def curve_from_keys(raw_keys: list, comp: str | None) -> Curve1D:
    keys = []
    for k in raw_keys or []:
        if not isinstance(k, dict):
            continue
        def g(name):
            v = k.get(name)
            return num(v.get(comp) if comp and isinstance(v, dict) else v)
        keys.append((num(k.get("time")), g("value"), g("inSlope"), g("outSlope")))
    return Curve1D(keys)


def sample_times(curves: list[Curve1D], rate: float, length: float) -> tuple[list[float], str]:
    """Tiempos de muestreo y modo de interpolación Godot para un grupo de curvas."""
    kinds = {c.kind() for c in curves}
    key_times = sorted({k[0] for c in curves for k in c.keys})
    if kinds <= {"step"}:
        return key_times, "nearest"
    if kinds <= {"linear", "step"} and "step" not in kinds:
        return key_times, "linear"
    # Hornear
    rate = min(max(rate, 10.0), 60.0)
    end = max(key_times[-1] if key_times else 0.0, 0.0)
    n = max(1, int(round(end * rate)))
    times = sorted({round(i / rate, 6) for i in range(n + 1)} | {round(t, 6) for t in key_times})
    dedup: list[float] = []
    for t in times:
        if t <= end + 1e-6 and (not dedup or t - dedup[-1] > 1e-4):
            dedup.append(t)
    return dedup, "linear"


# ---------------------------------------------------------------------------
# Escritura .tres
# ---------------------------------------------------------------------------

def gfloat(v: float) -> str:
    if math.isinf(v):
        return "1e+30" if v > 0 else "-1e+30"
    r = round(v, 6)
    return str(int(r)) if r == int(r) else repr(r)


class TresWriter:
    def __init__(self, type_name: str):
        self.type_name = type_name
        self.ext: dict[str, str] = {}      # path -> id
        self.ext_types: dict[str, str] = {}
        self.body: list[str] = []

    def ext_res(self, path: str, type_name: str) -> str:
        if path not in self.ext:
            self.ext[path] = f"{len(self.ext) + 1}_r"
            self.ext_types[path] = type_name
        return f'ExtResource("{self.ext[path]}")'

    def text(self) -> str:
        out = [f'[gd_resource type="{self.type_name}" load_steps={len(self.ext) + 1} format=3]', ""]
        for p, i in self.ext.items():
            out.append(f'[ext_resource type="{self.ext_types[p]}" path="{p}" id="{i}"]')
        if self.ext:
            out.append("")
        out.append("[resource]")
        out += self.body
        return "\n".join(out) + "\n"


# ---------------------------------------------------------------------------
# Mapeo de propiedades Unity -> Godot
# ---------------------------------------------------------------------------

RENDERER_CLASSES = {212, 23, 102, 483693784}   # SpriteRenderer, MeshRenderer(TextMesh), TilemapRenderer


class AnimConverter:
    def __init__(self, root: Path, idx: GuidIndex, res_prefix: str, ppu: float, renderer_path: str):
        self.root = root
        self.idx = idx
        self.res_prefix = res_prefix
        self.ppu = ppu
        self.renderer_path = renderer_path
        self.notes: list[str] = []

    def node_path(self, unity_path: str, class_id: int) -> str:
        p = unity_path or "."
        if class_id in RENDERER_CLASSES and self.renderer_path not in ("", "."):
            p = self.renderer_path if p == "." else f"{p}/{self.renderer_path}"
        return p

    def script_name(self, script) -> str:
        if is_ref(script) and script.get("guid"):
            p = self.idx.path(script["guid"])
            return Path(p).stem if p else "?"
        return ""

    def float_binding(self, attr: str, class_id: int, script) -> tuple[str, callable, str] | None:
        """(propiedad godot, transformación, tipo) o None si no se sabe mapear."""
        ppu = self.ppu
        table = {
            "m_LocalPosition.x": ("position:x", lambda v: v * ppu, "float"),
            "m_LocalPosition.y": ("position:y", lambda v: -v * ppu, "float"),
            "m_LocalScale.x": ("scale:x", lambda v: v, "float"),
            "m_LocalScale.y": ("scale:y", lambda v: v, "float"),
            "localEulerAnglesRaw.z": ("rotation", lambda v: -math.radians(v), "float"),
            "localEulerAngles.z": ("rotation", lambda v: -math.radians(v), "float"),
            "m_AnchoredPosition.x": ("position:x", lambda v: v, "float"),
            "m_AnchoredPosition.y": ("position:y", lambda v: -v, "float"),
            "m_Color.r": ("modulate:r", lambda v: v, "float"),
            "m_Color.g": ("modulate:g", lambda v: v, "float"),
            "m_Color.b": ("modulate:b", lambda v: v, "float"),
            "m_Color.a": ("modulate:a", lambda v: v, "float"),
            "m_IsActive": ("visible", lambda v: v > 0.5, "bool"),
            "m_SortingOrder": ("z_index", lambda v: int(round(v)), "int"),
            "m_FlipX": ("flip_h", lambda v: v > 0.5, "bool"),
            "m_FlipY": ("flip_v", lambda v: v > 0.5, "bool"),
        }
        if attr in table:
            return table[attr]
        if attr == "m_Enabled" and class_id in RENDERER_CLASSES | {114}:
            return ("visible", lambda v: v > 0.5, "bool")
        if class_id == 114:
            sname = self.script_name(script)
            if sname == "Light2D" and attr == "m_Intensity":
                return ("energy", lambda v: v, "float")
            if sname == "Light2D" and attr.startswith("m_Color."):
                return ("color:" + attr[-1], lambda v: v, "float")
            return (attr, lambda v: v, "float")   # campo de script: se conserva el nombre
        return None

    # ------------------------------------------------------------------
    def convert_clip(self, anim_path: Path) -> tuple[str, dict]:
        doc = next(d for d in parse_unity_file(anim_path) if d.class_id == 74)
        a = doc.data
        name = str(a.get("m_Name", anim_path.stem))
        settings = a.get("m_AnimationClipSettings", {}) or {}
        start = num(settings.get("m_StartTime", 0))
        stop = num(settings.get("m_StopTime", 0))
        length = max(stop - start, 0.0001)
        loop = int(settings.get("m_LoopTime", 0)) == 1
        rate = num(a.get("m_SampleRate", 60)) or 60
        w = TresWriter("Animation")
        tracks: list[list[str]] = []
        info = {"name": name, "length": round(length, 4), "loop": loop, "tracks": [], "unmapped": [], "events": []}

        def add_value_track(path: str, prop: str, times, values, interp: str, discrete: bool):
            vals = ", ".join(values)
            tracks.append([
                'type = "value"', "imported = false", "enabled = true",
                f'path = NodePath("{path}:{prop}")',
                f"interp = {dict(nearest=0, linear=1, cubic=2)[interp]}",
                "loop_wrap = true",
                "keys = {\n"
                f'"times": PackedFloat32Array({", ".join(gfloat(t) for t in times)}),\n'
                f'"transitions": PackedFloat32Array({", ".join("1" for _ in times)}),\n'
                f'"update": {1 if discrete else 0},\n'
                f'"values": [{vals}]\n'
                "}",
            ])
            info["tracks"].append(f"{path}:{prop} ({len(times)} claves, {interp})")

        # --- sprites (PPtr)
        for c in a.get("m_PPtrCurves", []) or []:
            attr = c.get("attribute")
            cid = int(c.get("classID", 0) or 0)
            if attr != "m_Sprite":
                info["unmapped"].append(f"PPtr {c.get('path')!r}.{attr} (classID {cid})")
                continue
            times, vals = [], []
            for k in c.get("curve", []) or []:
                ref = k.get("value") or {}
                res = sprite_res_path(self.root, self.idx, ref, self.res_prefix)
                times.append(num(k.get("time")) - start)
                vals.append(w.ext_res(res, "Texture2D") if res else "null")
            add_value_track(self.node_path(c.get("path", ""), 212 if cid != 114 else 114), "texture",
                            times, vals, "nearest", True)

        # --- vectores de transform
        def vector_curves(key, prop, conv, comps):
            for c in a.get(key, []) or []:
                curve = c.get("curve", {}) or {}
                raw = curve.get("m_Curve", []) or []
                cs = [curve_from_keys(raw, comp) for comp in comps]
                times, interp = sample_times(cs, rate, length)
                values = [conv(*[cc.eval(t) for cc in cs]) for t in times]
                add_value_track(self.node_path(c.get("path", ""), 4), prop,
                                [t - start for t in times], values, interp, False)

        ppu = self.ppu
        vector_curves("m_PositionCurves", "position",
                      lambda x, y: f"Vector2({gfloat(x * ppu)}, {gfloat(-y * ppu)})", "xy")
        vector_curves("m_ScaleCurves", "scale", lambda x, y: f"Vector2({gfloat(x)}, {gfloat(y)})", "xy")
        vector_curves("m_EulerCurves", "rotation", lambda z: gfloat(-math.radians(z)), "z")
        if a.get("m_RotationCurves"):
            info["unmapped"].append("m_RotationCurves (cuaterniones): convertir a mano a ':rotation'")

        # --- curvas float
        for c in a.get("m_FloatCurves", []) or []:
            attr = str(c.get("attribute", ""))
            cid = int(c.get("classID", 0) or 0)
            b = self.float_binding(attr, cid, c.get("script"))
            path = self.node_path(c.get("path", ""), cid)
            raw = (c.get("curve", {}) or {}).get("m_Curve", []) or []
            if b is None:
                info["unmapped"].append(f"Float {c.get('path')!r}.{attr} (classID {cid})")
                continue
            prop, conv, typ = b
            cv = curve_from_keys(raw, None)
            if typ in ("bool", "int"):
                times = [k[0] for k in cv.keys]
                values = [conv(k[1]) for k in cv.keys]
                values = [("true" if v else "false") if typ == "bool" else str(v) for v in values]
                add_value_track(path, prop, [t - start for t in times], values, "nearest", True)
            else:
                times, interp = sample_times([cv], rate, length)
                add_value_track(path, prop, [t - start for t in times],
                                [gfloat(conv(cv.eval(t))) for t in times], interp, False)
            if cid == 114 and prop == attr:
                info["unmapped"].append(f"Float {c.get('path')!r}.{attr} -> se dejó como '{attr}' (campo de script {self.script_name(c.get('script'))})")

        # --- eventos
        evs = [e for e in a.get("m_Events", []) or [] if isinstance(e, dict)]
        if evs:
            times, vals = [], []
            for e in evs:
                fn = e.get("functionName", "")
                args = "[]"
                if e.get("data"):
                    args = f'["{e.get("data")}"]'
                elif num(e.get("floatParameter")) != 0:
                    args = f"[{gfloat(num(e.get('floatParameter')))}]"
                elif int(num(e.get("intParameter"))) != 0:
                    args = f"[{int(num(e.get('intParameter')))}]"
                obj = e.get("objectReferenceParameter") or {}
                if obj.get("fileID") or obj.get("guid"):
                    info["unmapped"].append(f"Evento {fn}: objectReferenceParameter no convertido")
                times.append(num(e.get("time")) - start)
                vals.append('{\n"args": ' + args + ',\n"method": &"' + fn + '"\n}')
                info["events"].append(f"{gfloat(num(e.get('time')))}s {fn}{args if args != '[]' else '()'}")
            tracks.append([
                'type = "method"', "imported = false", "enabled = true", 'path = NodePath(".")',
                "interp = 1", "loop_wrap = true",
                "keys = {\n"
                f'"times": PackedFloat32Array({", ".join(gfloat(t) for t in times)}),\n'
                f'"transitions": PackedFloat32Array({", ".join("1" for _ in times)}),\n'
                f'"values": [{", ".join(vals)}]\n'
                "}",
            ])

        w.body.append(f'resource_name = "{name}"')
        w.body.append(f"length = {gfloat(length)}")
        if loop:
            w.body.append("loop_mode = 1")
        w.body.append(f"step = {gfloat(1.0 / rate)}")
        for i, t in enumerate(tracks):
            for line in t:
                w.body.append(f"tracks/{i}/{line}")
        return w.text(), info

    # ------------------------------------------------------------------
    def convert_controller(self, ctrl_path: Path, anim_res: dict[str, str]) -> tuple[str, list[str]]:
        docs = parse_unity_file(ctrl_path)
        by_id = {d.file_id: d for d in docs}
        ctrl = next((d for d in docs if d.class_id == 91), None)
        name = str(ctrl.data.get("m_Name", ctrl_path.stem)) if ctrl else ctrl_path.stem
        md = [f"### {ctrl_path.relative_to(self.root).as_posix()}", ""]
        ptypes = {1: "float", 3: "int", 4: "bool", 9: "trigger"}
        cmode = {1: "es true", 2: "es false", 3: ">", 4: "<", 6: "==", 7: "!="}
        if ctrl:
            params = ctrl.data.get("m_AnimatorParameters", []) or []
            if params:
                md.append("Parámetros: " + ", ".join(
                    f"`{p.get('m_Name')}` ({ptypes.get(p.get('m_Type'), p.get('m_Type'))})" for p in params))
        w = TresWriter("AnimationLibrary")
        entries = []

        def state_name(fid):
            d = by_id.get(fid)
            return str(d.data.get("m_Name")) if d else "?"

        def cond_text(conds):
            parts = []
            for c in conds or []:
                if not isinstance(c, dict):
                    continue
                m = int(c.get("m_ConditionMode", 0))
                ev = c.get("m_ConditionEvent")
                parts.append(f"{ev} {cmode.get(m, m)}" + (f" {gfloat(num(c.get('m_EventTreshold')))}" if m in (3, 4, 6, 7) else ""))
            return " y ".join(parts) or "sin condición"

        def trans_text(t: dict, src: str) -> str:
            dst = (t.get("m_DstState") or {}).get("fileID")
            target = state_name(dst) if dst else ("Exit" if t.get("m_IsExit") else "?")
            extra = []
            if int(t.get("m_HasExitTime", 0)):
                extra.append(f"exitTime={gfloat(num(t.get('m_ExitTime')))}")
            dur = num(t.get("m_TransitionDuration", 0))
            if dur:
                extra.append(f"fundido={gfloat(dur)}{'s' if int(t.get('m_HasFixedDuration', 0)) else ' (normalizado)'}")
            return f"  - {src} → **{target}** si {cond_text(t.get('m_Conditions'))}" + (f" ({', '.join(extra)})" if extra else "")

        for sm in (d for d in docs if d.class_id == 1107):
            default = state_name((sm.data.get("m_DefaultState") or {}).get("fileID"))
            md.append(f"\nCapa/máquina `{sm.data.get('m_Name')}` — estado inicial: **{default}**\n")
            for cs in sm.data.get("m_ChildStates", []) or []:
                sid = (cs.get("m_State") or {}).get("fileID")
                st = by_id.get(sid)
                if not st:
                    continue
                sname = str(st.data.get("m_Name"))
                motion = st.data.get("m_Motion") or {}
                mrel = self.idx.path(motion.get("guid", "")) if motion.get("guid") else None
                speed = num(st.data.get("m_Speed", 1))
                mot = Path(mrel).stem if mrel else ("BlendTree (convertir a mano)" if motion.get("fileID") else "—")
                md.append(f"- Estado **{sname}**: clip `{mot}`" + (f", velocidad {gfloat(speed)}" if speed != 1 else ""))
                if mrel and mrel in anim_res:
                    entries.append((Path(mrel).stem, w.ext_res(anim_res[mrel], "Animation")))
                for tr in st.data.get("m_Transitions", []) or []:
                    t = by_id.get((tr or {}).get("fileID"))
                    if t:
                        md.append(trans_text(t.data, sname))
            for tr in sm.data.get("m_AnyStateTransitions", []) or []:
                t = by_id.get((tr or {}).get("fileID"))
                if t:
                    md.append(trans_text(t.data, "AnyState"))
            for tr in sm.data.get("m_EntryTransitions", []) or []:
                t = by_id.get((tr or {}).get("fileID"))
                if t:
                    md.append(trans_text(t.data, "Entry"))
        seen = set()
        lines = []
        for n, ref in entries:
            if n in seen:
                continue
            seen.add(n)
            lines.append(f'&"{n}": {ref}')
        w.body.append("_data = {\n" + ",\n".join(lines) + "\n}")
        return w.text(), md


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("unity_project")
    ap.add_argument("godot_project")
    ap.add_argument("--dest", default="assets", help="carpeta dentro del proyecto Godot (misma que copy_assets.py)")
    ap.add_argument("--ppu", type=float, default=16, help="píxeles por unidad del mundo (posiciones)")
    ap.add_argument("--renderer-path", default=".", help="ruta al Sprite2D relativa al nodo del Animator")
    ap.add_argument("--index", help="guid_index.json")
    ap.add_argument("--only", nargs="*", help="rutas relativas a Assets/ a convertir")
    ap.add_argument("--report", help="informe Markdown (fuera del proyecto Unity)")
    args = ap.parse_args()

    root = find_unity_root(Path(args.unity_project))
    godot = ensure_outside_source(root, Path(args.godot_project))
    if not (godot / "project.godot").is_file():
        sys.exit(f"No es un proyecto Godot: {godot}")
    res_prefix = "res://" + args.dest.strip("/")
    idx = GuidIndex.load(root, Path(args.index)) if args.index else GuidIndex.build(root)
    conv = AnimConverter(root, idx, res_prefix, args.ppu, args.renderer_path)

    assets = root / "Assets"
    if args.only:
        files = [assets / p for p in args.only]
    else:
        files = sorted(p for p in assets.rglob("*") if p.suffix in (".anim", ".controller"))
    anims = [p for p in files if p.suffix == ".anim"]
    ctrls = [p for p in files if p.suffix == ".controller"]

    report = ["# Conversión de animaciones", ""]
    anim_res: dict[str, str] = {}
    for p in anims:
        rel = p.relative_to(root).as_posix()
        try:
            text, info = conv.convert_clip(p)
        except Exception as ex:  # noqa: BLE001
            report.append(f"- ERROR `{rel}`: {ex}")
            continue
        res = unity_to_res(rel, res_prefix)[:-len(".anim")] + ".tres"
        out = ensure_outside_source(root, godot / res[len("res://"):])
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(text, encoding="utf-8")
        anim_res[rel] = res
        report.append(f"## {info['name']}  →  `{res}`")
        report.append(f"- duración {info['length']}s, {'bucle' if info['loop'] else 'una vez'}")
        for t in info["tracks"]:
            report.append(f"- pista {t}")
        for e in info["events"]:
            report.append(f"- evento {e}")
        for u in info["unmapped"]:
            report.append(f"- ⚠ {u}")
        report.append("")

    if ctrls:
        # Asegura que conocemos el .tres de todos los clips aunque se usara --only
        for p in assets.rglob("*.anim"):
            rel = p.relative_to(root).as_posix()
            anim_res.setdefault(rel, unity_to_res(rel, res_prefix)[:-len(".anim")] + ".tres")
        report.append("# Máquinas de estados (AnimatorController)\n")
        for p in ctrls:
            rel = p.relative_to(root).as_posix()
            try:
                text, md = conv.convert_controller(p, anim_res)
            except Exception as ex:  # noqa: BLE001
                report.append(f"- ERROR `{rel}`: {ex}")
                continue
            res = unity_to_res(rel, res_prefix)[:-len(".controller")] + "_lib.tres"
            out = ensure_outside_source(root, godot / res[len("res://"):])
            out.parent.mkdir(parents=True, exist_ok=True)
            out.write_text(text, encoding="utf-8")
            report += md
            report.append(f"\nAnimationLibrary: `{res}`\n")

    text = "\n".join(report) + "\n"
    if args.report:
        rp = ensure_outside_source(root, Path(args.report))
        rp.parent.mkdir(parents=True, exist_ok=True)
        rp.write_text(text, encoding="utf-8")
        print(f"Informe -> {rp}", file=sys.stderr)
    else:
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stdout.write(text)
    print(f"{len(anim_res) if not args.only else len(anims)} clips, {len(ctrls)} controllers -> {godot / args.dest}", file=sys.stderr)


if __name__ == "__main__":
    main()
