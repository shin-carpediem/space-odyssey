// 光の街 (world/lumen.gd)。地は真っ黒で、光は線と面だけ。灯りの波が、まん中の塔から外へゆっくり渡る。座標は、どれも別世界の節の座標
uniform vec3 heart=vec3(0.0); // まん中の塔の足もと
uniform float front=1e5; uniform float gap=900.0; // 波の先までの隔たり (m) と、波どうしの間
uniform vec4 feet=vec4(0.0,-99.0,0.0,0.0); // 人の足もとと、灯りの届く半径
uniform mat4 home; uniform float round_=7400.0; // 世界から、節の座標へ / 星の中心から、水の面までの隔たり
float high(vec3 w){ return w.y+dot(w.xz,w.xz)/(2.0*round_); } // 水の面からの高さ。水は、星の丸みに沿う
const vec3 PINK=vec3(1.0,0.055,0.40); const vec3 CYAN=vec3(0.045,0.60,0.85); const vec3 WARN=vec3(1.0,0.26,0.03); // WARN: 攻めが来る所の枠
// 線。遠くでは細らせず、淡くする。画素より細い線は、ちらつくので、幅を画素に合わせる
float ln(float x,float w,float a){ return smoothstep(w+a,w,abs(x))*clamp(w*3.0/(w+a),0.38,1.0); }
// 灯りの波。x: 照らされている度合い / y: 波の先のすぐ後ろ
vec2 wave(vec3 w){ float x=front-distance(w.xz,heart.xz), r=mod(x,gap); return x<0.0?vec2(0.0):vec2(smoothstep(0.0,9.0,r)*(1.0-smoothstep(gap*0.68,gap*0.94,r)),exp(-r*0.09)); }
float near_feet(vec3 w){ return smoothstep(feet.w,feet.w*0.55,distance(w,feet.xyz)); }
// 遠くの、湿った靄。街のあかりを含んで、うっすら桃色に濁る。黒い塔は、この手前に影になって重なる
vec3 damp(vec3 dir,float dist){ float k=1.0-exp(-dist*0.0042); return mix(PINK,vec3(0.30,0.10,0.85),0.35)*k*(0.18*exp(-max(dir.y,0.0)*6.5)+0.022); }
// 暗い所は、画面の調子合わせ (heavens.gd の FILMIC と adjustment_contrast) でつぶれるので、暗い側だけ先に持ち上げる
// 桃色は、暗くなると赤だけが残って赤黒くなるので、暗い側ほど紫へ寄せる
vec3 lift(vec3 o){ float m=max(o.r,max(o.g,o.b)); o.b=max(o.b,o.r*mix(0.95,0.45,smoothstep(0.02,0.55,m))); return o*(1.0+1.1*exp(-m*14.0)*smoothstep(0.0,0.004,m)); }
