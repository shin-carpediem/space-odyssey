# 残した部品と、なくした物

旅ができるのは地球だけです。前に行けた、ほかの星の物は、残した部品と、なくした物に分かれます。

## 残した部品

ゲームには出ません。地球の中の場所で使うために残してあります。形と動きは、テストの中でだけ、もとの星の上に立てて確かめます (`tests/play.gd` の `remade`)。

| 部品 | 場所 |
|---|---|
| 街3つ: 澄園 (近未来)、宵塔 (電脳)、煤町 (蒸気) | `world/town.gd`、`world/themes.gd` の `TOWNS`、道の網は `world/wide.py` |
| 野の大きな異物: ほどけかけた輪、ずれつづける立方体、噛み合う大歯車、逆さの神殿、歩みを止めたもの、昇る石 | `world/marvels.gd`。どれを立てるかは `Body.odd` |
| 野に転がる小さな物 | `world/oddity.gd` |
| 地面の模様: 光る段丘、黒曜石の六角、歯車の化石、水晶 | `shaders/alien.gdshaderinc`、`shaders/gem_ground.gdshaderinc`。`Shape.variant("terrain", "ELSE")` だけが読む |
| 空の現象: 光の弧、流れる信号、大歯車 | `shaders/sky.gdshader` の `omen` |
| 音: `steam`、`machine`、`crystal` (なくした音の式も残る) | `sound/make.py` |
| 水晶の大地 | `world/gem.gd`、`shaders/gem*.gdshader*`、面の模様は `world/facets.py` |

## なくした物

種類ごとに一つのコミットです。`git show <番号>` で中身を見て、`git revert <番号>` で戻せます。あとの変更とぶつかった所 (`world/galaxy.gd` やテストなど) は、手で合わせます。

- `4ec380a5` エウロパの空の砕けた月と、かけらの帯
- `c6ef3753` モンスターの姿8つと、その体に付く物
- `ab2ec970` 音 (future・cyber・ancient・colony) と、鳴らす仕組み
- `763f0c2e` 街5つ (鋼区・灰窪・金柱・白原・紫線) と、その建物・せりふ・乗り物、水星・月・ガニメデの性質
- `3fb0fee1` 古代遺構と、その地ならし、空気のない星の石の縁の光
- `65dfbe24` 動物 (machine・colony・ancient・crystal の表)
- `29c7c6cc` 空の現象3つ (天球儀・骨組み・虹の暈)
- `cbb39da9` 地面の模様2つ (水星の鋼板と回路、ガニメデの金の筋の大理石)
- `cd65c481` 木星・土星・天王星・海王星とブラックホールの球を作るコード
- `5cb318c2` 星の獣4種 (冥星鎌・氷星嵐・創星輪・虚星渦)

ほかの星で壊した物の記録は、前のセーブから消さずに持ち続けます (`tests/save.gd` の「なくした星の記録」)。
