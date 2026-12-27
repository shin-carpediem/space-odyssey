// Web版を本物のブラウザ (入っている Chrome) で動かし、PC とスマホ横持ちの画面を撮って、エラーとフレームレートを調べる。
// 使い方: tests/web/run.sh から呼ぶ。 node check.mjs <配るフォルダ か URL> <出力の前置き>
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { extname, join, normalize } from "node:path";
import { chromium } from "playwright-core";

const [src, out] = process.argv.slice(2);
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
const browser = await chromium.launch({ channel: "chrome", headless: process.env.HEADED ? false : true, args: ["--use-angle=metal", "--enable-gpu", "--ignore-gpu-blocklist"] });
let bad = 0;
async function play(name, opts, drive) {
	const ctx = await browser.newContext(opts); const page = await ctx.newPage(); const errors = [];
	page.on("pageerror", e => errors.push(String(e)));
	page.on("console", m => { if (m.type() === "error" || /SCRIPT ERROR|USER ERROR/.test(m.text())) errors.push(m.text()); });
	const t0 = Date.now(); await page.goto(url, { waitUntil: "load" });
	// 読み込みの表示が消えるまで (エンジンが動き出すまで) 待つ
	await page.waitForFunction(() => { const s = document.getElementById("status"); return !s || getComputedStyle(s).display === "none" || s.style.visibility === "hidden"; }, null, { timeout: 180000 });
	const loaded = (Date.now() - t0) / 1000; await page.waitForTimeout(12000);
	await page.screenshot({ path: `${out}_${name}_1.png` });
	await drive(page); await page.waitForTimeout(1500);
	const fps = await page.evaluate(() => new Promise(ok => { let n = 0; const t = performance.now(); const f = () => { n++; performance.now() - t < 4000 ? requestAnimationFrame(f) : ok(n / 4); }; requestAnimationFrame(f); }));
	await page.screenshot({ path: `${out}_${name}_2.png` });
	const gl = await page.evaluate(() => { const c = document.createElement("canvas").getContext("webgl2"); const e = c && c.getExtension("WEBGL_debug_renderer_info"); return c ? (e ? c.getParameter(e.UNMASKED_RENDERER_WEBGL) : "webgl2") : "なし"; });
	console.log(`${name}: 読み込み ${loaded.toFixed(1)} 秒 / 毎秒 ${fps.toFixed(0)} コマ / 描画 ${gl} / エラー ${errors.length} 件`);
	for (const e of errors.slice(0, 8)) console.log("  NG " + e.slice(0, 300));
	bad += errors.length; await ctx.close();
}
await play("pc", { viewport: { width: 1280, height: 720 } }, async p => {   // クリックで始め、少し歩いて、見回す
	await p.mouse.click(640, 360); await p.waitForTimeout(500);
	await p.keyboard.down("KeyW"); await p.waitForTimeout(2500); await p.keyboard.up("KeyW"); await p.mouse.move(760, 330, { steps: 10 });
});
await play("phone", { viewport: { width: 844, height: 390 }, deviceScaleFactor: 3, isMobile: true, hasTouch: true }, async p => {   // スマホ横持ち。画面を触って始める
	await p.touchscreen.tap(422, 195); await p.waitForTimeout(500); await p.touchscreen.tap(600, 200);
});
await browser.close(); server?.close();
process.exit(bad ? 1 : 0);
