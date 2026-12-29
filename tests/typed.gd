extends "res://tests/base.gd"
# 裏の糸が通る関数に、型の決まらない演算がないことを調べる。エンジンは、両側の型が決まった演算だけを、番地を書き換えない命令にする。
# 型は自前で考えず、エンジンに言わせる。演算の両側の式を、写しの中で `var __p7: Tween = (式)` に入れると、数や文字などに決まっている式だけ
# 「int は入れられない」と断られる。断られなかった式は、型が決まっていない (Variant) か、物 (Object)。どちらも番地を書き換える命令になる。
# 自前で読むのは、式の切れ目と、どの関数から何を呼ぶかだけ。切れ目を読みちがえると、断る言葉が出ないので、落ちる側に倒れる。
# 裏の糸を通る関数は、WorkerThreadPool と Thread に渡した関数から、呼び先を名前でたどって決める。どのクラスのものかわからなければ、同じ名前を全部見る

const ODD := "Tween"   # 数や文字を決して入れられない型
const PREC := {"as": 1, "if": 2, "else": 2, "or": 3, "||": 3, "and": 4, "&&": 4, "not": 5, "!": 5, "in": 6, "==": 7, "!=": 7, "<": 7, ">": 7, "<=": 7, ">=": 7, "|": 8, "^": 9, "&": 10, "<<": 11, ">>": 11, "+": 12, "-": 12, "*": 13, "/": 13, "%": 13, "~": 15, "**": 16, "is": 17}
const SIGN := 14
const WHOLE := ["int", "Vector2i", "Vector3i", "Vector4i"]
const FREE := ["as", "if", "else", "or", "||", "and", "&&", "is"]   # 番地を書き換えないもの
const SETS := ["+=", "-=", "*=", "/=", "%=", "**=", "<<=", ">>=", "&=", "|=", "^="]
const STOPS := ["=", ":=", ":", ",", ";", "->", "return", "elif", "while", "for", "match", "var", "const", "when", "assert", "await"]
const HEADS := ["if", "elif", "else", "while", "for", "match", "func", "class", "get", "set"]
const OPEN := ["(", "[", "{"]
const SHUT := [")", "]", "}"]

class Code:   # 一つのファイルを読んだもの
	var path: String
	var src: String
	var t := PackedStringArray()    # 字句
	var at := PackedInt32Array()    # 字句の始まり
	var line := PackedInt32Array()
	var pair := PackedInt32Array()  # かっこの相手。かっこでなければ -1
	var start := PackedInt32Array() # その字句を含む文の、始まりの字句
	var body := PackedInt32Array()  # 文の始まりごとに、頭の「:」。なければ -1
	var home := PackedInt32Array()  # その字句を含む関数の、始まりの字句。関数の外は -1
	var defs := {}                  # 関数 (とクラスの変数) の始まりの字句 -> [名, クラスの名, func か var]
	var up := {}                    # クラスの名 -> 親の名
	func text(a: int, b: int) -> String: return src.substr(at[a], at[b] + t[b].length() - at[a])

var codes: Array[Code] = []
var defs := {}   # 名 -> [[何番めのファイル, 始まりの字句, クラスの名], …]
var vars := {}   # クラスの変数の名
var enums := {}   # enum の名。中身は整数
var classes := {}   # クラスの名 -> 親の名
var outer := {}   # クラスの名 -> 同じファイルの、外側のクラスの名
var odd: Array[String] = []

