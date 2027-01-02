# 開発の手引き

細かい仕組みは、各ファイルの頭のコメントにあります。ここには、どこを見るかと、忘れると困る事だけを書きます。

## フォルダ

| フォルダ | 受け持ち | はじめに見る所 |
|---|---|---|
| `core/` | 司令塔、操作、セーブ、地図での移動 | `main.gd` |
| `world/` | 地形、街、遺構、名所、空、別世界、壊れた跡 | `planet.gd`、`whorl.gd` (大陸の設計図) |
| `life/` | 動物、住人、モンスター | `species.gd`、`monsters.gd`、`denizen.gd` (決まった場所に棲む相手) |
| `player/` | 鳥と徒歩 | `bird.gd`、`walker.gd` |
| `magic/` | 技、守りの円 | `magic.gd`、`close.gd` (閉じた場所の技) |
| `sound/` | 音と曲、それを作る道具 | `sound.gd`、`music.gd` |
| `ui/` | 画面の表示、地図、触るボタン | `hud.gd` |
| `creatures/` | 生き物の体と、それを作る道具 | `make.py`、`earth/animals.py` |
| `shaders/` | 描き方 | |
| `tests/` | テスト、撮影 (`shot/`)、Web 版の検査 (`web/`) | `run.sh` |

コードの中の名は、画面に出る名と違います。街と名所は実在の名のままで、対応は `world/names.gd` にあります。

## 守ること

- **セーブの形**を変えたら、`core/progress.gd` の `VERSION` を上げます。地面の形を変えた時も、木・岩・穴の記録が合わなくなるので上げます。
- **裏の糸** (`WorkerThreadPool`) で走る関数では、演算の両側の型を決めます (`for kind: String in …`、`float(d.x)`、`Array[float]`)。整数どうしの `/` と `%` も使わず、`posmod` などで書きます。守らないと、エンジンごと落ちることがあります。`tests/run.sh typed threads` が調べます。
- **大地や街に効く技**は、必ず `magic/force.gd` を通します。守りの円に囲まれた街で、そこで止まります。
- **画面に数字と、実在の地名を出しません**。`tests/run.sh show names` が調べます。
- **風の波の式**は、`sound/sound.gd` の `lean` と `shaders/leaf.gdshader` の2か所にあります。片方を変えたら、もう片方も変えます。

## 物を足す

| 足す物 | 書く所 |
|---|---|
| 生き物 | `life/species.gd` の `TABLE`。地球の動物は、加えて `creatures/earth/animals.py` に体、`life/pelt.gd` の `LOOK` に毛並みと目 |
| モンスター | `life/monsters.gd` の `KINDS`、`COAT`、`GROW` と、`creatures/make.py` に体 |
| モンスターの出る場所、土地ごとの姿 | `life/haunts.gd` の `PLACES`、`FORMS`。体に付く物は `life/bits.gd` |
| 洞窟などに棲む相手 | `life/denizen.gd` を継ぎ、`Planet.dwellers` に空洞と一緒に入れる。方角の矢印は、ひとりでに出る。継がない相手は `lead()` を書く (手本は `life/ward.gd`) |
| 登場の場面 | `core/intro.gd` の `SCENES`。手本は `life/intro_ice.gd` |
| 技 | `magic/magic.gd` の `spells` と、効果の関数。見た目の部品は `magic/fx.gd` |
| 閉じた場所の床の材 | `Cave` を作る所で `stuff = Stuff.new({…})` |
| 文明の見た目 | `world/themes.gd` の `INFO` と `build()` |
| 操作 | `core/controls.gd` の `MAP` |
| テスト | `tests/` に書き、`tests/run.sh` の `all` に名を足す |

## 作り直す

`.bin`、`.res`、`.glb`、絵、音は、道具で作った物です。命令は、各道具 (`*.py`、`*_bake.gd`) の頭に書いてあります。頭に全文のない2つは、次のとおりです。

```sh
uv run --with numpy --with scikit-image --with fast-simplification python creatures/make.py creatures
uv run --with numpy --with scipy --with scikit-image --with fast-simplification --with xatlas --with pillow python creatures/earth/animals.py
```

- **大陸** (`world/whorl.gd`) を変えたら、`world/whorl.py`、`world/ridges.py`、`world/lava_bake.gd`、`world/redwoods_bake.gd` の順に動かします。石柱の立つ地面が変わった時は、`world/pillars_bake.gd` も動かします。
- **体** (`creatures/make.py`) を作り直したら、`creatures/perch.py` も動かします。
- **新しい曲**は、`sound/songs.py` で作り、`godot --headless --path . --import` で取り込ませ、もう一度作ります。二度めで、繰り返す範囲が入ります。鳴らす場所は、遺構なら `sound/music.gd` の `GUARD`、洞窟なら `Cave.song` です。

## 音の大きさ

| 変える物 | 場所 |
|---|---|
| 環境音と足音の全体 | `sound/sound.gd` の `AROUND` と `STEPS`。両方を動かす時は、`default_bus_layout.tres` の `ceiling_db` も同じだけ |
| 場面ごと、閉じた場所ごと | `sound/sound.gd` の `_listen` と `ROOMS` |
| 曲、技 | `sound/music.gd` と `sound/spells.gd` の `LEVEL` |

技の音の鳴る時刻は、`magic/arcana.gd` の `_say` の行にあります。隕石と再生だけは、`magic/magic.gd` が時刻表を渡します。

## 確かめる

テストは見た目を見ません。見た目を変えたら、撮って目で見ます。撮影とテストは、同時に二つ動かしません。

| 見る物 | 命令 |
|---|---|
| モンスターの一覧 | `tests/shot/run.sh monsters` |
| 守りの円 | `ARGS='SPELL=万剣降臨' tests/shot/run.sh haven` (`HIGH=400` 上空、`FAR=90` 縁からの隔たり) |
| 遺構の番人の光 (`shaders/ward.gdshader` を変えた時) | `tests/shot/run.sh wards 400` |
| 滝 | `ARGS='QUICK=1&ONLY=岸,真下' tests/shot/run.sh falls 200` |
| 地球の動物 | `ARGS='KIND=bear&VIEW=顔,全身' tests/shot/run.sh pelts` |
| 画面の表示 | `ARGS='PART=巨神' tests/shot/run.sh quiet` |
| 空からの眺め | `tests/shot/run.sh loft` |
| **重さ** (スマホの画面で) | `UNCAP=1 PHONE=1 ARGS='TOUCH=1' tests/shot/run.sh weight` (巨体)、`… herd` (群れ)。守りの円は `ARGS='TOUCH=1&WEIGHT=1' … haven` |
| 名所の登り下り、一か所だけ | `CLIMB=氷河 tests/run.sh climb` |
| 閉じた場所の中、一か所だけ | `CAVE=canyon tests/run.sh indoors` (`crystal_hall`、`gears`、`lumen`、`遺構` も) |
| 音 | `SCENE=forest OUT=/tmp godot --headless --audio-driver CoreAudio --path . -s tests/shot/sound.gd` |

枝にプッシュすると、GitHub がテストを6つに分けて走らせます。`tests (0)` は、変えたスイートだけを先に走らせる組です。
