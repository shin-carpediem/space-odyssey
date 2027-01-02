shader_type spatial;
render_mode blend_mix,depth_draw_never,cull_disabled,shadows_disabled;
#include "fog.gdshaderinc"
#include "peel.gdshaderinc"
// 土ぼこりの板と、波の来る帯の一斉に寝た草 (path)。描き方を一つにまとめて、支度を短くする。
// 土ぼこりの INSTANCE_CUSTOM: [横 0〜1, 種, 散らばり -1〜1, 大きさ + 100×動き]。動き 0: こぼれる土にまとわりつく / 1: 伏せた所から、低く広がる / 2: 帯の両側のひびから、人の背より高く上がる / 3: 波の上に高く立つ。丘の向こうからも、来る所が見える
uniform bool path=false; uniform vec3 turf; varying vec2 uv; varying float e; // path では、網の x は横 -0.5〜0.5、z は帯に沿った所
uniform vec3 clay; uniform float span=100.0; uniform float open=0.0; uniform float way=1.0; varying float thickness; varying float id;
void vertex(){
	vec4 c=INSTANCE_CUSTOM; float mode=floor(c.w/100.0), big=c.w-mode*100.0, k=size.z, s=(c.x*2.0-1.0)*size.x, z1=hash1(c.y+0.37); vec3 p=vec3(0.0); id=c.y; thickness=0.0; NORMAL=vec3(0.0,1.0,0.0);
	if(path){ float z=(0.5-VERTEX.z)*span; uv=vec2(VERTEX.x*2.0*size.x,z); e=1.0-abs(VERTEX.x)*2.0-step(open*span,z)-step(z,run); vec4 q=MODELVIEW_MATRIX*vec4(put(uv.x,vec2(z,0.16)),1.0); MODELVIEW_MATRIX=mat4(1.0); VERTEX=q.xyz; }
	else {
	if(mode<0.5){ float r=rad(s), w=fract(c.y+tm*0.3); vec2 at=prof(s,r,lead(s),2.3,thick(r)*0.5); p=put(s+c.z*3.0*k,vec2(at.x,at.y*(1.0-w))); thickness=r>6.0*k?0.16*(1.0-sag(s))*(1.0-calm())*sin(3.1416*min(w*1.2,1.0)):0.0; big*=0.6+w; }
	else if(mode<1.5){ float age=(way>0.0?sag_(s)-0.5-0.5*z1:1.1-sag_(s)-0.5*z1)*2.0, q=clamp(age/4.5,0.0,1.0), r=rad(s), far=34.0*(1.0-pow(1.0-q,2.0))*(0.4+0.6*c.y); p=put(s+c.z*far,vec2(lead(s)+r*(0.9+1.1*z1)+far*(c.z>0.55?-3.5:1.0),1.0+big*0.16*(1.0+q))); thickness=low>0.0&&r>3.0?0.62*smoothstep(0.0,0.08,q)*pow(1.0-q,1.4):0.0; big*=0.5+1.3*q; }
	else if(mode<2.5){ float z=c.y*span, w=fract(c.y*37.0+tm*0.22); p=put((c.z>0.0?1.0:-1.0)*size.x+(z1-0.5)*3.0,vec2(z,0.5+6.5*w)); thickness=step(z,open*span)*smoothstep(run-6.0,run+4.0,z)*0.5*sin(3.1416*w); big*=0.6+0.6*w; }
	else { float w=fract(c.y*53.0+tm*0.35); p=put(s*0.95,vec2(run+2.0-28.0*c.y,6.0+12.0*pow(w,0.8))); thickness=0.42*(1.0-low)*sin(3.1416*w); big*=0.7+0.5*w; }
	if(thickness<0.004) big=0.0;
	vec4 mid=MODELVIEW_MATRIX*vec4(p,1.0); thickness*=smoothstep(3.0,14.0,-mid.z); // 目のすぐ前は覆わない
	MODELVIEW_MATRIX=mat4(1.0); VERTEX=mid.xyz+vec3(VERTEX.xy*big,0.0);
	}
}
void fragment(){
	FOG=haze(length(VERTEX)); ROUGHNESS=1.0; SPECULAR=0.0;
	if(path){ float s=vnoise(vec3(uv.x*1.4,uv.y*0.09,1.0))*0.6+vnoise(vec3(uv.x*3.1,uv.y*0.2,4.0))*0.4, b=vnoise(vec3(uv*0.09,5.0)); // 葉の裏が空を映して、少し明るい筋になる
		ALBEDO=enc(turf*vec3(1.4,1.35,1.15)*(0.35+1.1*s)); ALPHA=smoothstep(0.0,0.35,e+(b-0.5)*0.35+(s-0.5)*0.2)*0.4; }
	else { vec2 q=UV*2.0-1.0; float n=vnoise(vec3(UV*3.5,id*40.0))*0.6+vnoise(vec3(UV*8.0,id*70.0))*0.4; ALBEDO=enc(clay*1.5); ALPHA=smoothstep(1.0,0.1,length(q)+(0.5-n)*0.9)*thickness*smoothstep(0.2,0.65,n); }
}