func run() -> void:
	title = "型の決まった演算"
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "ask": _answer(args[1]); return
	_add(read("見本", SAMPLE)); ask(reach())
	for i in SAMPLE.count("\n"):   # 見本の「だめ」の行だけが見つかること。この検査そのものが甘くなったら、ここで落ちる
		var l := SAMPLE.get_slice("\n", i); var want := "# だめ" in l
		check(want == odd.any(func(b: String): return b.begins_with("見本:%d " % (i + 1))), "見本の %d 行めを%s: %s" % [i + 1, "見つける" if want else "見のがす", l.strip_edges()])
	for d: Variant in [codes, defs, vars, enums, classes, outer, odd]: d.clear()
	for d in DirAccess.get_directories_at("res://"): if not d.begins_with(".") and not d in ["tests", "build"]: _load_all("res://" + d)
	var seen := reach(); var asked := ask(seen)
	print("裏の糸を通る関数 %d、演算の両側の式 %d" % [seen.size(), asked])
	if OS.has_environment("LIST"): for k: Vector3i in seen: print("  %s  ← %s" % [_name(k), seen[k]])
	check(seen.size() > 20 and asked > 200, "裏の糸を通る関数を見つける (関数 %d、式 %d)" % [seen.size(), asked])
	for b in odd: check(false, b)

func _load_all(d: String) -> void:
	for f in DirAccess.get_files_at(d):
		if not f.ends_with(".gd"): continue
		_add(read(d.path_join(f), FileAccess.get_file_as_string(d.path_join(f))))
	for s in DirAccess.get_directories_at(d): _load_all(d.path_join(s))

func _add(c: Code) -> void:
	codes.append(c); classes.merge(c.up)
	for k: String in c.up: outer[k] = c.up.keys()[0]
	for i: int in c.defs: defs.get_or_add(c.defs[i][0], []).append([codes.size() - 1, i, c.defs[i][1]])
	for i in c.t.size() - 1:
		if c.t[i] == "enum": enums[c.t[i + 1]] = true
		if c.t[i] == "var" and (c.home[i] < 0 or c.defs[c.home[i]][2] == "var"): vars[c.t[i + 1]] = true

const SAMPLE := """extends Node
class Base:
	var n := 2
	func deep(d: Dictionary) -> float: return n * 2.0
class Leaf extends Base:
	var seen = 3
	var twice = seen * 2 # だめ
	var half: float:
		get: return seen / 2.0 # だめ
	func _init(a: Array) -> void: n += a[0] # だめ
	func deep(d: Dictionary) -> float: return d.x * 2.0 # だめ
enum Kind {A, B}
var bag := {}
var hook: Callable
func begin() -> void: WorkerThreadPool.add_task(_work.bind(1))
func begin_inline() -> void: WorkerThreadPool.add_task(func(): print(bag.a + 1)) # だめ
func begin_hidden(what: Callable) -> void: WorkerThreadPool.add_task(what) # だめ
func only_main(d: Dictionary) -> float: return d.x + 1
func _work(k: int, more = k + 1, less = bag.a - 1) -> void: # だめ
	var a := [1, 2]; var f: Array[float] = [1.0]; var weak = 5; var node: Node = null; var e := Kind.A
	print(-k * 2 + f[0], k in a, not k in [1], "%d" % k, e == Kind.B, k == null, 7 / 2.0, (1 << 3) / 2)
	print(a[0] + 1) # だめ
	print(k * -a[0]) # だめ
	print(weak < 3) # だめ
	print(node == null) # だめ
	print(not node) # だめ
	print(k % 2) # だめ
	k %= 2 # だめ
	k /= 2 # だめ
	print("%d" % a[0]) # だめ
	print(bag.x in [1]) # だめ
	if k > 1: k += 1
	elif bag.x > 1: k += 1 # だめ
	else: k += a[0] # だめ
	for x in a: print(x - 1) # だめ
	for x: int in a: print(x - 1)
	while k < 3 and bag.x: k += 1
	print(a.map(func(x): return x + 1), k + 1) # だめ
	print(a.map(func(x: int): return x + 1), k + 1)
	print(a.map(func(x: int):
		var y: int = bag.x
		return x + y
	), k + 1)
	print(a.map(func(x: int):
		var y = bag.x
		return x + y # だめ
	), k + 1)
	print(k + 1 if bag.x else k - 1, (bag.x as int) + 1, int(bag.x) + 1, k is int == true)
	match k:
		1 when bag.x > 1: print(k + 1) # だめ
		2: print(a[0] + 1) # だめ
		_: print(k + 1)
	match bag.x: # だめ
		_: pass
	hook.call()
	self.hook.call() # だめ
	var b: Base = Leaf.new([1]); print(b.deep(bag), Leaf.new([1]).half)
	call("_by_name", bag)
func _by_name(d: Dictionary) -> void:
	d.x += 1 # だめ
	d["x"].y = \
		d.z * 2 # だめ
"""

