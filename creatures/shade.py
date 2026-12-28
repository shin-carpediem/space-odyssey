"""Blender で体の表面を仕上げる。make.py から呼ばれる:  blender -b --python-exit-code 1 -P shade.py -- 入力.npz 出力.npz 荒さ
入力は v(頂点) f(三角形)。荒さ > 0 なら岩の欠けた面のような凹凸を彫り込み、そのうえで光の届きにくさ(くぼみ・脇・重なりの陰)を頂点ごとに焼く。
lamps(光の点と強さ) が一つでもあれば、体の奥に置いた灯りとして、岩肌に落ちる光と影も焼く。
出力は v(彫ったあとの頂点) n(法線) shade(0 開けている 〜 1 奥まっている) lit(灯りの当たる強さ)。頂点の数と順は変えない。"""
import sys
import bpy, numpy as np

src, dst, rough = sys.argv[sys.argv.index("--") + 1:]; rough = float(rough)
d = np.load(src); v, f = d["v"], d["f"]
bpy.ops.wm.read_factory_settings(use_empty=True)
me = bpy.data.meshes.new("body"); me.from_pydata(v.tolist(), [], f.tolist()); me.update()
ob = bpy.data.objects.new("body", me); bpy.context.scene.collection.objects.link(ob)
bpy.context.view_layer.objects.active = ob; ob.select_set(True)
if rough > 0:   # 大きな欠けと細かなざらつきを重ねる
    for size, k in ((.33, 1.0), (.09, .35)):
        t = bpy.data.textures.new("chip", "VORONOI"); t.noise_scale = size; t.distance_metric = "DISTANCE"
        m = ob.modifiers.new("chip", "DISPLACE"); m.texture = t; m.texture_coords = "LOCAL"; m.strength = -rough * k; m.mid_level = 0
        bpy.ops.object.modifier_apply(modifier=m.name)
me = ob.data; me.polygons.foreach_set("use_smooth", [True] * len(me.polygons)); me.update()
ob.data.materials.append(bpy.data.materials.new("m"))
col = me.color_attributes.new("shade", "FLOAT_COLOR", "POINT"); me.color_attributes.active_color = col
sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 96; sc.cycles.device = "CPU"
sc.world = bpy.data.worlds.new("w"); sc.world.light_settings.distance = float(np.ptp(v[:, 1])) * .35   # 体の大きさに合わせて、近くの陰だけを拾う
bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
n = len(me.vertices); out = np.empty(n * 3, "f4"); nor = np.empty(n * 3, "f4"); ao = np.empty(n * 4, "f4")
me.vertices.foreach_get("co", out); me.vertices.foreach_get("normal", nor); me.color_attributes["shade"].data.foreach_get("color", ao)
assert n == len(v), "頂点の数が変わった"
lit = np.zeros(n, "f4"); lamps = d["lamps"]
if len(lamps):
    sc.world.color = (0, 0, 0); c2 = me.color_attributes.new("lit", "FLOAT_COLOR", "POINT"); me.color_attributes.active_color = c2; ob.data.materials[0].diffuse_color = (1, 1, 1, 1)
    if sc.world.node_tree:
        for q in sc.world.node_tree.nodes:
            if q.type == "BACKGROUND": q.inputs["Strength"].default_value = 0   # 空の明るみは混ぜない
    for i, (*at, power) in enumerate(lamps):
        l = bpy.data.lights.new("l%d" % i, "POINT"); l.energy = 10 * power; l.shadow_soft_size = .03; o = bpy.data.objects.new("l%d" % i, l); o.location = at; sc.collection.objects.link(o)
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, target="VERTEX_COLORS")
    buf = np.empty(n * 4, "f4"); me.color_attributes["lit"].data.foreach_get("color", buf); lit = buf.reshape(-1, 4)[:, 0]; print("LIT", np.percentile(lit, [5, 25, 50, 75, 90, 97, 100]).round(3))
np.savez(dst, v=out.reshape(-1, 3), n=nor.reshape(-1, 3), shade=1 - ao.reshape(-1, 4)[:, 0], lit=lit)
