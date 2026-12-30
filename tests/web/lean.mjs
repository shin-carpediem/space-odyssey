// 読み込みを縮める仕掛け (export_presets.cfg の html/head_include) だけを、偽の WebGL の上で動かして確かめる。ブラウザは要らず、すぐ終わる。
// 使い方: node tests/web/lean.mjs   (tests/web/run.sh でも、check.mjs が始めに動かす)
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import vm from "node:vm";

const cfg = readFileSync(new URL("../../export_presets.cfg", import.meta.url), "utf8").replaceAll("\\\\", "\\");
const js = [...cfg.matchAll(/<script>((?:(?!<\/script>)[^])*window\.lean[^]*?)<\/script>/g)].map(m => m[1]);
assert.equal(js.length, 2); assert.equal(js[0], js[1]);

const BARE = "#version 300 es\n#define DISABLE_REFLECTION_PROBE\n#define USE_RADIANCE_MAP\n#define BASE_PASS\n#define APPLY_TONEMAPPING\n\n#define GLOBAL_SHADER_UNIFORM_TEXTURE_WIDTH_SHIFT 10\n\n#define MAX_LIGHT_DATA_STRUCTS 32\n";
const REAL = BARE.replace("#define BASE_PASS", "#define DISABLE_LIGHTMAP\n#define BASE_PASS"), OURS = "Godot Engine v4.8.stable.official.abc - https://godotengine.org";
// ブラウザを1回開く。store: 残る印。null なら保存が使えない
function visit(banner, store) {
	class GL { VERTEX_SHADER = 1; COMPILE_STATUS = 2; drawn = 0; createShader(t) { return { t }; } shaderSource(s, x) { s.x = x; } getShaderSource(s) { return s.x; } compileShader(s) { s.done = s.x; } deleteShader(s) { s.gone = true; } getShaderParameter(s) { return !!s.done; } getShaderInfoLog(s) { return s.done; } attachShader(p, s) { p.push(s); } getAttachedShaders(p) { return p; } linkProgram(p) { p.linked = true; } useProgram(p) { this.used = p; } getProgramParameter(p) { return p.linked; } deleteProgram(p) { p.gone = true; } }
	for (const k of ["drawArrays", "drawElements", "drawArraysInstanced", "drawElementsInstanced", "drawRangeElements"]) GL.prototype[k] = function () { this.drawn++; };
	const errs = [], page = { WebGL2RenderingContext: GL, console: { log() {}, error: x => errs.push(x) }, get localStorage() { if (!store) throw new Error("使えない"); return { getItem: k => store[k] ?? null, setItem: (k, v) => { store[k] = v; } }; } };
	page.window = page; vm.runInNewContext(js[0], page); if (banner) page.console.log(banner);
	const gl = new GL(), make = (...texts) => { const p = []; texts.forEach((t, i) => { const s = gl.createShader(i + 1); gl.shaderSource(s, t); gl.compileShader(s); assert.equal(gl.getShaderParameter(s, 2), true); gl.attachShader(p, s); }); gl.linkProgram(p); return p; };
	return { gl, make, errs, lean: page.lean, whole: (...t) => assert.deepEqual(make(...t).map(s => s.done), t) };
}
// 空にするのは、確かめた版の Godot の、既定の形の組だけ。ほかは元の文のまま組み立てる
let v = visit(OURS, {}); const bare = v.make(BARE, BARE); assert.ok(bare.every(s => s.done.length < 80)); assert.equal(v.lean.made, 1);
v.whole(REAL, REAL); v.whole(BARE, REAL); v.whole(REAL, BARE); assert.equal(v.lean.made, 1);
for (const banner of [null, "Godot Engine v4.8.1.stable.official.abc", "Godot Engine v4.9.stable.official.abc"]) { const o = visit(banner, {}); o.whole(BARE, BARE); assert.equal(o.lean.made, 0); }
// 灯りが届く物と届かない物は、同じ部品と、同じ組を使う。体の中の同じ行、影の描き方 (BASE_PASS なし)、ほかの版の Godot では、何も変えない
const LIT = REAL + "precision highp float;\n#define DISABLE_LIGHT_SPOT\n", DARK = LIT.replace("#define BASE_PASS", "#define DISABLE_LIGHT_OMNI\n#define DISABLE_LIGHT_SPOT\n#define BASE_PASS"), SHADE = DARK.replace("#define BASE_PASS\n", "");
v = visit(OURS, {}); const dark = v.make(DARK, DARK), lit = v.make(LIT, LIT); assert.deepEqual([...dark, ...lit].map(s => s.done), [LIT, LIT, LIT, LIT]);
assert.ok(lit[0] === dark[0] && lit[1] === dark[1] && lit[0] !== lit[1]); assert.deepEqual([v.lean.lit, v.lean.shared], [2, 2]);
assert.ok(!lit.linked && v.gl.getProgramParameter(lit)); v.gl.useProgram(lit); assert.equal(v.gl.used, dark);
v.gl.deleteShader(dark[0]); v.gl.deleteProgram(dark); v.gl.deleteProgram(lit); assert.ok(!dark[0].gone && !dark.gone && lit.gone); const other = LIT.replace("highp", "lowpp"); assert.equal(v.make(other, other)[0].done, other); assert.equal(v.lean.shared, 2);   // 長さが同じだけの別の文は、混ぜない
v.whole(SHADE, SHADE); v = visit("Godot Engine v4.9.stable.official.abc", {}); v.whole(DARK, DARK); assert.deepEqual([v.lean.lit, v.lean.shared], [0, 0]);
// 選ぶだけでは誤りにしない。描いたら誤りを1回出し、次に開いた時からは使わない。Godot の版が変われば、また使う
for (const store of [{}, null]) {
	v = visit(OURS, store); const b = v.make(BARE, BARE), r = v.make(REAL, REAL);
	v.gl.useProgram(b); v.gl.useProgram(null); v.gl.useProgram(b); v.gl.useProgram(r); v.gl.drawElements(); assert.deepEqual([v.lean.drawn, v.errs.length, v.gl.drawn], [0, 0, 1]);
	v.gl.useProgram(b); v.gl.drawArrays(); v.gl.drawElementsInstanced(); assert.deepEqual([v.lean.drawn, v.errs.length, v.gl.drawn], [2, 1, 3]);
	v = visit(OURS, store); if (store) v.whole(BARE, BARE); else v.make(BARE, BARE); assert.equal(v.lean.made, store ? 0 : 1);   // 印を残せなければ、何もせずに進む
	v = visit(OURS.replace("abc", "def"), store); v.make(BARE, BARE); assert.equal(v.lean.made, 1);
}
console.log("OK 読み込みを縮める仕掛け");