# --- 読む ---
static var _lex := RegEx.create_from_string(r'(?s)#[^\n]*|\\\r?\n|[&^r]?"""(?:\\.|[^\\])*?"""|[&^r]?"(?:\\.|[^"\\])*"|[&^r]?\x27(?:\\.|[^\x27\\])*\x27|0[xb][\da-fA-F_]+|(?:\d[\d_]*\.?[\d_]*|\.\d[\d_]*)(?:[eE][+-]?\d+)?|[^\W\d]\w*|\*\*=|<<=|>>=|\.\.\.|\*\*|<<|>>|:=|->|==|!=|<=|>=|&&|\|\||[-+*/%&|^]=|\n[ \t]*|\S')

# 字句に分け、文と関数とクラスの切れ目を付ける
static func read(path: String, src: String) -> Code:
	var c := Code.new(); c.path = path; c.src = src
	var lead := {0: 0}; var row := 1   # lead: 行の頭の字句 -> 字下げ
	for m in _lex.search_all(c.src):
		var s := m.get_string()
		if s[0] == "\n": lead[c.t.size()] = s.length() - 1
		elif s[0] != "#" and s[0] != "\\": c.t.append(s); c.at.append(m.get_start()); c.line.append(row)
		row += s.count("\n")
	c.t.append(";"); c.at.append(src.length()); c.line.append(row)   # 終わりの印
	var n := c.t.size()
	for a: PackedInt32Array in [c.pair, c.start, c.body, c.home]: a.resize(n); a.fill(-1)
	var deep := []; var stmt := 0; var wait := false; var inner := false; var fresh := false   # 開いたかっこ [番号, 外の stmt, wait, inner] / wait: 頭の「:」を待つ / inner: かっこの中の、ラムダの体
	var klass := [[path.get_file(), -1]]; var home := -1; var home_in := -1; var arms := []   # klass: [名, 字下げ] / arms: match の [字下げ, 枝の字下げ]
	c.up[klass[0][0]] = ""
	for i in n:
		var s := c.t[i]
		if lead.has(i) and (deep.is_empty() or inner): fresh = true
		if fresh and not s in SHUT:
			fresh = false; stmt = i; wait = s in HEADS or s == "static" and c.t[i + 1] == "func"
			if lead.has(i):
				var tab: int = lead[i]
				while arms and tab <= arms[-1][0]: arms.pop_back()
				if arms and (arms[-1][1] < 0 or tab == arms[-1][1]): arms[-1][1] = tab; wait = true
				if s == "match": arms.append([tab, -1])
				if deep.is_empty():
					while tab <= klass[-1][1]: klass.pop_back()
					if tab <= home_in: home = -1; home_in = -1
					if home < 0:
						var j := i
						while c.t[j] == "@": j += 2
						if c.t[j] == "static" and c.t[j + 1] == "func": j += 1
						if c.t[j] in ["func", "var"]: home = i; home_in = tab; c.defs[i] = [c.t[j + 1], klass[-1][0], c.t[j]]
						elif s == "class": klass.append([c.t[i + 1], tab]); c.up[c.t[i + 1]] = c.t[i + 3] if c.t[i + 2] == "extends" else ""
						elif s == "class_name": c.up = {c.t[i + 1]: c.up[klass[0][0]]}; klass[0][0] = c.t[i + 1]
						if "extends" in [s, c.t[i + 2] if s == "class_name" else ""]: c.up[klass[0][0]] = c.t[i + (1 if s == "extends" else 3)]
		elif s == "func": wait = true
		c.start[i] = stmt; c.home[i] = home
		if s in OPEN: deep.append([i, stmt, wait, inner]); wait = false; inner = false
		elif s in SHUT: var d: Array = deep.pop_back(); c.pair[i] = d[0]; c.pair[d[0]] = i; stmt = d[1]; wait = d[2]; inner = d[3]; c.start[i] = stmt; fresh = false
		elif s == "," and inner: inner = false; stmt = deep[-1][1]
		elif s == ";": fresh = true
		elif s == ":" and wait and c.t[i - 2] != "for": wait = false; fresh = true; inner = not deep.is_empty(); c.body[stmt] = i
	return c

