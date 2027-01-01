// 浮いた街の別世界 (world/aloft.gd) の空と光。上と下に同じ空があり、光は真横から来る。影は作らず、面の向きだけで明るさが決まる
#include "noise.gdshaderinc"
uniform mat3 turn; // 世界の向きから、別世界の向きへ
uniform sampler2D clouds:filter_linear,repeat_disable; // 空の半分の雲 [濃さ, 日の当たり方]。初めに一度だけ描く (aloft_bake.gdshader)
uniform sampler2D tile:filter_linear,repeat_enable; // 割れた板 [継ぎ目までの隔たり, 板の番号, 粗い模様, 細かい模様]。板は一周に 16 枚
const vec3 SUN=vec3(-0.845,0.05,-0.532);
vec3 heaven(vec3 d,float fine){
	float y=abs(d.y), s=dot(d,SUN), side=s*0.5+0.5;
	vec3 far=mix(vec3(0.34,0.50,0.70),vec3(0.90,0.79,0.66),smoothstep(0.05,0.95,side)), top=mix(vec3(0.08,0.20,0.41),vec3(0.38,0.56,0.76),side), c=mix(far,top,smoothstep(0.0,0.85,pow(y,0.75)));
	vec2 k=textureLod(clouds,d.xz/(1.0+y)*0.49+0.5,0.0).rg;
	float e=(textureLod(tile,d.xz/(y+0.12)*0.26,0.0).b*0.45+textureLod(tile,d.xz/(y+0.12)*0.11,0.0).a*0.55-0.5)*smoothstep(0.06,0.30,y); k=clamp(k+vec2(k.r*(1.0-k.r)*5.0+0.12*k.r,0.45)*e,0.0,1.0); // 縁のほつれ。絵の細かさより細かい所
	vec3 white=mix(mix(vec3(0.44,0.55,0.71),vec3(0.72,0.68,0.70),side),mix(vec3(0.76,0.84,0.93),vec3(1.00,0.93,0.82),side),k.g); c=mix(c,white,k.r*fine*smoothstep(0.015,0.22,y)*0.86);
	return c+vec3(1.0,0.82,0.56)*(pow(max(s,0.0),14.0)*0.13+pow(max(s,0.0),240.0)*0.60);
}
vec3 glowing(vec3 n){ return mix(vec3(0.30,0.39,0.56),vec3(1.00,0.93,0.82),smoothstep(-0.75,0.95,dot(n,SUN))); }
vec3 haze(vec3 c,vec3 d,float dist){ return mix(c,heaven(d,0.0),1.0-exp(-dist/620.0)); }
float line(float d,float w,float px){ return smoothstep(w+px,max(w-px,0.0),d)*min(1.0,w/px*1.2); }
// 足場の上の面: 大きな板に割れた、白く磨かれた石。q は足場の座標 (m)
vec3 slab(vec2 q,float px){
	vec4 a=texture(tile,q*0.01), b=texture(tile,q*0.056+0.3); vec3 c=mix(vec3(0.58,0.60,0.64),vec3(0.80,0.80,0.80),a.g*0.6+0.4*a.b)*(0.90+0.16*b.b);
	c*=1.0-0.60*line(a.r*6.25,0.13,px); return c*(1.0-0.20*line(b.r*1.12,0.035,px)*smoothstep(0.35,0.03,px));
}
