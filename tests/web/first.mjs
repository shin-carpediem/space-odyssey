// 始まりに必ず使う描き方の元の文を集めて、web/first.gz に書き出す。読み込みの間に、ブラウザがこれを先に組み立てる (README の「読み込みを縮める仕掛け」)。
// 使い方: tests/web/run.sh を一度動かしてから、 node build/webtest/first.mjs build/web   (中の1つの遊びを、始まりの所に立ったまま 40 秒見る)
import { createServer } from "node:http";
import { readFile, writeFile } from "node:fs/promises";
import { extname, join } from "node:path";
import { gzipSync } from "node:zlib";
import { chromium } from "playwright-core";
const src = process.argv[2], TYPES = { ".js": "text/javascript", ".wasm": "application/wasm" };
const server = createServer(async (q, r) => {   // first.gz は配らない。前の表に頼らず、Godot の文だけを集める
	const p = new URL(q.url, "http://x").pathname, body = p === "/first.gz" ? null : await readFile(join(src, p === "/" ? "index.html" : p)).catch(() => null);
	r.writeHead(body ? 200 : 404, { "Content-Type": TYPES[extname(p)] || "text/html", "Cross-Origin-Opener-Policy": "same-origin", "Cross-Origin-Embedder-Policy": "require-corp" }); r.end(body);
}).listen(0, "127.0.0.1"); await new Promise(ok => server.once("listening", ok));
const browser = await chromium.launch({ channel: "chrome", args: ["--use-angle=metal", "--enable-gpu", "--ignore-gpu-blocklist"] }), page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
await page.addInitScript(() => {   // ページの仕掛けより先に包むので、見えるのは、仕掛けが直した後の文
	const P = WebGL2RenderingContext.prototype, text = new WeakMap(), of = new WeakMap(), out = window.__used = [], wrap = (k, f) => { const was = P[k]; P[k] = function (...a) { f.apply(this, a); return was.apply(this, a); }; };
	wrap("shaderSource", (s, t) => text.set(s, t)); wrap("attachShader", function (p, s) { const two = of.get(p) || []; two[+(this.getShaderParameter(s, this.SHADER_TYPE) === this.FRAGMENT_SHADER)] = s; of.set(p, two); });   // Godot は色の分を先に付ける。頂点、色の順に直す
	wrap("transformFeedbackVaryings", p => of.set(p, null));   // 粒を動かす計算は、組み立てる前の頼みごとが要るので、先に作らない
	wrap("linkProgram", p => { const two = of.get(p); if (two && !window.__began && two.some(s => /\bm_(?!index\b)\w/.test(text.get(s)))) { of.set(p, null); out.push(two.map(s => text.get(s))); } });   // 始まりまでに頼む物は、描かれなくても待たされる
	let cur; wrap("useProgram", p => { cur = p; }); for (const k of ["drawArrays", "drawElements", "drawArraysInstanced", "drawElementsInstanced", "drawRangeElements"]) wrap(k, () => { const two = cur && of.get(cur); if (two) { of.set(cur, null); out.push(two.map(s => text.get(s))); } });
	const seen = setInterval(() => { if (document.readyState === "complete" && !document.getElementById("status")) { clearInterval(seen); window.__began = true; console.log("UP"); } }, 100);
});
const up = page.waitForEvent("console", { predicate: m => m.text() === "UP", timeout: 180000 }); await page.goto(`http://127.0.0.1:${server.address().port}/`); await up; await page.waitForTimeout(40000);
const used = await page.evaluate(() => window.__used); await browser.close(); server.close();
const ids = new Map(), at = new Map(), texts = [], pairs = new Map();   // 文どうしはほとんどの行が同じなので、行の一覧と、その並びで持つ
const add = (t, color) => {
	if (at.has(color + t)) return at.get(color + t);
	const runs = []; for (const l of t.split("\n")) { if (!ids.has(l)) ids.set(l, ids.size); const i = ids.get(l); if (runs.length && runs.at(-2) + runs.at(-1) === i) runs[runs.length - 1]++; else runs.push(i, 1); }
	at.set(color + t, texts.length); return texts.push([color, runs]) - 1;
};
for (const [v, f] of used) { const two = [add(v, 0), add(f, 1)]; pairs.set(two.join(), two); }
if (pairs.size < 60) { console.log(`NG 描き方が ${pairs.size} 組しか集まらない`); process.exit(1); }
const body = gzipSync(JSON.stringify([[...ids.keys()], texts, [...pairs.values()]]), { level: 9 }); await writeFile("web/first.gz", body); console.log(`web/first.gz: ${pairs.size} 組 / ${(body.length / 1000).toFixed(0)} KB`);