func _name(k: Vector3i) -> String: var c := codes[k.x]; var h := c.home[k.y]; return "%s:%d %s" % [c.path.trim_prefix("res://"), c.line[k.y], c.defs[h][0] if h >= 0 else ""]

# --- たどる ---
# 裏の糸を通る所。Vector3i(何番めのファイル, 始まり, 終わりの字句) -> どこから来たか
func reach() -> Dictionary:
	var seen := {}; var todo: Array[Vector3i] = []; var add := func(k: Vector3i, from: String) -> void: if not seen.has(k): seen[k] = from; todo.append(k)
	for n in codes.size():
		var c := codes[n]
		for i in c.t.size() - 2:   # 入口
			if not (c.t[i] == "." and c.t[i + 2] == "(" and (c.t[i + 1] in ["add_task", "add_group_task"] or c.t[i + 1] == "start" and "Thread" in c.t)): continue
			var k := Vector3i(n, i + 3, c.pair[i + 2] - 1); var to := _calls(k)
			if "func" in c.t.slice(k.y, k.z + 1): add.call(k, "入口"); continue
			for q in to: add.call(q, "入口 " + _name(k))
			if to.is_empty(): odd.append("%s: 裏の糸に渡す関数が読めない。関数の名かラムダを、その場に書く: %s" % [_name(k), c.text(k.y, k.z)])
	while todo: var k: Vector3i = todo.pop_back(); for q in _calls(k): add.call(q, _name(k))
	return seen

func _calls(k: Vector3i) -> Array[Vector3i]:
	var c := codes[k.x]; var out: Array[Vector3i] = []; var mine: String = c.defs[c.home[k.y]][1] if c.home[k.y] >= 0 else c.up.keys()[0]
	for i in range(k.y, k.z + 1):
		var s := c.t[i]; var dot := i > 0 and c.t[i - 1] == "."; var who := ""   # who: クラスの名。空なら、どのクラスかわからない
		if i > 0 and c.t[i - 1] in ["func", "var", "for"]: continue
		if not dot:
			who = mine
			if c.t[i + 1] != "(" and range(k.y, i).any(func(j: int): return c.t[j + 1] == s and (c.t[j] in ["var", "for"] or c.t[j] in ["(", ","] and c.t[j + 2] == ":")): continue   # 同じ名の、その場の変数か引数
		elif i > 1 and (i == 2 or c.t[i - 3] != "."): who = mine if c.t[i - 2] in ["self", "super"] else c.t[i - 2] if classes.has(c.t[i - 2]) else ""
		if s[0] in "\"&" and i > 1 and c.t[i - 1] == "(" and c.t[i - 2] in ["call", "callv", "call_deferred"]: s = s.trim_prefix("&").trim_prefix("\"").trim_suffix("\""); who = ""
		if s == "new" and dot and who:   # 作ると、_init と、クラスの変数の初めの値も走る
			for name: String in defs: for d: Array in defs[name]: if d[2] in _line(who) and (name == "_init" or codes[d[0]].defs[d[1]][2] == "var"): out.append(_range(d))
		if dot and s in ["call", "callv"] and c.t[i - 2] in SHUT + ["self"] or dot and s in ["call", "callv"] and i > 2 and c.t[i - 3] == ".": odd.append("%s: 呼び先が読めない: %s" % [_name(Vector3i(k.x, i, i)), c.text(c.start[i], i)])
		for d: Array in defs.get(s, []):
			var p := codes[d[0]]; var r := _range(d)
			if (not who or d[2] in _line(who)) and (range(r.y, r.z + 1).any(func(j: int): return p.start[j] == j and p.t[j] in ["get", "set"]) if p.defs[d[1]][2] == "var" else who or c.t[i + 1] == "(" or not vars.has(s)): out.append(r)   # 変数は、get や set を持つものだけ。a.tree のように呼んでいないものは、同じ名の変数がどこかにあれば変数とみなす
	return out

