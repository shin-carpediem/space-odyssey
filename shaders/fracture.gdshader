shader_type spatial;
render_mode unshaded,blend_premul_alpha,depth_draw_never,cull_back,fog_disabled,shadows_disabled;
#include "haven.gdshaderinc"
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
// 光の矢の締め (magic/volley.gd)。刺さった点から青白い光が敵の体の割れ目を走り、奥から漏れ、吹き出したあと冷めて、暗い割れ目だけが残る。敵の体の形をそのままもう一度描くので、体の動きについていく
uniform mat4 to=mat4(1.0); // 体の座標から、割れる所の座標へ。刺さった点が原点、広がりが 1
uniform float age=0.0; uniform vec3 when=vec3(0.0,0.3,0.5); uniform float last=4.0; // 走り始め、走りきる時、吹き出す時 / 割れ目の消えるまでの秒
uniform float lit=1.0;
varying vec3 q;
void vertex(){ q=(to*vec4(VERTEX,1.0)).xyz; VERTEX+=NORMAL*0.012/max(length(to[1].xyz),1e-6); if(dot(q,q)>6.0) VERTEX=vec3(0.0); } // 遠い面は一点にたたみ、塗らない
// いちばん近い割れ目までの隔たり (まわりの8か所。fur.gdshader の plate と同じ理屈)
float seam(vec3 x){
	vec3 i=floor(x-0.5); float f1=9.0, f2=9.0;
	for(int k=0;k<8;k++){ vec3 g=i+vec3(float(k&1),float((k>>1)&1),float(k>>2)), h=fract(g*vec3(0.1031,0.1030,0.0973)); h+=dot(h,h.yxz+33.33); h=fract((h.xxy+h.yxx)*h.zyx); vec3 d=g+0.15+0.7*h-x; float l=dot(d,d); if(l<f1){ f2=f1; f1=l; } else if(l<f2) f2=l; }
	return sqrt(f2)-sqrt(f1);
}
void fragment(){
	float d=length(q); if(age<when.x||d>1.2||sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard;
	float far=(0.66+0.75*vnoise(q*2.6+7.0))*smoothstep(when.x-0.05,when.y,age), on=smoothstep(far,far-0.12,d); // 伸びる長さは、向きごとに違う
	on*=smoothstep(0.34,0.50,vnoise(q*3.3+3.0)+0.30*(1.0-d)); // 網の目にそろわないよう、途切れさせる
	vec3 wq=fwidth(q); if(on<=0.0) discard; // 光の届かない所は、重い割れ目の計算をしない
	float e=seam(q*2.9+0.30*sin(q.yzx*5.0+1.7)+0.10*sin(q.zxy*17.0)), px=length(wq)*2.9; e/=clamp(fwidth(e)/max(px,1e-5)*1.6,0.22,1.0); // 面が割れ目と平行に近い所でも、線が太いしみにならない
	float cold=max(age-when.z,0.0), leak=smoothstep(when.y,when.z,age)*exp(-cold*2.2), heat=exp(-cold*1.3), sink=smoothstep(0.08,0.75,cold); // 奥から漏れる強さ / 冷めていく / 光が割れ目の底へ沈んだ割合
	float w=mix(0.075,0.018,min(d,1.0))*(0.35+1.5*vnoise(q*7.0+11.0))*(1.0+0.9*leak), tip=exp(-pow((d-far)/0.13,2.0)), wl=w*mix(1.0,0.14,sink);
	float line=smoothstep(wl+px,wl*0.35,e)*on, glow=exp(-e*mix(13.0,4.5,leak))*on*smoothstep(1.2,0.5,d)*(1.0-sink);
	vec3 c=vec3(0.03,0.20,0.95)*glow*(0.45+1.1*leak)+mix(vec3(0.15,0.50,1.0),vec3(0.80,0.93,1.0),clamp(0.45+0.5*leak+0.4*tip-0.35*d-1.3*sink,0.0,1.0))*line*(0.8+0.5*tip); // 白い芯から先に消える
	c=mix(c,vec3(0.01,0.13,0.70)*line,sink)*heat*heat*mix(0.45,1.0,lit); // 残る光は、底の細い筋だけになり、暗く透けて消える
	float shine=clamp(max(c.g,c.b),0.0,1.0), wg=w*mix(0.55,0.95,heat), groove=smoothstep(wg+px,wg*0.45,e)*on*mix(0.5,1.0,smoothstep(wg,0.0,e)); // 割れた岩の溝。光が沈むほど、先に見えてくる
	float dark=max(line*(1.0-sink),groove*sink)*mix(0.46,0.90,heat); // 土煙の上に描くので、冷めるほど薄くして、煙の向こうに見せる
	float a=max(shine*0.75*mix(1.0,0.5,sink),dark), fade=smoothstep(last,last*0.6,cold);
	ALBEDO=enc(min(c,vec3(1.0))+vec3(0.014,0.012,0.010)*dark*(1.0-shine))*step(0.002,a)*fade*min(1.0,max(shine,dark)*1.5); ALPHA=a*fade;
}
