shader_type spatial;
render_mode cull_disabled; // まわりの岩 (canyon.gdshader) と同じ受け方にする。違うと、縁が四角い継ぎ目に見える
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "canyon.gdshaderinc"
#include "breath.gdshaderinc"
// 洞窟の奥で息をする岩肌と、その足もとの砂 (UV.y が 1)。裂け目から落ちる光が面をかすめるので、ふくらむと影が長く伸び、縮むと消える。傷つくと岩の皮がはがれ、奥のひだが見える
uniform vec4 mid; uniform vec2 half_=vec2(9.6,6.0); // 岩肌のまん中と、半分の広さ
uniform float phase=0.0; uniform float calm=1.0; uniform float full=0.0; uniform float crest=0.0; // うねりの進み (周) / うねりの大きさ / 息の入り具合 (負なら吐ききってくぼむ) / ふくらみのいちばん高い所の x
uniform float gape=0.0; uniform float raw=0.0; uniform float heat=0.0; // 割れ目の開き / はがれた広さ 0〜1 / 奥の熱
varying vec3 p; varying vec3 at; varying vec3 n; varying float edge; varying float clear; varying float sand; varying float puff; varying float layer;
// 面が手前へ出る量 (m)。場所ごとに遅れて、左の下から右の上へ伝わる。life/breather.gd の _swollen と合わせる
float swell(vec2 q){ vec2 u=(q-mid.xy)/half_; u.x*=1.0+0.13*sin(q.y*0.9+1.0)+0.10*sin(q.y*2.3); float rim=smoothstep(1.0,0.45,abs(u.x))*smoothstep(1.02,0.5,abs(u.y-0.05)); if(rim<=0.0) return 0.0;
	float w=0.4+1.6*sin((phase-u.x*0.16-u.y*0.08)*6.2831853), m=(q.x-mid.x)/5.0; vec2 c=vec2((q.x-crest)/3.6,(q.y-7.6)/4.6); return rim*(w*calm*(0.45+0.65*exp(-m*m))+full*(0.9+2.8*exp(-dot(c,c)))); }