func _range(d: Array) -> Vector3i:
	var c := codes[d[0]]; var j: int = d[1]
	while j + 1 < c.t.size() and c.home[j + 1] == d[1]: j += 1
	return Vector3i(d[0], d[1], j)

# そのクラスと、親と、子と、外側のクラス
func _line(who: String) -> Array:
	var out := _over(who)
	for k: String in classes: if who in _over(k) and not k in out: out.append(k)
	return out + ([outer[who]] if outer.has(who) else [])
func _over(who: String) -> Array:
	var out := []
	while classes.has(who) and not who in out: out.append(who); who = classes[who]
	return out

# --- エンジンに尋ねる ---
# 演算の両側の式を集めて尋ね、だめだったものを odd に足す。返すのは尋ねた式の数
func ask(seen: Dictionary) -> int:
	var dir := OS.get_user_data_dir().path_join("typed-%d" % OS.get_process_id()); DirAccess.make_dir_recursive_absolute(dir)
	var asks := []; var loose := {}; var put := {}   # asks: [ファイル, 式の始まりと終わり, 演算] / loose: 割り算のうち、走る時に計算するもの / put: ファイル -> {文の始まり: 差し込む文}
	for k: Vector3i in seen:
		var c := codes[k.x]
		for i in range(k.y, k.z + 1):
			var sides := operands(c, i, k)
			if sides.is_empty(): continue
			var spot := c.start[i]
			if c.body[spot] >= i and not c.t[spot] in ["if", "for", "while", "match"]: spot = c.body[spot] + 1   # elif の条件や引数の初めの値は、その体の頭で尋ねる
			for side: Vector2i in sides:
				put.get_or_add(k.x, {}).get_or_add(spot, []).append("var __p%d: %s = (%s); " % [asks.size(), ODD, c.text(side.x, side.y) if side.x <= side.y else ""])
				asks.append([k.x, side, i])
			if c.t[i] in ["/", "%"]: put[k.x][spot].append("const __c%d = (%s); " % [asks.size() - 1, c.text(sides[0].x, sides[1].y)])   # 数だけの割り算は、読む時に済むので数えない
			elif c.t[i] in ["/=", "%="]: loose[asks.size() - 1] = true
	for n: int in put:
		var c := codes[n]; var src := c.src; var spots: Array = put[n].keys(); spots.sort(); spots.reverse()
		for p: int in spots: src = src.insert(c.at[p], "".join(put[n][p]))
		FileAccess.open(dir.path_join("%d.txt" % n), FileAccess.WRITE).store_string(RegEx.create_from_string(r"(?m)^class_name \w+[ \t]*").sub(src, ""))
	var said := []; OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", "tests/typed.gd", "--", "ask", dir], said, true)
	for f in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	var known := {}; var plain := range(1, TYPE_MAX).filter(func(t: int): return t != TYPE_OBJECT).map(func(t: int): return type_string(t))
	for m in RegEx.create_from_string(r'Cannot assign a value of type (.+?) to variable "__p(\d+)"').search_all(said[0]): known[int(m.get_string(2))] = m.get_string(1).get_slice("[", 0)
	for m in RegEx.create_from_string(r'constant "__c(\d+)" isn\x27t a constant').search_all(said[0]): loose[int(m.get_string(1))] = true
	if known.is_empty(): odd.append("エンジンが答えない: " + said[0].right(2000))
	for n in asks.size():
		var a: Array = asks[n]; var c := codes[a[0]]; var side: Vector2i = a[1]; var type: String = known.get(n, "")
		if not type in plain and not enums.has(type.get_slice(".", type.count("."))) and c.text(side.x, side.y) != "null": odd.append("%s: 「%s」の片側の型が決まっていない%s: %s" % [_name(Vector3i(a[0], a[2], 0)), c.t[a[2]], " (%s)" % type if type else "", c.text(side.x, side.y)])
		elif loose.has(n) and type in WHOLE and known.get(n - 1, "") in WHOLE: odd.append("%s: 整数どうしの「%s」は、公開版では型が決まっていても番地を書き換える: %s" % [_name(Vector3i(a[0], a[2], 0)), c.t[a[2]], c.text(asks[n - 1][1].x, side.y)])
	return asks.size()

