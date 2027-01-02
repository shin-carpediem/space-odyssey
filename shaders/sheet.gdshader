shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled,shadows_disabled,depth_draw_always; // 映る部屋の光だけで見えるので、灯りは数えない。透ける物として最後に描くのは、奥行きだけの組を作らせず、初めて見る時の止まりを短くするため
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "works.gdshaderinc"
#include "works_skin.gdshaderinc"
// 折り板 (life/sheet.gd)。継ぎ目のない磨いた真鍮の一枚を、折り目の並びだけで形にする。映る部屋は、ほんの少しずれて、ゆっくり泳ぐ
#include "sheet.gdshaderinc"
uniform float heat=0.0; // 倒れ込む前の光
uniform vec4 hall=vec4(-12.0,5.0,0.0,23.5); uniform float spin=0.0; // 映る部屋の大きな歯車の高さ、半径、部屋が沈んで歯車が灯る度合い、壁にそった所 / 歯車の余分な回り。登場の場面 (life/intro_gears.gd) だけが変える
void fragment(){
	vec2 e=vec2(0.05,0.0); float k=min(size.y*0.15,1.0); vec3 n=vec3(-(dent(s+e)-dent(s-e))*k/0.1,-(dent(s+e.yx)-dent(s-e.yx))*k/0.1,1.0); n.xy+=(vec2(vnoise(vec3(s*0.7,1.0)),vnoise(vec3(s*0.7,9.0)))-0.5)*0.03;
	n=normalize(mat3(root)*fold(normalize(n),s,0.0)); vec3 v=normalize((works_to*vec4(CAMERA_POSITION_WORLD,1.0)).xyz-q); if(dot(n,v)<0.0) n=-n;
	vec3 r=reflect(-v,n); float a=(0.22*sin(game_time*0.21)+0.12)*(1.0-hall.z); r.xz=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*r.xz; // 映る部屋のずれ
	// 映る部屋: まわりと同じ、錆びた板の壁と、すり減った床。灯りの落ち方も同じ
	vec2 o=q.xz-DEN; float b=dot(o,r.xz), rr=max(dot(r.xz,r.xz),1e-4), far=(-b+sqrt(max(b*b-rr*(dot(o,o)-225.0),0.0)))/rr; vec3 h=q+r*far, m, pan; float hh, shine, soft=0.03+0.0022*(far+length(VERTEX));
	if(h.y<-20.0){ h=q+r*((-20.0-q.y)/min(r.y,-1e-3)); m=vec3(0.0,1.0,0.0); float on; pan=works_floor(h,0.5,0.0,soft,hh,shine,on); pan=mix(vec3(0.56,0.52,0.45)*(0.7+0.5*vnoise(h*0.8)),pan,on); }
	else { m=normalize(vec3(DEN.x-h.x,0.0,DEN.y-h.z)); vec2 g=abs(m.x)>abs(m.z)?h.zy:h.xy; pan=works_plate(g,h,0.5,0.0,soft,hh,shine); pan=mix(pan,vec3(0.56,0.52,0.45)*(0.7+0.5*vnoise(h*0.8)),smoothstep(-0.02,0.02,crust(h,0.74-0.03*max(h.y+10.0,0.0))-0.74+0.03*max(h.y+10.0,0.0)));
		vec2 w=vec2(atan(h.z+39.0,h.x-2.0)*15.0-hall.w,h.y-hall.x)*5.0/hall.y; float l=length(w), u=atan(w.y,w.x)+game_time*0.35+spin, wheel=max(smoothstep(0.3,0.0,abs(l-5.0-0.35*step(0.0,sin(u*18.0)))-0.6),step(l,4.6)*max(step(l,1.1),smoothstep(0.2,0.0,abs(sin(u*3.0))*l/3.0-0.24))); pan*=1.0-0.8*wheel; pan=mix(pan,vec3(0.16,0.15,0.135),smoothstep(-8.0,-2.0,h.y)); pan=mix(pan,mix(pan*0.12,vec3(1.5,0.92,0.38),wheel),hall.z); h.y=min(h.y,2.0); } // 映る部屋にだけある、大きな歯車の影
	vec3 lit=works_light(h,m); lit/=1.0+0.28*max(lit.r,max(lit.g,lit.b)); vec3 room=pan*lit*(1.0+0.6*shine);
	float edge=min(size.x*0.5-abs(s.x),min(s.y,size.y-s.y)); float crease=0.0; for(int i=0;i<5;i++) crease=max(crease,smoothstep(0.05,0.0,abs(s.y-folds[i].x-folds[i].y*s.x))*smoothstep(0.05,0.4,abs(folds[i].z)));
	float fr=pow(1.0-max(dot(n,v),0.0),4.0); vec3 tint=mix(vec3(1.0,0.80,0.52),vec3(1.0),fr*0.6);
	vec3 c=tint*(room*1.7+min(max(works_mirror(q,r,0.10)-0.15,vec3(0.0))*0.25,vec3(1.1,0.8,0.5)))+vec3(0.020,0.013,0.005);
	float film=vnoise(vec3(s*0.55,4.0))*0.6+vnoise(vec3(s*vec2(0.8,14.0),6.0))*0.25+vnoise(vec3(s*5.0,2.0))*0.15; c=mix(c*(0.82+0.36*film),vec3(0.045,0.026,0.011),0.45*smoothstep(0.55,0.80,film+0.25*smoothstep(0.7,0.0,min(size.x*0.5-abs(s.x),min(s.y,size.y-s.y))))); // 磨いた金物の、くもりと細かな筋。ふちほど焼けている
	vec3 rim=edge==size.x*0.5-abs(s.x)?vec3(sign(s.x),0.0,0.0):vec3(0.0,s.y*2.0>size.y?1.0:-1.0,0.0); rim=mat3(root)*fold(rim,s,0.0); float thin=max(0.018,fwidth(edge)); // ふちの光は細く、灯りの側 (左上) を向いた辺だけ
	c+=vec3(1.0,0.8,0.5)*(0.14*crease+0.55*(0.06+0.94*smoothstep(0.1,0.8,dot(rim,normalize(vec3(-0.5,0.8,0.35)))))*smoothstep(thin,thin*0.3,edge)*0.018/thin);
	float mark=smoothstep(0.10,0.02,abs(edge-0.10))+smoothstep(0.35,0.0,s.y)*2.0; c+=vec3(1.0,0.36,0.08)*heat*(mark*2.2+0.12)*(0.75+0.25*sin(game_time*14.0)); // 倒れ込む前に、縁と付け根がともる
	c+=jolt*vec3(0.9,0.7,0.4)*0.25;
	ALBEDO=enc(c); ALPHA=1.0;
}
