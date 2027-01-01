// 読み込みを縮める仕掛け (export_presets.cfg の html/head_include) だけを、偽の WebGL の上で動かして確かめる。ブラウザは要らず、すぐ終わる。
// 使い方: node tests/web/lean.mjs   (tests/web/run.sh でも、check.mjs が始めに動かす)
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { gzipSync } from "node:zlib";
import vm from "node:vm";

const cfg = readFileSync(new URL("../../export_presets.cfg", import.meta.url), "utf8").replaceAll("\\\\", "\\");
const js = [...cfg.matchAll(/<script>((?:(?!<\/script>)[^])*window\.lean[^]*?)<\/script>/g)].map(m => m[1]);
assert.equal(js.length, 2); assert.equal(js[0], js[1]);

const BARE = "#version 300 es\n#define DISABLE_REFLECTION_PROBE\n#define USE_RADIANCE_MAP\n#define BASE_PASS\n#define APPLY_TONEMAPPING\n\n#define GLOBAL_SHADER_UNIFORM_TEXTURE_WIDTH_SHIFT 10\n\n#define MAX_LIGHT_DATA_STRUCTS 32\n";
const REAL = BARE.replace("#define BASE_PASS", "#define DISABLE_LIGHTMAP\n#define BASE_PASS"), OURS = "Godot Engine v4.8.stable.official.abc - https://godotengine.org";
// ブラウザを1回開く。store: 残る印。null なら保存が使えない
function visit(banner, store, more = {}) {
	class GL { VERTEX_SHADER = 1; FRAGMENT_SHADER = 2; COMPILE_STATUS = 2; drawn = 0; createShader(t) { return { t }; } createProgram() { return []; } getExtension(k) { return this.old ? null : {}; } shaderSource(s, x) { s.x = x; } getShaderSource(s) { return s.x; } compileShader(s) { s.done = s.x; } deleteShader(s) { s.gone = true; } getShaderParameter(s) { return !!s.done; } getShaderInfoLog(s) { return s.done; } attachShader(p, s) { p.push(s); } getAttachedShaders(p) { return p; } linkProgram(p) { p.linked = true; } useProgram(p) { this.used = p; } getProgramParameter(p) { return p.linked; } deleteProgram(p) { p.gone = true; } }
	for (const k of ["drawArrays", "drawElements", "drawArraysInstanced", "drawElementsInstanced", "drawRangeElements"]) GL.prototype[k] = function () { this.drawn++; };
	const errs = [], page = { WebGL2RenderingContext: GL, addEventListener() {}, console: { log() {}, error: x => errs.push(x) }, get localStorage() { if (!store) throw new Error("使えない"); return { getItem: k => store[k] ?? null, setItem: (k, v) => { store[k] = v; } }; } };
	Object.assign(page, more); page.window = page; GL.prototype.old = !!more.old; vm.runInNewContext(js[0], page); if (banner) page.console.log(banner);
	const gl = new GL(), make = (...texts) => { const p = []; texts.forEach((t, i) => { const s = gl.createShader(i + 1); gl.shaderSource(s, t); gl.compileShader(s); assert.equal(gl.getShaderParameter(s, 2), true); gl.attachShader(p, s); }); gl.linkProgram(p); return p; };
	return { page, gl, make, errs, say: page.console.log, lean: page.lean, whole: (...t) => assert.deepEqual(make(...t).map(s => s.done), t) };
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
// 先に頼んだ物は、同じ文の時だけ渡す。色の分は何度でも、影の分は一度だけ。スマホでは、影の1行を抜いて頼む。ほかの版の Godot や、エンジンが先に始まった時は、渡さない
const HEAD = "#version 300 es\n#define DISABLE_LIGHTMAP\n", FAR = "#define LIGHT_USE_PSSM4\n", COLOR = HEAD + FAR + "#define BASE_PASS\nprecision highp float;", DEPTH = HEAD + "#define MODE_RENDER_DEPTH\nprecision highp float;";
const table = [[...new Set((COLOR + "\n" + DEPTH).split("\n"))], []]; for (const t of [COLOR, DEPTH]) for (const color of [0, 1]) table[1].push([color, t.split("\n").flatMap(l => [table[0].indexOf(l), 1])]); table.push([[0, 1], [2, 3]]);
const early = async (banner, phone, late, odd = {}) => {
	const v = visit(late ? banner : null, {}, { crossOriginIsolated: true, DecompressionStream, Response, matchMedia: () => ({ matches: phone }), document: { createElement: () => ({ getContext: () => ({ getExtension: () => ({}) }) }), getElementById: () => ({ getContext: () => v.gl }) }, fetch: async () => ({ ok: true, body: new Blob([gzipSync(JSON.stringify(table))]).stream() }), ...odd });
	for (let i = 0; i < 100 && v.lean.first < 2 && !late && !Object.keys(odd).length; i++) await new Promise(ok => setTimeout(ok, 5)); if (late || Object.keys(odd).length) await new Promise(ok => setTimeout(ok, 100)); v.say(banner); return v;
};
v = await early(OURS, false); assert.equal(v.lean.first, 2); let had = [COLOR, COLOR, DEPTH, DEPTH].map(t => v.make(t, t)); assert.deepEqual(had.map(p => !!p.linked), [false, false, false, true]);
assert.equal(v.lean.given, 2); v.gl.useProgram(had[0]); const mine = v.gl.used; v.gl.useProgram(had[1]); assert.ok(v.gl.used === mine && mine !== had[0]); v.whole(DEPTH.replace("highp", "lowpp"), DEPTH.replace("highp", "lowpp"));
v = await early(OURS, true); v.make(COLOR, COLOR); assert.equal(v.lean.given, 0); v.make(COLOR.replace(FAR, ""), COLOR.replace(FAR, "")); assert.equal(v.lean.given, 1);
for (const [banner, late] of [["Godot Engine v4.9.stable.official.abc", false], [OURS, true]]) { v = await early(banner, false, late); v.whole(COLOR, COLOR); v.whole(DEPTH, DEPTH); assert.equal(v.lean.given, 0); }
// 支度の写し (m_AHEAD の行がある) は何も描かない物にし、その行を抜いた本物を裏で組み立てて、あとで本物の文が来た時に渡す。色の分も、影の分も。印のない文や、ほかの版の Godot では、何も変えない
const marked = t => t + "\nconst int m_AHEAD = 0;\nvoid f() {}\n", plain = t => t + "\nvoid f() {}\n";
for (const t of [COLOR, DEPTH]) {
	v = visit(OURS, {}); const ask = v.make(marked(t), marked(t)); assert.ok(ask.linked && ask.every(s => s.done.length < 80)); assert.equal(v.lean.asked, 1); assert.ok(ask[1].done.includes('out highp vec4')); // 色を出さない代わりは、Safari が描くたびに断る
	const real = v.make(plain(t), plain(t)); assert.ok(!real.linked && v.gl.getProgramParameter(real)); v.gl.useProgram(real); assert.ok(v.gl.used !== real && v.gl.used.map(s => s.done).every(d => d === plain(t))); v.gl.drawElements(); assert.deepEqual([v.lean.drawn, v.errs.length], [0, 0]);
	v = visit(OURS, {}, { old: true }); v.whole(marked(t), marked(t)); v.whole(plain(t), plain(t)); assert.deepEqual([v.lean.ahead, v.lean.asked], [false, 0]);   // 裏で組み立てられないブラウザ
	v = visit(OURS, {}); v.make(marked(t), marked(t)); v.whole(plain(t).replace("highp", "lowpp"), plain(t).replace("highp", "lowpp")); v = visit("Godot Engine v4.9.stable.official.abc", {}); v.whole(marked(t), marked(t)); assert.equal(v.lean.asked, 0);
}
// Safari では、できた分だけ次を頼む。いちどに頼んでいる組は FEW つまで。頼み終わるまで、ゲームのデータを渡さない。頼めない時や、いつまでもできない時は、待たせずに始める。Chrome は待たせない
const FEW = +js[0].match(/FEW = (\d+)/)[1], PAIRS = FEW + 12; const many = JSON.parse(JSON.stringify(table)); many[2] = []; for (let i = 0; i < PAIRS; i++) { many[0].push("// " + i); for (const color of [0, 1]) many[1].push([color, [...table[1][color][1], many[0].length - 1, 1]]); many[2].push([many[1].length - 2, many[1].length - 1]); }
const SAFARI = "Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) CriOS/140.0 Mobile/15E148 Safari/604.1", CHROME = "Mozilla/5.0 (Macintosh) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36";
const begin = async (userAgent, { done = () => true, body = many, ext = {} } = {}) => {
	let now = 0, got = 0, most = 0; const live = new Set(), v = visit(null, {}, { crossOriginIsolated: true, DecompressionStream, Response, navigator: { userAgent }, Date: { now: () => now }, setTimeout: (f, ms) => { now += ms * 20; setImmediate(f); }, matchMedia: () => ({ matches: false }), document: { createElement: () => ({ getContext: () => ({ getExtension: () => ext }) }), getElementById: () => ({ getContext: () => v.gl }) },
		fetch: async url => url === "first.gz" ? { ok: !!body, body: body && new Blob([gzipSync(JSON.stringify(body))]).stream() } : { ok: true } });
	const P = Object.getPrototypeOf(v.gl), ask = P.getProgramParameter, link = P.linkProgram; let n = 0;
	v.gl.getProgramParameter = function (p, k) { if (k !== 0x91B1) return ask.call(this, p, k); live.add(p); most = Math.max(most, live.size); if (done(++n)) live.delete(p); return !live.has(p); };
	const pck = v.page.fetch("index.pck").then(() => { got = v.lean.first; }); await Promise.race([pck, new Promise(ok => setTimeout(ok, 30000).unref())]); return { v, got, most, now };
};
let b = await begin(SAFARI, { done: n => n % 5 === 0 }); assert.equal(b.got, PAIRS); assert.ok(b.most > 1 && b.most <= FEW, b.most);
b = await begin(SAFARI, { done: () => false }); assert.equal(b.got, FEW); assert.ok(b.now >= 30000 && b.now < 31000);
b = await begin(SAFARI, { done: n => n % 500 === 0 }); assert.equal(b.got, PAIRS); assert.ok(b.now > 60000);   // 遅くても、進んでいる間は待つ
for (const odd of [{ body: null }, { ext: null }]) { b = await begin(SAFARI, odd); assert.deepEqual([b.got, b.now], [0, 0]); }
b = await begin(CHROME, { done: () => false }); assert.deepEqual([b.now, b.most], [0, 0]); await new Promise(ok => setTimeout(ok, 50)); assert.equal(b.v.lean.first, PAIRS);
// 読み込みの間にゲームの画面を失ったら、1度だけ読み直し、次は表を頼まない。始まったあと、ほかの画面、印を残せない時は、読み直さない
const fall = (session, { id = "canvas", status = {} } = {}) => { let on, loads = 0, hushed = 0, asked = false; const no = () => { throw new Error("使えない"); }; visit(null, {}, { sessionStorage: session ?? new Proxy({}, { get: no, set: no }), addEventListener: (k, f, early) => { assert.ok(early); on = f; }, location: { reload() { loads++; } }, document: { getElementById: () => status }, crossOriginIsolated: true, DecompressionStream, fetch: async () => { asked = true; return { ok: false }; } }); for (let i = 0; i < 2; i++) on({ target: { id }, stopImmediatePropagation() { hushed++; } }); return [loads, hushed, asked]; };
const tab = {}; assert.deepEqual(fall(tab), [1, 1, true]); assert.deepEqual(fall(tab), [0, 0, false]); assert.deepEqual(fall(null), [0, 0, true]); assert.deepEqual(fall({}, { id: "" }), [0, 0, true]); assert.deepEqual(fall({}, { status: null }), [0, 0, true]);
// 表がない、読めない、中身が古い、届かない時と、裏で組み立てられないブラウザでも、誤りを出さずに、いつもどおり組み立てる
const reply = body => ({ fetch: async () => ({ ok: true, body: new Blob([body]).stream() }) }), untouched = () => assert.fail("ゲームの画面に触れた");
for (const odd of [{ fetch: async () => ({ ok: false }) }, { fetch: async () => { throw new Error("届かない"); } }, reply("壊れた中身"), reply(gzipSync("{")), reply(gzipSync(JSON.stringify(table)).subarray(0, 60)), reply(gzipSync("[[],[],[]]")),
	reply(gzipSync(JSON.stringify([table[0].map(l => l.replace("highp", "mediump")), table[1], table[2]]))), { document: { createElement: () => ({ getContext: () => ({ getExtension: () => null }) }), getElementById: untouched } }, { document: { createElement: () => ({ getContext: () => null }), getElementById: untouched } }]) {
	v = await early(OURS, false, false, odd); v.whole(COLOR, COLOR); v.whole(DEPTH, DEPTH); assert.deepEqual([v.lean.given, v.errs], [0, []]);
}
console.log("OK 読み込みを縮める仕掛け");