# i 番めの字句が番地を書き換えうる演算なら、両側 (前に付くものは後ろだけ) の式の [始まり, 終わり] を返す
static func operands(c: Code, i: int, k: Vector3i) -> Array[Vector2i]:
	var s := c.t[i]; var none: Array[Vector2i] = []
	if s == "match" and c.start[i] == i: return [Vector2i(i + 1, c.body[i] - 1)]
	if not (PREC.has(s) or s in SETS) or s in FREE or c.t[i - 1] == ".": return none
	if s == "in" and c.t[c.start[i]] == "for" and c.pair.slice(c.start[i], i).count(-1) == i - c.start[i] and not "in" in c.t.slice(c.start[i], i): return none   # for x in … の in
	var ahead := _ahead(c, i)
	if s == "not" and (c.t[i + 1] == "in" or c.t[i - 1] == "is"): return none
	var p: int = SIGN if ahead and s in ["-", "+"] else PREC.get(s, 0)
	var b := i + 1
	while b < k.z and _ahead(c, b): b += 1
	while true:   # 後ろへ、弱い演算か切れ目まで
		if c.pair[b] > b: b = c.pair[b]
		if b >= k.z or c.start[b + 1] == b + 1 or c.t[b + 1] in SHUT or c.t[b + 1] in STOPS or _prec(c, b + 1) <= p: break
		b += 1
		if PREC.has(c.t[b]) and c.t[b - 1] != ".": while _ahead(c, b + 1): b += 1
	if ahead: return [Vector2i(i + 1, b)]
	var a := i - (2 if s == "in" and c.t[i - 1] == "not" else 1); var e := a
	while true:   # 前へ
		if c.pair[a] >= 0 and c.pair[a] < a: a = c.pair[a]
		if a <= c.start[i] or c.t[a - 1] in OPEN or c.t[a - 1] in STOPS or _prec(c, a - 1) < p or a - 1 == c.start[i] and c.t[a - 1] == "if": break
		a -= 1
	return [Vector2i(a, e), Vector2i(i + 1, b)]

# 前に付く演算 (-x、not x) か
static func _ahead(c: Code, i: int) -> bool:
	var q := c.t[i - 1]
	return c.t[i] in ["not", "!", "~"] or c.t[i] in ["-", "+"] and (c.start[i] == i or q in OPEN or q in STOPS or q in SETS or PREC.has(q) and c.t[i - 2] != "." or q in ["if", "in"])
static func _prec(c: Code, i: int) -> int:
	if c.t[i - 1] == ".": return 99
	if c.t[i] == "not" and c.t[i + 1] == "in": return 6
	return 0 if c.t[i] in SETS else SIGN if c.t[i] in ["-", "+"] and _ahead(c, i) else PREC.get(c.t[i], 99)

# 写しをエンジンに読ませる。答えは、エンジンが出す誤りの言葉
func _answer(dir: String) -> void:
	for f in DirAccess.get_files_at(dir): var s := GDScript.new(); s.source_code = FileAccess.get_file_as_string(dir.path_join(f)); s.reload()
