// シェーダーの計算は光の量(リニア)で行う。ブラウザ用の描画方式は最後の変換をせず画面の色のまま扱うので、出入り口で直す
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 enc(vec3 c){ return pow(max(c,vec3(0.0)),vec3(0.4545)); }
vec3 enc_add(vec3 c){ return pow(max(c,vec3(0.0)),vec3(0.75)); } // 加算合成用。画面の色のまま足すと明るすぎるため控えめに
vec3 dec(vec3 c){ return pow(max(c,vec3(0.0)),vec3(2.2)); }
#else
vec3 enc(vec3 c){ return c; }
vec3 enc_add(vec3 c){ return c; }
vec3 dec(vec3 c){ return c; }
#endif
// 魔法の光。明るい空の上でも色が飛ばないよう、強く光る所ほど後ろを隠す(blend_premul_alpha と組で使う)
float veil(vec3 c){ return clamp(max(c.r,max(c.g,c.b))*0.75,0.0,0.92); }
