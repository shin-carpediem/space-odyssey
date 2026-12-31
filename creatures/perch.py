"""土地の姿 (life/haunts.gd) の、体に付くものの居場所を選ぶ。体の glb の表面から、互いに離れた点を選んで creatures/perch.json に書く。
点は [x, y, z, 法線 x, y, z, 骨の番号, 泥の板なら剝がれる順番 (ほかは -1)]。どこまで取っても体じゅうに散らばる順に並ぶ
使い方: uv run --with numpy python creatures/perch.py"""
import json, struct, pathlib, numpy as np
HERE = pathlib.Path(__file__).parent; BODIES = {"lode": 260, "loam": 220, "titan": 200, "dusk": 120, "nova": 140, "abyss": 120}; BARE = {"loam": ["head"], "lode": ["seg00", "seg01", *(f"jaw{i}" for i in range(10))], "titan": ["head", "neck"]}   # 頭には何も付けない。ツノに見えるので
KIND = {5120: "i1", 5121: "u1", 5122: "i2", 5123: "u2", 5125: "u4", 5126: "f4"}; WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
out = {}
for body, count in BODIES.items():
    raw = (HERE / f"{body}.glb").read_bytes(); n = struct.unpack("<I", raw[12:16])[0]; j = json.loads(raw[20:20 + n]); blob = raw[28 + n:]
    def read(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; w = WIDE[a["type"]]; t = np.dtype(KIND[a["componentType"]]); step = v.get("byteStride", t.itemsize * w); at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        q = np.stack([np.frombuffer(blob, t, w, at + k * step) for k in range(a["count"])]) if step != t.itemsize * w else np.frombuffer(blob, t, a["count"] * w, at).reshape(-1, w)
        return q / np.iinfo(t).max if a.get("normalized") else q
    p = j["meshes"][0]["primitives"][0]["attributes"]; at, normal, colour, joint, weight = (read(p[q]) for q in ("POSITION", "NORMAL", "COLOR_0", "JOINTS_0", "WEIGHTS_0"))
    bone = joint[np.arange(len(at)), weight.argmax(1)]; names = [j["nodes"][q]["name"] for q in j["skins"][0]["joints"]]; ok = ~np.isin(bone, [names.index(b) for b in BARE.get(body, [])]) & (weight.max(1) > .6) & (colour[:, 2] < .55) & ((colour[:, 0] > .5) | (body != "loam")) & ((at[:, 2] > -.9) | (body != "loam"))   # 泥甲獣は、目の上と、その前の板にも付けない
    ids = np.flatnonzero(ok); pick = [ids[at[ids, 1].argmax()]]; far = np.full(len(ids), 9e9)
    while len(pick) < min(count, len(ids)): far = np.minimum(far, np.linalg.norm(at[ids] - at[pick[-1]], axis=1)); pick.append(ids[far.argmax()])
    out[body] = [[round(float(x), 3) for x in (*at[i], *normal[i])] + [int(bone[i]), round(float(colour[i, 1]), 2) if body == "loam" and colour[i, 0] > .5 else -1] for i in pick]; print(body, len(pick), np.round(far.max(), 3))
(HERE / "perch.json").write_text(json.dumps(out, separators=(",", ":")))
