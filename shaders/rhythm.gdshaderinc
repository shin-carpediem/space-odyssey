// 番人の模様の拍。どの番人も、この点き方に自分の模様をつなぐだけでよい (拍は life/ward_arts.gd の beat が決める)
// 使い方: 同じ形を n 個並べ、i 番目 (0 から。点く順) の明るさに rung(i,n) を掛ける
uniform vec2 lit=vec2(0.0); // 点いている所の、始まりと終わり。並び全体を 0〜1 とする
float rung(float i,float n){ float h=(i+0.5)/n, e=0.4/n; return smoothstep(lit.x-e,lit.x+e,h)*(1.0-smoothstep(lit.y-e,lit.y+e,h)); }