uniform sampler2D sheet:repeat_disable,filter_linear; // breath_skin.gdshader が描いた模様
vec4 drawn_on(vec2 q){ return texture(sheet,(q-mid.xy)/SHEET+0.5); }
vec2 plate_at(vec2 q){ return drawn_on(q).xy; }
bool peeled(vec2 s){ return s.y<raw*0.62; }
vec3 drawn(vec3 q,float a){ vec2 c=q.xy-vec2(crest*0.6+mid.x*0.4,7.6); q.xy+=c*a*0.11*exp(-dot(c,c)/60.0); q.z+=a; return q; } // ふくらむと、縞も外へ弓なりに引かれる。くぼむと、内へ引きつれる
float heap(vec3 q,float foot){ float out_=max(swell(vec2(q.x,4.6)),swell(vec2(q.x,6.2))*0.8), g=q.z-(foot+out_+0.7); return max(out_,0.0)*0.36*exp(-g*g/(g>0.0?1.7:3.0))*(0.85+0.3*vnoise(vec3(q.xz*0.8,2.0))); }
void vertex(){
	p=VERTEX; sand=UV.y; const float e=0.25;
	if(sand>0.5){ float a=heap(p,UV.x), ax=heap(p+vec3(e,0.0,0.0),UV.x), az=heap(p+vec3(0.0,0.0,e),UV.x); VERTEX.y+=a-0.07; NORMAL=normalize(NORMAL-vec3((ax-a)/e,0.0,(az-a)/e)); edge=0.0; }
	else { vec2 u=(p.xy-mid.xy)/half_; edge=smoothstep(0.98,0.6,length(u*vec2(1.0,0.95))+0.10*sin(p.y*1.7+p.x)+0.07*sin(p.y*3.1-p.x*2.0));
		float a=swell(p.xy); puff=clamp(a*0.5,0.0,1.0); float ax=swell(p.xy+vec2(e,0.0)), ay=swell(p.xy+vec2(0.0,e)); VERTEX=drawn(p,a); NORMAL=normalize(NORMAL-vec3((ax-a)/e,(ay-a)/e,0.0)); }
	layer=p.y+vnoise(p*0.16)*2.6; n=NORMAL; at=VERTEX; clear=1.0; // 光の来る方へたどり、ふくらみが遮るかを見る
	for(int i=0;i<9;i++){ float s=0.5+float(i)*0.95; vec3 q=at+SUN*s; float over=UV2.x+swell(q.xy)-q.z; clear=min(clear,1.0-smoothstep(-0.12,0.10,over/s)); if(q.y>14.0) break; }
	if(sand<0.5) clear=mix(1.0,clear,edge)*mix(0.4,1.0,smoothstep(1.0,0.5,(p.x-mid.x)/half_.x)); // 縁は、まわりの岩と同じに照らす。右の端は、曲がって陰になる岩へなじませる
}
void fragment(){
	ROUGHNESS=0.95; SPECULAR=0.0; AO=0.0; float dist=length(VERTEX), h; mat3 back=transpose(mat3(VIEW_MATRIX*MODEL_MATRIX));
	if(sand>0.5){ vec3 c=vec3(0.60,0.47,0.33); c=rock(p,vec3(0.0,1.0,0.0),dec(c),dist,true,h); vec2 d=dune(p,dist); NORMAL=bump(NORMAL,VERTEX,h*0.35+d.x); c*=d.y; ALBEDO=enc(c); EMISSION=enc(c*cavern(at,normalize(back*NORMAL),50.0,clear)); }
	else {
		// 色と凹凸は、canyon.gdshaderinc の rock と同じ見え方にする
		vec4 t=drawn_on(p.xy); float ff=vnoise(p*10.0), close=smoothstep(14.0,5.0,dist), fg=close>0.0?vnoise(p*41.0):0.5; h=(t.a*0.12+ff*0.03+fg*0.010*close)*0.35;
		vec3 c=dec(COLOR.rgb)*mix(0.55,1.35,t.a)*(0.75+0.5*ff)*mix(1.0,0.75+0.5*fg,close)*bands(layer); vec3 v=normalize(back*VIEW), glow=vec3(0.0); vec2 q=p.xy; float dark=1.0;
		vec2 s=t.xy; bool off=raw>0.0&&peeled(s)&&edge>0.35;
		if(off){ // 岩の皮の厚みの分、奥をのぞく。途中で皮の横腹に当たれば、そこは割れ口
			const float THICK=0.75; vec2 slip=-v.xy/max(v.z,0.35)*THICK; float t=1.0; vec2 inner_=s; bool side=false;
			for(int i=1;i<=3;i++){ vec2 g=plate_at(q+slip*float(i)/3.0); if(!peeled(g)){ t=(float(i)-0.5)/3.0; side=true; break; } inner_=g; }
			if(side){ float y=t*THICK; c*=mix(1.15,0.35,t)*(0.75+0.5*vnoise(vec3(q*5.0,y*9.0))); dark=mix(1.0,0.45,t); h=0.05*vnoise(vec3(q*7.0,y*14.0)); }
			else { q+=slip; // 折り重なったひだ。息に合わせて、ゆっくりずれ合う
				float bend=vnoise(vec3(q*0.45,1.0))*3.2+vnoise(vec3(q*1.5,4.0))*0.7, f=fract(q.x*0.62+q.y*0.26+bend*0.55+phase*0.35+full*0.25), lap=smoothstep(0.0,0.12,f)*(1.0-0.75*f), crease=smoothstep(0.16,0.0,f)+smoothstep(0.93,1.0,f)*0.6;
				float vein=vnoise(vec3(q.x*5.0+bend*3.0,q.y*1.3,6.0)); c=mix(vec3(0.045,0.034,0.036),vec3(0.21,0.155,0.125),lap)*(0.7+0.6*vein); h=lap*0.42+vein*0.03;
				float slow=0.55+0.45*sin(phase*12.566+vnoise(vec3(q*0.5,9.0))*7.0); glow=vec3(1.0,0.30,0.055)*crease*crease*(0.10+0.55*slow)*heat*smoothstep(0.35,0.75,vnoise(vec3(q*0.8,3.0)));
				dark=0.35+0.65*smoothstep(0.0,0.55,inner_.x); glow+=vec3(0.30,0.09,0.03)*lap*0.06*heat; } }
		else { float wide=(0.20*gape*smoothstep(0.25,0.7,t.b)+0.05*smoothstep(0.3,1.0,puff))*edge, slit=wide>0.004?smoothstep(wide,wide*0.5,s.x):0.0, lip=smoothstep(0.35,0.0,s.x)*max(gape,step(0.001,raw)); // 開いた継ぎ目と、めくれた縁
			h+=lip*0.07+(s.y-0.5)*0.2*gape*edge; c*=1.0+0.25*lip; dark=1.0-0.93*slit; glow=mix(vec3(0.40,0.045,0.03),vec3(1.0,0.28,0.05),smoothstep(0.26,0.45,heat))*slit*smoothstep(wide*0.7,0.0,s.x)*heat*0.6*smoothstep(0.3,0.7,vnoise(vec3(p.xy*0.9,phase))); }
		NORMAL=bump(NORMAL,VERTEX,h); vec3 lit=c*dark*cavern(at,normalize(back*NORMAL),50.0,clear)+glow; ALBEDO=enc(c*dark); EMISSION=enc(lit); }
}
