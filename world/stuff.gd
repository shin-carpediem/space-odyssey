class_name Stuff
# 閉じた場所の、床の材。中だけの技 (magic/close.gd) が、足もとから持ち上げ、はがし、砕く物は、どれもこの材で見せる
# 新しい場所では、Cave に一行足す: c.stuff = Stuff.new({...})。足さなければ、ふつうの岩になる。色は光の量 (リニア) で書く
var base := Vector3(.16, .145, .125)     # 長く外に出ていた面
var cut := Vector3(.34, .31, .27)        # 割れたばかりの面
var high := Vector3(.62, .66, .72); var low := Vector3(.10, .11, .14)   # 上から、下からの明かり
var key := Vector3(.55, .50, .42)        # 斜め上からの、いちばん強い明かり
var glint := 0.0                         # 0 石 〜 1 中まで光を通す結晶
var hall := false                        # 石室の明かり (crypt.gdshaderinc) で照らす
var spring := .42                        # 床で跳ね返る強さ
var tone := 1.0                          # 当たる音の高さ
var tile := Vector2(2.0, 1.6)            # 敷石一枚の大きさ (m)。石室は、床の割り付けと同じにしてある
var loose := false                       # 砂のように崩れる床。石は跳ねず、ひと続きの畝が輪になって進み、後ろに風紋が残る
var borrow := 1.0                        # 持ち上がる床の表と、跡の色を、いま画面に写っている床から取る割合。1 なら、色を書かなくても、その場所の床に合う
var square := false                      # 床が、切りそろえた敷石や板か。でなければ、不ぞろいの多角形に割れる
var line := Vector3.ZERO                 # 割れ口が自分で放つ光。光の街の黒い水のように、明かりの当たらない所で使う
func _init(q := {}) -> void: for k: String in q: set(k, q[k])
static func hash13(q: Vector3) -> float: var a := Vector3(fposmod(q.x * .1031, 1), fposmod(q.y * .1031, 1), fposmod(q.z * .1031, 1)); a += Vector3.ONE * a.dot(Vector3(a.z, a.y, a.x) + Vector3.ONE * 31.32); return fposmod((a.x + a.y) * a.z, 1)   # noise.gdshaderinc と同じ
func look() -> Dictionary: return {"base": base, "cut": cut, "high": high, "low": low, "key": key, "glint": glint, "hall": hall, "spring": spring, "loose": loose, "line": line, "borrow": borrow, "square": square, "tile": tile}
func scar() -> Vector3: return line if line != Vector3.ZERO else cut   # 切り跡の色
