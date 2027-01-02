// 読み込みの画面。一面の暗い岩が、読み込みの進みに合わせて割れ目から崩れ、向こうの景色が現れる。終わったら、景色が明るくなってゲームへ移る (README の「読み込みの画面」)
// 絵は tests/shot/cover.gd が撮り、tests/shot/cover.py が軽くする。ゲームの支度の間はページの処理が止まるので、動かすのは、止まっていてもブラウザが進める transform と opacity だけ
(() => {
	const FALL = .75, GAP = 24, END = 900   // 受け取りが終わった時に、落ちている石の割合 / 続けて落ちる石の間 (ミリ秒) / 支度が終わってから、ゲームの画面になるまで (ミリ秒)
	const from = new URL('.', document.currentScript.src), tall = innerWidth < innerHeight * .8, calm = matchMedia('(prefers-reduced-motion: reduce)').matches
	const ratio = tall ? 900 / 1950 : 16 / 9, name = tall ? 'tall' : 'wide', rnd = (a, b) => a + (b - a) * Math.random()
	const put = (to, css, tag = 'div') => { const e = document.createElement(tag); e.style.cssText = css; to.append(e); return e }
	const get = async part => { const im = new Image(); im.src = new URL(`${name}-${part}.webp`, from); await im.decode(); return im }
	const art = Promise.all([fetch(new URL(name + '.json', from)).then(r => r.json()), ...['view', 'edge', 'wall', 'glow', 'leaf'].map(get)])

	// 石1つを2枚に描く。岩そのものと、落ちる時に重ねる陰と光。光は、落ちる途中の傾きで、日のある右上を向く縁だけに当たる。太さも明るさもそろえない
	function carve(stage, ring, wall) {
		const W = wall.naturalWidth, H = wall.naturalHeight, pts = ring.map(([x, y]) => [x * W, y * H]), pad = W * .012, xs = pts.map(p => p[0]), ys = pts.map(p => p[1])
		const x = Math.min(...xs) - pad, y = Math.min(...ys) - pad, w = Math.max(...xs) + pad - x, h = Math.max(...ys) + pad - y, size = Math.sqrt(w * h) / W
		const turn = rnd(25, 95) * (Math.random() < .5 ? -1 : 1) * (size > .12 ? .6 : 1.3), a = -turn * .4 * Math.PI / 180, sun = [.83 * Math.cos(a) + .56 * Math.sin(a), .83 * Math.sin(a) - .56 * Math.cos(a)]   // 右上の日を、石の側から見た向き
		const box = put(stage, `position:absolute;left:${x / W * 100}%;top:${y / H * 100}%;width:${w / W * 100}%;height:${h / H * 100}%`)
		const sheet = () => { const c = put(box, 'position:absolute;inset:0;width:100%;height:100%', 'canvas'); c.width = Math.ceil(w); c.height = Math.ceil(h); const g = c.getContext('2d', { willReadFrequently: true }); g.translate(-x, -y); return [c, g] }
		const path = new Path2D(); pts.forEach((p, i) => path[i ? 'lineTo' : 'moveTo'](...p)); path.closePath()
		const [, rock] = sheet(); rock.fillStyle = rock.createPattern(wall, 'repeat'); rock.fill(path)   // 画面の外にはみ出した分も、同じ肌
		const [skin, g] = sheet(); skin.style.opacity = 0
		g.fillStyle = '#100d0d'; for (let i = 1; i < 7; i++) { g.save(); g.translate(-sun[0] * pad * .14 * i, -sun[1] * pad * .14 * i); g.fill(path); g.restore() }   // 割れた厚み。日の反対側へ
		g.globalCompositeOperation = 'destination-out'; g.fill(path); g.globalCompositeOperation = 'source-over'; g.save(); g.clip(path)
		const mid = [x + w / 2, y + h / 2], r = Math.max(w, h) * .5, shade = g.createLinearGradient(mid[0] + sun[0] * r, mid[1] + sun[1] * r, mid[0] - sun[0] * r, mid[1] - sun[1] * r)
		shade.addColorStop(0, '#ffb86026'); shade.addColorStop(.35, '#0000'); shade.addColorStop(1, '#000a'); g.fillStyle = shade; g.fillRect(x, y, w, h)
		const way = Math.sign(pts.reduce((s, p, i) => { const q = pts[(i + 1) % pts.length]; return s + p[0] * q[1] - q[0] * p[1] }, 0)), seed = rnd(0, 99); g.lineCap = 'round'
		let run = 0; pts.forEach((p, i) => {
			const q = pts[(i + 1) % pts.length], l = Math.hypot(q[0] - p[0], q[1] - p[1]) || 1, face = ((q[1] - p[1]) * sun[0] - (q[0] - p[0]) * sun[1]) / l * way, n = Math.max(1, Math.round(l / 5))
			for (let j = 0; j < n; j++, run += l / n) {
				const k = Math.max(0, face - .25) / .75, rough = .5 + .5 * Math.sin(run * .061 + seed) * Math.sin(run * .023 + seed * 2), at = t => [p[0] + (q[0] - p[0]) * t / n, p[1] + (q[1] - p[1]) * t / n]; if (k * rough < .04) continue
				g.strokeStyle = `rgba(255,${190 + 50 * k * rough | 0},${110 + 90 * k * rough | 0},${(.15 + .85 * rough) * k})`; g.lineWidth = W / 1267 * (1 + 9 * k * rough * rough); g.beginPath(); g.moveTo(...at(j)); g.lineTo(...at(j + 1)); g.stroke()
			}
		}); g.restore()
		const area = Math.abs(pts.reduce((s, p, i) => { const q = pts[(i + 1) % pts.length]; return s + p[0] * q[1] - q[0] * p[1] }, 0)) / 2
		return { box, skin, turn, size, round: area / Math.max(w, h) ** 2 * size, top: y / H, x: mid[0] / W, y: mid[1] / H }
	}

	// 石を1つ落とす。少しずれてから、回りながら、重く落ちる。見えなくなったら捨てる
	function drop(s, stage, delay, sec) {
		const H = stage.clientHeight, W = stage.clientWidth, dx = rnd(-.1, .05) * W, big = s.size > .12 ? rnd(1.05, 1.35) : rnd(.7, 1.15), o = { duration: sec * 1000, delay, fill: 'both' }
		s.skin.animate([{ opacity: 0 }, { opacity: 1, offset: .3 }, { opacity: 1 }], o)
		const gone = s.box.animate([{ transform: 'none' }, { transform: `translate(${dx * .04}px,${H * .006}px) rotate(${s.turn * .05}deg)`, offset: .2, easing: 'cubic-bezier(.5,0,.85,.6)' }, { transform: `translate(${dx}px,${(1.12 - s.top) * H}px) rotate(${s.turn}deg) scale(${big})` }], o)
		gone.onfinish = () => { for (const c of s.box.children) c.width = 0; s.box.remove() }
	}

	async function begin(status) {
		const cover = put(document.body, 'position:fixed;inset:0;overflow:hidden;background:#0f0f12;pointer-events:none'); cover.id = 'cover'; status.before(cover); status.style.background = 'none'
		const bar = document.getElementById('status-progress'); let p = 0, over = false, act = () => {}
		const look = () => { if (bar.hasAttribute('value')) p = Math.max(p, bar.value / (bar.max || 1)); act() }
		const eye = new MutationObserver(() => { if (!status.isConnected) { eye.disconnect(); over = true; end() } else look() }); eye.observe(document.body, { childList: true }); eye.observe(bar, { attributes: true }); look()
		let light; const fade = (e, a, b, ms, delay = 0) => e.animate([{ opacity: a }, { opacity: b }], { duration: ms, delay, fill: 'both', easing: 'ease-in-out' })
		// 支度が終わった。残りの石が崩れ、景色が明るくなって、ゲームの画面へ。ゲームはもう動き、入力も届いている
		function end() {
			act(); if (light) fade(light, 0, .75, END * .8, END * .1)
			fade(cover, 1, 0, END * .4, END * .6).onfinish = () => { cover.querySelectorAll('canvas').forEach(c => { c.width = 0 }); cover.remove() }
		}
		const [{ crack, stones }, view, edge, wall, glow, leaf] = await art; if (!cover.isConnected || over) return
		const stage = put(cover, `position:absolute;left:50%;top:50%;width:max(100vw,calc(100vh*${ratio}));aspect-ratio:${ratio};transform:translate(-50%,-50%)`), full = 'position:absolute;inset:0;width:100%;height:100%;'
		const lay = (im, css = '') => { im.style.cssText = full + css; im.alt = ''; stage.append(im); return im }
		put(cover, '', 'style').textContent = '@keyframes cover-beat{50%{opacity:.6}}@keyframes cover-grit{0%{transform:none}70%,100%{transform:translate(var(--x),115vh) rotate(700deg)}}@keyframes cover-dust{0%,100%{opacity:0;transform:scale(.8)}45%{opacity:1}99%{transform:translate(4%,-9%) scale(1.25)}}'
		lay(view); lay(edge); put(stage, full + 'background:linear-gradient(100deg,#07080cbb,#07080c00 45%)')
		const mid = y => crack.reduce((a, q) => Math.abs(q[1] - y) < Math.abs(a[1] - y) ? q : a)[0]
		if (calm) {   // 動きを減らす設定。崩さずに、静かに明るくなる
			const dark = lay(wall, 'transition:opacity 1.2s;'), shine = lay(glow, 'transition:opacity 1.2s;'); lay(leaf, 'transition:opacity 1.2s;opacity:0')
			act = () => { const k = over ? 1 : p * FALL; dark.style.opacity = 1 - k; shine.style.opacity = Math.max(0, 1 - k * 2); leaf.style.opacity = k }; return act()
		}
		const rocks = stones.map(r => carve(stage, r, wall)); rocks.sort((a, b) => a.x - mid(a.y) + .12 * (a.y - .5) - (b.x - mid(b.y) + .12 * (b.y - .5)) + rnd(-.06, .06)); rocks.forEach((s, i) => { s.box.style.zIndex = 100 - i })   // 割れ目から右へ。先に落ちる物が手前
		const haze = put(stage, full + 'z-index:110;opacity:.3;transition:opacity 1s'), shine = put(stage, full + 'z-index:111;transition:opacity .8s')
		for (const [x, y, w, sec] of [[46, 56, 34, 5], [58, 38, 26, 6.5], [56, 70, 46, 5.7], [36, 76, 36, 7], [68, 14, 26, 6.1]]) put(haze, `position:absolute;left:${x}%;top:${y}%;width:${w}%;aspect-ratio:1.5;opacity:0;background:radial-gradient(closest-side,#e0bd90b0,#c9a87e55 45%,#0000);animation:cover-dust ${sec}s ${-rnd(0, sec)}s infinite ease-in-out`)
		for (let i = 0; i < 12; i++) { const [x, y] = crack[i * 7 % crack.length], big = rnd(.3, 1) ** 2 * 1.1 + .25, sec = rnd(1.5, 3); put(haze, `position:absolute;left:${x * 100 + rnd(0, 6)}%;top:${Math.max(-3, y * 100)}%;width:${big}%;aspect-ratio:1.2;background:linear-gradient(215deg,#d39a5c,#2c2320 45%);clip-path:polygon(20% 0,85% 12%,100% 60%,55% 100%,0 70%);--x:${rnd(-3, 6)}vw;animation:cover-grit ${sec}s ${-rnd(0, sec)}s infinite cubic-bezier(.5,0,.9,.6)`) }   // 小石。進みが止まっていても落ち続ける
		lay(glow); shine.append(glow); glow.style.animation = 'cover-beat 3.4s infinite ease-in-out'; lay(leaf, 'z-index:112;opacity:0;transition:opacity 1.2s')
		light = put(stage, full + 'z-index:113;opacity:0;background:radial-gradient(circle at 78% 30%,#fffaf0,#fff0d4cc 40%,#ffe6c000 85%)')
		// 手前をよぎる、大きな岩を1つ。粗く描いて、ぼけて見せる
		const near = rocks.reduce((a, b) => b.round > a.round ? b : a), blur = put(stage, `position:absolute;z-index:109;left:${tall ? 42 : 62}%;bottom:102%;width:${tall ? 62 : 34}%;aspect-ratio:${near.skin.width / near.skin.height}`, 'canvas'), b = blur.getContext('2d'); blur.width = 150; blur.height = 150 * near.skin.height / near.skin.width; for (const c of near.box.children) b.drawImage(c, 0, 0, blur.width, blur.height)
		let n = 0, next = 0, passed = false
		act = () => {
			const k = over ? 1 : p * FALL, now = performance.now(), to = Math.floor(k * rocks.length), gap = over ? Math.min(GAP, 200 / (to - n)) : GAP
			for (; n < to; n++) { next = Math.max(next + gap, now); drop(rocks[n], stage, over ? Math.min(next - now, 200) : next - now, over ? .6 : rnd(1.1, 1.6)) }
			if (k > .4 && !passed) { passed = true; blur.animate([{ transform: 'none' }, { transform: `translate(-12%,${stage.clientHeight * 1.1 + blur.clientHeight * 1.4}px) rotate(48deg)` }], { duration: over ? 800 : 1500, easing: 'cubic-bezier(.35,0,.8,.7)', fill: 'both' }).onfinish = () => blur.remove() }
			shine.style.opacity = Math.max(0, 1 - k * 7); haze.style.opacity = Math.min(1, .3 + k * 1.5); leaf.style.opacity = Math.min(1, Math.max(0, k * 1.6 - .3))
		}; act()
	}
	const ready = () => { const s = document.getElementById('status'); if (s) begin(s).catch(e => console.log('読み込みの画面の絵を出せない:', e)) }
	document.getElementById('status') ? ready() : addEventListener('DOMContentLoaded', ready)
})()
