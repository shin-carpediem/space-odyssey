// 街が戻る間だけ使う見せ方 (world/rebirth.gd)。灰とかけらが、下から上へはまりながら素材に変わる。noise.gdshaderinc を先に読むこと
global uniform float rebirth; // 戻りの時計 (秒)
uniform vec3 re_dust=vec3(0.3,0.29,0.28); uniform vec3 re_light=vec3(0.3,0.25,0.18); // その街の塵と、光の色
varying vec4 re_c; varying vec3 re_p; // re_c: 組み上がりはじめ、かかる秒 (0 なら何もしない)、高さ、棟ごとの乱れ
// x: 灰の割合 (1 灰、0 元の素材)。-1 なら描かない / y: 光 / z: 1 なら、形を縁どる光の粒だけ
vec3 re_stage(vec4 c,vec3 p,float dist){
	if(c.y<=0.0) return vec3(0.0);
	float k=(rebirth-c.x)/c.y, top=max(c.z,1.0), bit=clamp(top*0.035,0.3,1.5);
	float n=hash13(floor(p/bit)+c.w*17.0)*0.45+vnoise(p/bit*0.22+c.w*5.0)*0.55, f=vnoise(p/bit*2.3);
	float d=k*1.42-clamp(p.y/top,0.0,1.0)*0.9-n*0.42-f*0.05; // 高いほど遅く、かけらごとにばらつく。水平な線にはならない
	if(d>0.0){ float raw=smoothstep(0.2,0.0,d); return vec3(raw,smoothstep(0.05,0.0,d)*0.9+raw*step(0.93,hash13(floor(p/bit*5.0)))*0.5,0.0); }
	float g=max(bit*0.9,dist*0.014); vec3 q=p/g, id=floor(q); float h=hash13(id+c.w*31.0); // 遠いほど粗い粒にして、ちらつかせない
	float hint=smoothstep(c.x-2.6,c.x-0.4,rebirth); if(h>0.07+0.22*hint*smoothstep(-1.0,0.0,d)||hint<=0.0) return vec3(-1.0);
	vec3 o=fract(q)-0.5; if(dot(o,o)>0.06*hint) return vec3(-1.0);
	return vec3(0.0,(0.9+1.6*smoothstep(0.2,1.0,sin(rebirth*(2.0+h*20.0)+h*900.0)))*hint,1.0);
}
float re_lamp(vec4 c,float rnd){ return c.y<=0.0?1.0:step(c.x+c.y*1.1+rnd*1.7,rebirth); } // 窓の明かりは、建ってから一つずつ
