// Web版を本物のブラウザ (入っている Chrome) で動かし、PC とスマホ横持ちの画面を撮って、エラーとフレームレートを調べる。
// 使い方: tests/web/run.sh と tests/shot/run.sh から呼ぶ。 node check.mjs <配るフォルダ か URL> <出力の前置き> [撮影名 [秒数]]
// 撮影名を渡すと、tests/shot/<撮影名>.gd をブラウザの中で動かし、スクリプトが shot() と言うたびに画面を撮る (PHONE=1 でスマホ横持ち)。
import { createServer } from "node:http";
import { readdir, readFile } from "node:fs/promises";
import { extname, join, normalize } from "node:path";
import { execFileSync } from "node:child_process";
import { chromium } from "playwright-core";

const [src, out, scene, secs] = process.argv.slice(2);
const TYPES = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".pck": "application/octet-stream", ".png": "image/png", ".json": "application/json", ".webmanifest": "application/manifest+json" };
let url = src, server;
if (!/^https?:/.test(src)) {   // スレッドを使う書き出しなので、隔離ヘッダーを付けて配る
	server = createServer(async (q, r) => {
		const p = normalize(decodeURIComponent(new URL(q.url, "http://x").pathname)).replace(/^(\.\.[/\\])+/, "");
		try {
			const body = await readFile(join(src, p === "/" ? "index.html" : p));
			r.writeHead(200, { "Content-Type": TYPES[extname(p)] || TYPES[".html"], "Cross-Origin-Opener-Policy": "same-origin", "Cross-Origin-Embedder-Policy": "require-corp" }); r.end(body);
		} catch { r.writeHead(404); r.end(); }
	}).listen(0, "127.0.0.1");
	await new Promise(ok => server.once("listening", ok)); url = `http://127.0.0.1:${server.address().port}/`;
}
if (!scene) await import("./lean.mjs");   // 仕掛けだけの短い検査。落ちたら、ここで終わる
const launch = () => chromium.launch({ channel: "chrome", headless: process.env.HEADED ? false : true, args: ["--use-angle=metal", "--enable-gpu", "--ignore-gpu-blocklist", "--autoplay-policy=document-user-activation-required", ...(process.env.UNCAP ? ["--disable-frame-rate-limit", "--disable-gpu-vsync"] : [])] });
let bad = 0;
// NOAHEAD=1: 裏で組み立てられないブラウザのふりをする。それでも誤りなく始まり、絵も欠けてはならない
const NOAHEAD = !!process.env.NOAHEAD, dull = page => NOAHEAD && page.addInitScript(() => { const P = WebGL2RenderingContext.prototype, get = P.getExtension, all = P.getSupportedExtensions, no = "KHR_parallel_shader_compile"; P.getExtension = function (k) { return k === no ? null : get.call(this, k); }; P.getSupportedExtensions = function () { return all.call(this)?.filter(k => k !== no); }; });
// 読み込みを縮める仕掛け (export_presets.cfg) が働き、空にした描き方が一度も描かれないこと。描かれた時は、仕掛けがコンソールに誤りを出す
const lean = async (page, name) => { const l = await page.evaluate(() => window.lean); console.log(`${name}: 空にした描き方 ${l?.made ?? 0} / 描かれた回数 ${l?.drawn ?? 0} / 灯りなしの行を抜いた数 ${l?.lit ?? 0} / 使い回した部品 ${l?.shared ?? 0} / 先に頼んだ組 ${l?.first ?? 0}、渡した組 ${l?.given ?? 0} / 近づいて裏に頼んだ組 ${l?.asked ?? 0}`);
	 return [...(l?.made ? [] : ["空にした描き方が一つもない。Godot の版と、書き出しの設定を確かめる"]), ...((NOAHEAD ? !l?.first && !l?.asked && l?.ahead === false : l?.given >= (l?.first || 1) * .5) ? [] : ["先に頼んだ描き方が、半分も使われていない。node build/webtest/first.mjs build/web で、web/first.gz を書き直す"]), ...(l?.drawn ? ["空にした描き方が描かれた。描き方が増えていないか、README の「読み込みを縮める仕掛け」を見る"] : []), ...(l?.lit && l.shared ? [] : ["「灯りなし」の行を抜けていないか、使い回せていない。手もとの灯りが点く時に 4 秒ほど止まる。Godot の版と、README の「読み込みを縮める仕掛け」を見る"])]; };
