"""Vuelca una escena (.unity) o prefab (.prefab) de Unity como árbol legible.

Uso:
  python -I dump_asset.py <fichero.unity|.prefab> [--json] [--full] [--index guid_index.json] [-o salida]

- Jerarquía de GameObjects en orden, con capa, tag y activo/inactivo.
- Componentes sin el ruido de Unity (GI, lightmaps...), con referencias resueltas:
  'asset:Sprites/x.png' (otro fichero), '->Ruta/Objeto (Componente)' (mismo fichero).
- Instancias de prefab con sus overrides resueltos contra el prefab de origen.
- Tilemaps resumidos (usar export_tilemaps.py para las celdas).

Por defecto escribe en stdout; con -o, en un fichero (nunca dentro del proyecto Unity).
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from unity_yaml import (  # noqa: E402
    GuidIndex, UnityDoc, ensure_outside_source, find_unity_root, is_ref,
    load_or_build_index, parse_unity_file,
)

NOISE = {
    "m_ObjectHideFlags", "m_CorrespondingSourceObject", "m_PrefabInstance", "m_PrefabAsset",
    "m_GameObject", "serializedVersion", "m_EditorHideFlags", "m_EditorClassIdentifier",
    "m_Script", "m_CastShadows", "m_ReceiveShadows", "m_DynamicOccludee", "m_StaticShadowCaster",
    "m_MotionVectors", "m_LightProbeUsage", "m_ReflectionProbeUsage", "m_RayTracingMode",
    "m_RayTraceProcedural", "m_RayTracingAccelStructBuildFlagsOverride",
    "m_RayTracingAccelStructBuildFlags", "m_SmallMeshCulling", "m_ForceMeshLod",
    "m_MeshLodSelectionBias", "m_RenderingLayerMask", "m_RendererPriority", "m_StaticBatchInfo",
    "m_StaticBatchRoot", "m_ProbeAnchor", "m_LightProbeVolumeOverride", "m_ScaleInLightmap",
    "m_ReceiveGI", "m_PreserveUVs", "m_IgnoreNormalsForChartDetection", "m_ImportantGI",
    "m_StitchLightmapSeams", "m_SelectedEditorRenderState", "m_MinimumChartSize",
    "m_AutoUVMaxDistance", "m_AutoUVMaxAngle", "m_LightmapParameters", "m_GlobalIlluminationMeshLod",
    "m_SortingLayer", "m_IncludeLayers", "m_ExcludeLayers", "m_LayerOverridePriority",
    "m_ForceSendLayers", "m_ForceReceiveLayers", "m_ContactCaptureLayers", "m_CallbackLayers",
    "m_SpriteTilingProperty", "m_AutoTiling", "m_BlendShapeWeights", "m_WasSpriteAssigned",
    "m_AdaptiveModeThreshold", "m_SpriteTileMode", "m_ConstrainProportionsScale",
    "m_LocalEulerAnglesHint", "m_Children", "m_Father", "m_Component", "m_Icon",
    "m_NavMeshLayer", "m_StaticEditorFlags", "m_MaskInteraction", "m_SpriteSortPoint",
}
TILEMAP_BULK = {"m_Tiles", "m_TileAssetArray", "m_TileSpriteArray", "m_TileMatrixArray",
                "m_TileColorArray", "m_TileObjectToInstantiateArray", "m_AnimatedTiles"}
TRANSFORM_IDS = (4, 224)


def _int32(v: int) -> int:
    """Unity guarda los uniqueID de sorting layers a veces con signo y a veces sin él."""
    v &= 0xFFFFFFFF
    return v - (1 << 32) if v >= 1 << 31 else v


def quat_to_euler_z(q: dict) -> float:
    """Ángulo Z (grados) de un cuaternión de Unity; suficiente para 2D."""
    x, y, z, w = (q.get(k, 0) for k in ("x", "y", "z", "w"))
    return math.degrees(math.atan2(2 * (w * z + x * y), 1 - 2 * (y * y + z * z)))


def fmt_num(v):
    if isinstance(v, float):
        r = round(v, 4)
        return int(r) if r == int(r) else r
    return v


def vec(d: dict, keys="xyz"):
    vals = [fmt_num(d.get(k, 0)) for k in keys if k in d]
    if len(vals) == 3 and vals[2] == 0:
        vals = vals[:2]
    return vals


class AssetModel:
    """Índices de un fichero Unity parseado."""

    def __init__(self, path: Path, docs: list[UnityDoc]):
        self.path = path
        self.docs = docs
        self.by_id = {d.file_id: d for d in docs}
        self.go_components: dict[int, list[int]] = {}
        for d in docs:
            if d.class_id == 1 and not d.stripped:
                comps = [c.get("component", {}).get("fileID") for c in d.data.get("m_Component", []) or []
                         if isinstance(c, dict)]
                self.go_components[d.file_id] = [c for c in comps if c]

    def transform_of(self, go_id: int) -> UnityDoc | None:
        for cid in self.go_components.get(go_id, []):
            c = self.by_id.get(cid)
            if c and c.class_id in TRANSFORM_IDS:
                return c
        return None

    def go_name(self, go_id: int) -> str:
        d = self.by_id.get(go_id)
        return str(d.data.get("m_Name", "?")) if d else "?"

    def go_path(self, go_id: int) -> str:
        parts = []
        cur = go_id
        seen = set()
        while cur and cur not in seen:
            seen.add(cur)
            parts.append(self.go_name(cur))
            t = self.transform_of(cur)
            father = (t.data.get("m_Father") or {}).get("fileID") if t else 0
            ft = self.by_id.get(father) if father else None
            cur = (ft.data.get("m_GameObject") or {}).get("fileID") if ft and not ft.stripped else 0
        return "/".join(reversed(parts))

    def label(self, fid: int) -> str:
        """Etiqueta legible de un objeto local: 'Ruta/GO (Componente)'."""
        d = self.by_id.get(fid)
        if not d:
            return f"#{fid}"
        if d.class_id == 1:
            return self.go_path(fid) if not d.stripped else f"(prefab) #{fid}"
        if d.class_id == 1001:
            return f"(instancia de prefab #{fid})"
        go = (d.data.get("m_GameObject") or {}).get("fileID")
        comp = d.class_name if d.class_id != 114 else "MonoBehaviour"
        if d.stripped:
            return f"(objeto de prefab, {comp}) #{fid}"
        return f"{self.go_path(go)} ({comp})" if go else f"{comp} #{fid}"


class Dumper:
    def __init__(self, path: Path, idx: GuidIndex, full: bool):
        self.path = path
        self.root = find_unity_root(path)
        self.idx = idx
        self.full = full
        self.model = AssetModel(path, parse_unity_file(path))
        self._prefab_cache: dict[str, AssetModel] = {}
        self.layers, self.sorting = self._tag_manager()
        self.script_names: dict[int, str] = {}

    # --- ajustes de capas -------------------------------------------------
    def _tag_manager(self):
        p = self.root / "ProjectSettings" / "TagManager.asset"
        layers, sorting = {}, {}
        if p.is_file():
            d = parse_unity_file(p)[0].data
            layers = {i: n for i, n in enumerate(d.get("layers", []) or []) if n}
            for s in d.get("m_SortingLayers", []) or []:
                if isinstance(s, dict) and isinstance(s.get("uniqueID"), int):
                    sorting[_int32(s["uniqueID"])] = s.get("name")
        return layers, sorting

    def prefab_model(self, guid: str) -> AssetModel | None:
        rel = self.idx.path(guid)
        if not rel or not rel.endswith(".prefab"):
            return None
        if rel not in self._prefab_cache:
            try:
                self._prefab_cache[rel] = AssetModel(self.root / rel, parse_unity_file(self.root / rel))
            except Exception:  # noqa: BLE001
                return None
        return self._prefab_cache[rel]

    # --- referencias ------------------------------------------------------
    def ref(self, v):
        fid = v.get("fileID", 0)
        guid = v.get("guid")
        if not fid and not guid:
            return None
        if guid:
            p = self.idx.path(guid)
            if p is None:
                return f"asset:?{guid}"
            p = p[len("Assets/"):] if p.startswith("Assets/") else p
            main_ids = {2100000, 2800000, 4300000, 7400000, 9100000, 11400000, 11500000,
                        21300000, 4900000, 8300000, 12800000, 100100000, 2000000}
            return f"asset:{p}" + ("" if fid in main_ids else f"#{fid}")
        d = self.model.by_id.get(fid)
        if d is not None and d.stripped:
            return "->" + self.stripped_label(d)
        return "->" + self.model.label(fid)

    def stripped_label(self, d: UnityDoc) -> str:
        """Objeto 'stripped': parte de una instancia de prefab -> 'Instancia » Ruta/en/prefab (Comp)'."""
        pi_id = (d.data.get("m_PrefabInstance") or {}).get("fileID")
        src = d.data.get("m_CorrespondingSourceObject") or {}
        pi = self.model.by_id.get(pi_id)
        inst = "?"
        pm = None
        if pi:
            sp = pi.data.get("m_SourcePrefab") or {}
            pm = self.prefab_model(sp.get("guid", ""))
            inst = Path(self.idx.path(sp.get("guid", "")) or "?").stem
            for o in (pi.data.get("m_Modification", {}) or {}).get("m_Modifications", []) or []:
                if isinstance(o, dict) and o.get("propertyPath") == "m_Name":
                    inst = o.get("value")
                    break
        inner = pm.label(src.get("fileID")) if pm else f"#{src.get('fileID')}"
        return f"{inst} » {inner}"

    def clean(self, v, key=""):
        if is_ref(v):
            return self.ref(v)
        if isinstance(v, dict):
            if set(v) <= {"x", "y", "z", "w"} and v:
                return vec(v, "xyzw")
            if set(v) == {"r", "g", "b", "a"}:
                return [fmt_num(v[k]) for k in "rgba"]
            if set(v) == {"serializedVersion", "m_Bits"}:
                bits = v["m_Bits"]
                names = [self.layers.get(i, str(i)) for i in range(32) if bits >> i & 1]
                return {"mask": names} if bits != 0xFFFFFFFF else {"mask": "Everything"}
            return {k: self.clean(x, k) for k, x in v.items() if self.full or k not in NOISE}
        if isinstance(v, list):
            return [self.clean(x) for x in v]
        return fmt_num(v)

    # --- componentes ------------------------------------------------------
    def component(self, d: UnityDoc) -> dict:
        data = d.data
        name = d.class_name
        if d.class_id == 114:
            s = data.get("m_Script") or {}
            p = self.idx.path(s.get("guid", "")) if isinstance(s, dict) else None
            name = Path(p).stem if p else f"MonoBehaviour?{s.get('guid')}"
        out: dict = {"type": name}
        if d.class_id in TRANSFORM_IDS:
            pos = vec(data.get("m_LocalPosition", {}))
            rz = quat_to_euler_z(data.get("m_LocalRotation", {}))
            sc = vec(data.get("m_LocalScale", {}))
            if any(pos):
                out["pos"] = pos
            if abs(rz) > 1e-4:
                out["rot_z"] = fmt_num(rz)
            if sc not in ([1, 1], [1, 1, 1]):
                out["scale"] = sc
            if d.class_id == 224:
                for k in ("m_AnchorMin", "m_AnchorMax", "m_AnchoredPosition", "m_SizeDelta", "m_Pivot"):
                    if k in data:
                        out[k[2:]] = vec(data[k], "xy")
            return out
        if d.class_id == 1839735485 and not self.full:
            out["tiles"] = len(data.get("m_Tiles", []) or [])
            out["nota"] = "celdas: usar export_tilemaps.py"
            data = {k: v for k, v in data.items() if k not in TILEMAP_BULK}
        if "m_SortingLayerID" in data:
            sid = data["m_SortingLayerID"]
            out["sortingLayer"] = self.sorting.get(_int32(sid) if isinstance(sid, int) else sid, sid)
            data = {k: v for k, v in data.items() if k != "m_SortingLayerID"}
        if data.get("m_Enabled") == 0:
            out["DESACTIVADO"] = True
        for k, v in data.items():
            if k == "m_Enabled" or (not self.full and k in NOISE):
                continue
            if k == "m_Name" and d.class_id == 114 and not v and not self.full:
                continue
            # Un campo serializado que se llama como una clave propia del volcado ("type") la pisaría:
            # se escribe con "@" delante (EditorButton.type -> "@type")
            out["@" + k if k in ("type", "DESACTIVADO") else k] = self.clean(v, k)
        return out

    # --- jerarquía --------------------------------------------------------
    def build_tree(self) -> list[dict]:
        m = self.model
        children: dict[object, list[tuple[int, object]]] = {}
        child_index: dict[int, tuple[int, int]] = {}   # transform fid -> (padre transform fid, índice)
        for d in m.docs:
            if d.class_id in TRANSFORM_IDS and not d.stripped:
                for i, c in enumerate(d.data.get("m_Children", []) or []):
                    if isinstance(c, dict):
                        child_index[c.get("fileID")] = (d.file_id, i)

        def owner_of_transform(tfid):
            """Nodo (('go', id) o ('pi', id)) dueño de un transform local."""
            t = m.by_id.get(tfid)
            if not t:
                return None
            if t.stripped:
                pi = (t.data.get("m_PrefabInstance") or {}).get("fileID")
                return ("pi", pi) if pi else None
            go = (t.data.get("m_GameObject") or {}).get("fileID")
            # Un GO 'stripped' pertenece a una instancia
            god = m.by_id.get(go)
            if god and god.stripped:
                pi = (god.data.get("m_PrefabInstance") or {}).get("fileID")
                return ("pi", pi)
            return ("go", go)

        nodes = []
        for d in m.docs:
            if d.class_id == 1 and not d.stripped:
                t = m.transform_of(d.file_id)
                father = (t.data.get("m_Father") or {}).get("fileID", 0) if t else 0
                order = child_index.get(t.file_id, (0, 10**6))[1] if t else 10**6
                nodes.append((("go", d.file_id), father, order))
            elif d.class_id == 1001:
                mod = d.data.get("m_Modification", {}) or {}
                father = (mod.get("m_TransformParent") or {}).get("fileID", 0)
                order = 10**6
                for s in m.docs:   # su transform raíz 'stripped' puede estar en m_Children del padre
                    if s.stripped and s.class_id in TRANSFORM_IDS and \
                            (s.data.get("m_PrefabInstance") or {}).get("fileID") == d.file_id and s.file_id in child_index:
                        order = child_index[s.file_id][1]
                        break
                nodes.append((("pi", d.file_id), father, order))

        roots = []
        for key, father, order in nodes:
            parent = owner_of_transform(father) if father else None
            if parent is None:
                roots.append((order, key))
            else:
                children.setdefault(parent, []).append((order, key))

        # Orden de raíces: SceneRoots (Unity 6) si existe
        root_order = {}
        for d in m.docs:
            if d.class_id == 1660057539:
                for i, r in enumerate(d.data.get("m_Roots", []) or []):
                    o = owner_of_transform(r.get("fileID")) if isinstance(r, dict) else None
                    if o is None and isinstance(r, dict) and r.get("fileID") in m.by_id and \
                            m.by_id[r["fileID"]].class_id == 1001:
                        o = ("pi", r["fileID"])
                    if o:
                        root_order[o] = i
        roots.sort(key=lambda ok: (root_order.get(ok[1], 10**6), ok[0]))

        def render(key):
            kind, fid = key
            node = self.render_go(fid) if kind == "go" else self.render_pi(fid)
            kids = sorted(children.get(key, []), key=lambda x: x[0])
            if kids:
                node["children"] = [render(k) for _, k in kids]
            return node

        return [render(k) for _, k in roots]

    def render_go(self, fid: int) -> dict:
        m = self.model
        d = m.by_id[fid]
        node = {"name": d.data.get("m_Name", "?")}
        layer = d.data.get("m_Layer", 0)
        if layer:
            node["layer"] = f"{self.layers.get(layer, layer)}({layer})"
        tag = d.data.get("m_TagString", "Untagged")
        if tag != "Untagged":
            node["tag"] = tag
        if d.data.get("m_IsActive", 1) == 0:
            node["INACTIVO"] = True
        comps = []
        for cid in m.go_components.get(fid, []):
            c = m.by_id.get(cid)
            if c is None:
                comps.append({"type": f"?#{cid}"})
            elif c.stripped:
                comps.append({"type": c.class_name, "nota": "componente de prefab"})
            else:
                comps.append(self.component(c))
        node["components"] = comps
        return node

    def render_pi(self, fid: int) -> dict:
        d = self.model.by_id[fid]
        src = d.data.get("m_SourcePrefab") or {}
        guid = src.get("guid", "")
        rel = self.idx.path(guid) or f"?{guid}"
        pm = self.prefab_model(guid)
        mod = d.data.get("m_Modification", {}) or {}
        name = None
        overrides = []
        for o in mod.get("m_Modifications", []) or []:
            if not isinstance(o, dict):
                continue
            tgt = o.get("target") or {}
            path = o.get("propertyPath", "")
            if path == "m_Name":
                name = o.get("value")
            tlabel = pm.label(tgt.get("fileID")) if pm else f"#{tgt.get('fileID')}"
            val = o.get("value")
            oref = o.get("objectReference") or {}
            if oref.get("fileID") or oref.get("guid"):
                val = self.ref(oref)
            overrides.append(f"{tlabel} :: {path} = {json.dumps(fmt_num(val), ensure_ascii=False)}")
        node = {"name": name or (Path(rel).stem if rel else "?"),
                "prefab": rel[len('Assets/'):] if rel.startswith("Assets/") else rel}
        if overrides:
            node["overrides"] = overrides
        for k, label in (("m_RemovedComponents", "componentes_quitados"), ("m_RemovedGameObjects", "objetos_quitados"),
                         ("m_AddedGameObjects", "objetos_añadidos"), ("m_AddedComponents", "componentes_añadidos")):
            v = mod.get(k) or d.data.get(k)
            if v:
                node[label] = self.clean(v)
        return node


def render_text(nodes: list[dict], indent=0, out=None, full=False) -> list[str]:
    out = [] if out is None else out
    pad = "  " * indent
    for n in nodes:
        head = f"{pad}- {n['name']}"
        if "prefab" in n:
            head += f"  [PREFAB {n['prefab']}]"
        for k in ("layer", "tag"):
            if k in n:
                head += f"  {k}={n[k]}"
        if n.get("INACTIVO"):
            head += "  (INACTIVO)"
        out.append(head)
        for c in n.get("components", []):
            t = c.get("type")
            rest = {k: v for k, v in c.items() if k != "type"}
            s = json.dumps(rest, ensure_ascii=False, separators=(", ", ": "))
            if not full and len(s) > 600:
                s = s[:600] + " …"
            out.append(f"{pad}    · {t}{'' if not rest else ' ' + s}")
        for o in n.get("overrides", []):
            out.append(f"{pad}    ~ {o if full or len(o) < 300 else o[:300] + ' …'}")
        for k in ("componentes_quitados", "objetos_quitados", "objetos_añadidos", "componentes_añadidos"):
            if k in n:
                out.append(f"{pad}    {k}: {json.dumps(n[k], ensure_ascii=False)}")
        if n.get("children"):
            render_text(n["children"], indent + 1, out, full)
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("asset")
    ap.add_argument("--json", action="store_true", help="salida JSON en vez de texto")
    ap.add_argument("--full", action="store_true", help="no filtrar campos ni recortar")
    ap.add_argument("--index", help="guid_index.json de inventory.py (más rápido)")
    ap.add_argument("-o", "--out", help="fichero de salida")
    args = ap.parse_args()

    path = Path(args.asset).resolve()
    root = find_unity_root(path)
    idx = load_or_build_index(root, Path(args.index) if args.index else None)
    dumper = Dumper(path, idx, args.full)
    tree = dumper.build_tree()
    if args.json:
        text = json.dumps(tree, indent=1, ensure_ascii=False)
    else:
        text = f"# {path.relative_to(root).as_posix()}\n" + "\n".join(render_text(tree, full=args.full)) + "\n"
    if args.out:
        out = ensure_outside_source(root, Path(args.out))
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(text, encoding="utf-8")
        print(f"OK -> {out}", file=sys.stderr)
    else:
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stdout.write(text)


if __name__ == "__main__":
    main()
