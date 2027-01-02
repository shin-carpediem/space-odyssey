# 読み込みを縮める仕掛け

`export_presets.cfg` の `html/head_include` にある JavaScript が、3D の描き方 (シェーダー) を組み立てる時間を減らします。公開用と確認用に、同じ物が入っています。仕掛けだけの検査は `node tests/web/lean.mjs`、全体の検査は `tests/web/run.sh` です。

## 1. 使わない描き方を、空にする

Godot は、シェーダー1つにつき、一度も描かない「既定の版」を4つ余分に組み立てます。それを空の中身に替えます。

- 既定の版と形がぴったり同じで、Godot が 4.8 の時だけ働きます。違えば、元のまま組み立てます。
- 空にした物が描かれると、画面に出ず、コンソールに誤りが出て、`tests/web/run.sh` が落ちます。ブラウザに印 (`lean-off`) が残り、次に開いた時からは仕掛けを使いません。
- 「手もとの灯りが届かない物」専用の版も、`DISABLE_LIGHT_SPOT` と `DISABLE_LIGHT_OMNI` の行を抜いて、なくします。石室で灯りが初めて点いた時に、止まるのを防ぎます。

**Godot の版を上げる時**は、`tests/data.gd` が落ちます。次を確かめてから、JavaScript の中の版の番号を直します。

1. Godot の元のコードの `drivers/gles3/shaders/scene.glsl` の `#[specializations]` で、`true` なのが今と同じ4つか。違えば `BARE` を直す。
2. 同じく `drivers/gles3/rasterizer_scene_gles3.cpp` で、光の焼き付け (lightmap) を使わない物に、必ず `DISABLE_LIGHTMAP` が付くか。
3. 同じファイルで、灯りの数が、物ごとにいつも渡されているか。
4. `tests/web/run.sh` で、空にした数が1以上、描かれた回数が0か。
5. `LEAN_BREAK=1 tests/web/run.sh` で、わざと描かせると落ちるか。

光の焼き付け (LightmapGI) を使い始める時は、この仕掛けを外します。

## 2. 始まりに使う描き方を、先に組み立てる

`web/first.gz` は、始まりに必ず使うシェーダーの文を集めた表です。エンジンとデータを受け取っている間に、ブラウザが裏で組み立て、Godot が同じ文を持ってきた時に渡します。1字でも違えば渡さないので、表が古くても絵は変わらず、読み込みが少し長くなるだけです。書き出しに入れるのは `addons/first` です。

- Safari と iPhone は、描画の側が15秒返事をしないと止まります。だから、同時に頼むのは8組までにし、頼み終わるまでデータを Godot に渡しません。30秒に1組もできなければ、あきらめて始めます。
- それでも画面を失った時は、1度だけ、先に頼まずに読み直します。

**表を作り直す**のは、`tests/web/run.sh` が不合格を出した時だけです。

```sh
tests/web/run.sh
node build/webtest/first.mjs build/web
tests/web/run.sh   # もう一度通す
```

`web/first.gz` が `main` とぶつかったら、どちらも選ばず、`main` に載せ直した版から作り直します。この仕掛けは、これ以上広げません。