// 表 (web/first.gz) が古くなると、描き方を Godot が1つずつ頼んで待つので、読み込みが長くなる。始まりまでに Godot が頼んで、表になく、初めから組み立てた組を控える。Godot 自身の短い描き方 (shaders/ の名前 m_… が出てこない) と、粒を動かす計算 (first.mjs も集めない) は数えない
// 線は、描き方を1つ変えただけでは落ちず、表が1日古ければ落ちる所。2027-01-02 に、新しい表で 0 組、いちばん組の多い surface.gdshader を1つ変えると 9 組、1日古い表で 20〜21 組だった
const STALE = 12, late = page => page.addInitScript(() => {
	const P = WebGL2RenderingContext.prototype, get = HTMLCanvasElement.prototype.getContext, link = P.linkProgram, out = window.__late = [], grain = new WeakSet(); let asked = false;
	const feed = P.transformFeedbackVaryings; P.transformFeedbackVaryings = function (p, ...a) { grain.add(p); return feed.call(this, p, ...a); };
	P.linkProgram = function (p) {   // 表の分は、Godot を通らずにここへ来る。渡せた組は、ここへ来ない
		if (asked && !window.__began && !grain.has(p)) { const names = new Set(this.getAttachedShaders(p).map(s => this.getShaderSource(s)).join("\n").match(/\bm_\w+/g)); names.delete("m_index"); if (names.size) out.push([...names].map(x => x.slice(2))); }
		return link.call(this, p);
	};
	HTMLCanvasElement.prototype.getContext = function (...a) { const gl = get.apply(this, a); if (gl?.linkProgram && !Object.hasOwn(gl, "linkProgram")) gl.linkProgram = function (p) { asked = true; try { return P.linkProgram.call(this, p); } finally { asked = false; } }; return gl; };
});
const fresh = async (page, name) => {
	if (NOAHEAD) return []; const all = await page.evaluate(() => window.__late), files = new Map(), dir = new URL("../../shaders/", import.meta.url), count = {};
	const text = async f => { const t = await readFile(new URL(f, dir), "utf8"); return t + (await Promise.all([...t.matchAll(/^#include "([^"]+)"/gm)].map(m => text(m[1])))).join("\n"); };
	for (const f of await readdir(dir)) if (f.endsWith(".gdshader")) files.set(f, new Set((await text(f)).match(/\w+/g)));
	for (const names of all) {   // 出てくる名前がいちばん足りているファイル。同じなら、小さい物
		const [f, lack] = [...files].map(([f, w]) => [f, names.filter(x => !w.has(x)).length, w.size]).sort((a, b) => a[1] - b[1] || a[2] - b[2])[0], k = lack * 2 < names.length ? f : `shaders/ にない物 (${names.slice(0, 4).join(" ")})`; count[k] = (count[k] ?? 0) + 1;
	}
	const list = Object.entries(count).sort((a, b) => b[1] - a[1]).map(([k, n]) => `${k} ${n} 組`).join("、"); console.log(`${name}: 表になかった組 ${all.length} (${STALE} まで)${list && ": " + list}`);
	return all.length > STALE ? [`表 (web/first.gz) が古く、読み込みが長くなる。次の1行で書き直して、コミットに入れる: node build/webtest/first.mjs build/web / 足りない描き方: ${list}`] : [];
};
// LEAN_BREAK=1: 描く版を1つだけ既定の版に見せかけて、わざと空にさせる。誤りが出て、落ちなければならない
const spoil = page => process.env.LEAN_BREAK && page.addInitScript(() => {
	const get = HTMLCanvasElement.prototype.getContext; let left = 2;   // 一組 (頂点と色)
	HTMLCanvasElement.prototype.getContext = function (...a) {
		const gl = get.apply(this, a);
		if (gl?.shaderSource && !Object.hasOwn(gl, "shaderSource")) gl.shaderSource = function (s, t) {
			if (left && /^#define BASE_PASS$/m.test(t) && /^#define DISABLE_LIGHTMAP$/m.test(t)) { left--; t = t.replace(/^(#version 300 es\n)(#define (?!\w+_USED$)\w+\n)+/m, "$1#define DISABLE_REFLECTION_PROBE\n#define USE_RADIANCE_MAP\n#define BASE_PASS\n#define APPLY_TONEMAPPING\n"); }
			return WebGL2RenderingContext.prototype.shaderSource.call(this, s, t);
		};
		return gl;
	};
});
// ページと GPU の処理が、始まりから今までに使った最大の量 (MB)。スマホは、使いすぎたページを黙って読み込み直す。量は macOS の footprint で測り、ほかでは測らない
// 線を超えて落ちた時は、1 回だけ測り直す。2 回とも超えたら、本当に増えたものとして原因を直す。線を上げる時は、先に取りまとめ役へ知らせる
const LIMIT = { renderer: 900, "gpu-process": 1250 }, IDS = 20;   // 2027-01-01 の Chrome で、スマホの画面はページ 756〜794、GPU 1116〜1140。入れ物は、直す前が 172、直した後が 0
const most = () => {
	if (process.platform !== "darwin") return {};
	const all = execFileSync("ps", ["ax", "-o", "pid=,ppid=,command="], { maxBuffer: 1e8 }).toString().split("\n").map(l => l.trim().match(/^(\d+) +(\d+) (.*)$/)).filter(Boolean), mine = new Set([String(process.pid)]), o = {};
	for (let n = 0; n !== mine.size;) { n = mine.size; for (const [, p, up] of all) if (mine.has(up)) mine.add(p); }   // このスクリプトが始めた物だけ
	for (const [, p, , cmd] of all) { const kind = mine.has(p) && cmd.match(/--type=(renderer|gpu-process)/)?.[1]; if (!kind) continue;
		const m = execFileSync("footprint", ["-p", p]).toString().match(/phys_footprint_peak: ([\d.]+) (KB|MB|GB)/); o[kind] = Math.max(o[kind] ?? 0, m[1] * { KB: 1 / 1024, MB: 1, GB: 1024 }[m[2]]); }
	return o; };
async function play(name, opts, drive) {
	const browser = await launch(), ctx = await browser.newContext(opts); const page = await ctx.newPage(); const errors = [];
	await late(page); await spoil(page); await dull(page);
	await page.addInitScript(() => {   // 出口へ流れる音の大きさを 0.1 秒ごとに測る
		// 触れるまでは page.evaluate を使わない。操作があったものと数えられ、ブラウザが音を通してしまう
		addEventListener("pointerdown", () => { window.__touched ??= window.__loud.length; }, true);
		const up = setInterval(() => { const s = document.getElementById("status"); if (document.readyState === "complete" && (!s || getComputedStyle(s).display === "none" || s.style.visibility === "hidden")) { clearInterval(up); window.__began = true; console.log("UP"); } }, 100);
		window.__ids = 0; for (const k of ["createBuffer", "createVertexArray"]) { const make = WebGL2RenderingContext.prototype[k]; WebGL2RenderingContext.prototype[k] = function () { window.__ids++; return make.call(this); }; }
		window.__loud = []; const join = AudioNode.prototype.connect;
		AudioNode.prototype.connect = function (to, ...a) {
			if (to === this.context.destination && !window.__ear) {
				const ear = window.__ear = this.context.createAnalyser(); ear.fftSize = 8192; const b = new Float32Array(8192);
				setInterval(() => { ear.getFloatTimeDomainData(b); window.__loud.push([ear.context.state, 20 * Math.log10(Math.max(1e-6, ...b.map(Math.abs)))]); }, 100);
			}
			if (to === this.context.destination) join.call(this, window.__ear);   // 出口へつながるものは、いくつもある
			return join.call(this, to, ...a);
		};
	});
	page.on("pageerror", e => errors.push(String(e)));
	// 公開中のページを初めて開くと、サービスワーカーが働き出す前に一度読み込み直され、Godot のひな形がこの文を出す。働き出せば head_include がもう一度読み込み直して始まるので、害はない。この文だけは数えない
	page.on("console", m => { if (/^Error while registering service worker: Error: Service worker already exists\./.test(m.text())) return; if (m.type() === "error" || /SCRIPT ERROR|USER ERROR/.test(m.text())) errors.push(m.text()); });
	const up = page.waitForEvent("console", { predicate: m => m.text() === "UP", timeout: 180000 });
	const t0 = Date.now(); await page.goto(url, { waitUntil: "load" }); await up;   // 読み込みの表示が消えるまで (エンジンが動き出すまで) 待つ
	const loaded = (Date.now() - t0) / 1000; await page.waitForTimeout(12000);
	await page.screenshot({ path: `${out}_${name}_1.png` });
	await drive(page); await page.waitForTimeout(1500);
	await page.waitForFunction(() => window.__loud.slice(window.__touched ?? 0).some(x => x[1] > -60), null, { timeout: 18000 }).catch(() => errors.push("音: 触れてから 20 秒たっても無音"));   // 風の吹いている時に始まるので、この間は必ず聞こえる
	const [fps, ids] = await page.evaluate(() => new Promise(ok => { let n = 0; const t = performance.now(), was = window.__ids; const f = () => { n++; performance.now() - t < 4000 ? requestAnimationFrame(f) : ok([n / 4, (window.__ids - was) / n]); }; requestAnimationFrame(f); }));
	await page.screenshot({ path: `${out}_${name}_2.png` });
	const gl = await page.evaluate(() => { const c = document.createElement("canvas").getContext("webgl2"); const e = c && c.getExtension("WEBGL_debug_renderer_info"); return c ? (e ? c.getParameter(e.UNMASKED_RENDERER_WEBGL) : "webgl2") : "なし"; });
	console.log(`${name}: 読み込み ${loaded.toFixed(1)} 秒 / 毎秒 ${fps.toFixed(0)} コマ / 描画 ${gl} / エラー ${errors.length} 件`);
	const [loud, still] = await page.evaluate(() => [window.__loud, window.__touched ?? 0]), top = a => a.length ? Math.max(...a.map(x => x[1])).toFixed(0) : "なし";
	console.log(`${name}: 音 触れる前 最大 ${top(loud.slice(0, still))} dB (${loud[still - 1]?.[0]}) / 触れた後 1 秒 ${top(loud.slice(still, still + 10))} dB、その後 ${top(loud.slice(still + 10))} dB (${loud.at(-1)?.[0]})`);
	if (loud.at(-1)?.[0] !== "running" || loud.slice(0, still).some(x => x[1] > -119)) errors.push("音: 触れる前は黙り、触れたら通ること");
	errors.push(...await lean(page, name), ...await fresh(page, name));
	const used = most(); console.log(`${name}: いちばん使った時のメモリ ページ ${used.renderer?.toFixed(0) ?? "?"} MB、GPU ${used["gpu-process"]?.toFixed(0) ?? "?"} MB / 毎コマ作る頂点の入れ物 ${ids.toFixed(1)}`);
	if (ids > IDS) errors.push(`メモリ: 毎コマ ${ids.toFixed(0)} 個の入れ物を作っている (${IDS} まで)。番号の表は縮まないので、待つだけでページのメモリが増える。変わらない板を毎コマ描き直していないか、ui/hud.gd の fresh を見る`);
	if (name === "phone") for (const k in LIMIT) if (used[k] > LIMIT[k]) errors.push(`メモリ: ${k} が ${used[k].toFixed(0)} MB 使った (${LIMIT[k]} まで)。iPhone では、使いすぎるとページごと読み込み直される`);
	for (const e of errors.slice(0, 8)) console.log("  NG " + e.slice(0, 300));
	bad += errors.length; await browser.close();   // メモリを分けて測るため、ブラウザは一回ごとに開く
}
const PC = { viewport: { width: 1280, height: 720 } }, PHONE = { viewport: { width: 844, height: 390 }, deviceScaleFactor: 3, isMobile: true, hasTouch: true };
if (scene) {   // 撮影: スクリプトが「SHOT:名前」と言ったら撮って、撮ったと知らせる。結果の行 (OK/NG …件中…) が出たら終わり
	const browser = await launch(), page = await (await browser.newContext(process.env.PHONE ? PHONE : PC)).newPage(); let n = 0;
	await spoil(page); await dull(page);
	// 全体の秒数を使い切る前でも、合図 (SHOT: か、「秒」で終わる行) が IDLE 秒 (何も書かなければ 240) 途絶えたら、止まったとみなして終わる。正しい撮影の間は、混んだ時でも長くて 118 秒だった
	// ページが固まっていると、ページに尋ねても返事が来ないので、何も尋ねずにその場で終わる (ブラウザは playwright が片づける)
	const idle = +process.env.IDLE || 240, from = Date.now(); let mark = "始まり", at = from;
	setInterval(() => {
		const now = Date.now(), why = now - from > (+secs || 180) * 1000 ? "時間切れ" : now - at > idle * 1000 ? `${idle} 秒、次の合図がない` : "";
		if (why) { console.log(`  NG ${why}。最後の合図: ${mark}\n${scene}: ${n} 枚 / エラー ${bad + 1} 件`); process.exit(1); }
	}, 1000);
	const end = new Promise(ok => {
		page.on("pageerror", e => { if (!/Pointer Lock/.test(String(e))) { console.log("  NG " + String(e).slice(0, 300)); bad++; } });   // クリックなしでマウスを捕まえようとして断られるのは、撮影では当たり前
		page.on("console", async m => {
			const t = m.text(); if (/^SHOT:|秒$/.test(t)) { mark = t.slice(0, 200); at = Date.now(); }
			if (t.startsWith("SHOT:")) { const name = t.slice(5).trim(); await page.screenshot({ path: `${out}_${name}.png` }); n++; await page.evaluate(x => { window.__shot = x; }, name); }
			else if (t.startsWith("SIZE:")) { const [width, height] = t.slice(5).split("x").map(Number); await page.setViewportSize({ width, height }); }   // 撮る画面の大きさを、スクリプトから変える
			else if (/SCRIPT ERROR|USER ERROR|^NG/.test(t) || (m.type() === "error" && !/Pointer Lock/.test(t))) { console.log("  NG " + t.slice(0, 300)); bad++; }
			else if (/秒$|^SHARDS /.test(t)) console.log("  " + t);   // 撮影スクリプトが測った時間
			if (t === "READY") { console.log("  NG この場面は ab.mjs 用で、終わらない。見た目は breaks などで撮る"); bad++; ok(); }
			if (/^(OK|NG) .*件中/.test(t)) ok();
		});
	});
	await page.goto(`${url}?scene=${scene}${process.env.ARGS ? "&" + process.env.ARGS : ""}`, { waitUntil: "load" });
	await page.waitForFunction(() => { const s = document.getElementById("status"); return !s || getComputedStyle(s).display === "none" || s.style.visibility === "hidden"; }, null, { timeout: 180000 });
	await page.waitForTimeout(1500); await page.mouse.click(640, 360);   // 本物のクリックでマウスを渡す。「クリックして始める」の帯が消える
	await end;
	for (const e of await lean(page, scene)) { console.log("  NG " + e); bad++; }
	console.log(`${scene}: ${n} 枚 / エラー ${bad} 件`);
	await Promise.race([browser.close(), new Promise(ok => setTimeout(ok, 5000))]); process.exit(bad ? 1 : 0);   // まれにブラウザが閉じきらない
}
await play("pc", PC, async p => {   // クリックで始め、少し歩いて、見回す
	await p.mouse.click(640, 360); await p.waitForTimeout(500);
	await p.keyboard.down("KeyW"); await p.waitForTimeout(2500); await p.keyboard.up("KeyW"); await p.mouse.move(760, 330, { steps: 10 });
});
await play("phone", PHONE, async p => {   // スマホ横持ち。画面を触って始める
	await p.touchscreen.tap(422, 195); await p.waitForTimeout(500); await p.touchscreen.tap(600, 200);
	await p.waitForTimeout(500); await p.touchscreen.tap(206, 62);   // 技の一覧の、2段目の4つ目の絵に触れて選ぶ (2枚目の写真で枠が移っていること)
});
server?.close();
process.exit(bad ? 1 : 0);
