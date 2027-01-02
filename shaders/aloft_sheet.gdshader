shader_type spatial;
render_mode unshaded,fog_disabled,shadows_disabled,cull_disabled;
#include "aloft_sky.gdshaderinc"
// 折れた一枚の板 (life/lacquer.gd)。表は朱の塗り、裏は鏡。折れ方はすべてここで決める
// VERTEX: [折り目の番号 0〜12, 高さ (m), 横の段 0〜4]。COLOR: 三つの辺の種類 (0 見えない継ぎ目 / .33 傷でできる折り目 / .66 もとの折り目 / 1 縁)。面ごとに頂点を分けてあり、番号から、辺までの隔たりが分かる
const float W=6.0; // 折り目の間の幅 (m)
uniform vec3 base; uniform vec3 side; uniform vec3 rise; uniform vec3 face; // 足もと、横、上、表の向き。別世界の足場の座標
uniform float fold=0.7; uniform vec3 creases=vec3(0.0); // 折れている角 / 傷でできた折り目の深さ (m)
uniform float warn=0.0; uniform float peel=0.0; uniform float melt=0.0; uniform float flash=0.0; // 予兆の熱 / 朱がはがれた割合 / 鏡が透けて消える割合 / 傷ついた瞬間
uniform vec3 arena=vec3(0.0,0.0,44.0); // 足場の [床の高さ, 0, 半径]
varying vec3 p; varying vec3 bary; varying vec3 kinds; varying vec3 w; varying vec2 flat_at; varying vec3 look;
void vertex(){
	float c=VERTEX.x, row=VERTEX.z, x=0.0, z=0.0, ex=0.0, ez=0.0; vec2 lean=vec2(0.0);
	for(int k=0;k<6;k++){ float f=float(k), a=fold*(1.0+0.22*sin(f*2.4+1.0))*(k%2==0?1.0:-1.0), len=clamp(c*0.5-f,0.0,1.0)*W; vec2 d=vec2(cos(a),sin(a)); x+=d.x*len; z+=d.y*len; ex+=d.x*W; ez+=d.y*W; if(c*0.5>=f&&c*0.5<=f+1.0) lean+=d; }
	lean=normalize(lean); bool odd=mod(c,2.0)>0.5, step_=mod(row,2.0)>0.5; float h=sin(c*12.9+row*7.3);
	float push=creases.x*(odd?(step_?1.0:-1.0):0.0)+creases.y*(step_?sin(c*2.1+1.0):0.6*sin(c*1.3+4.0))+creases.z*h, y=VERTEX.y*(1.0-0.035*dot(creases,vec3(1.0)))+creases.y*0.5*sin(c*3.1+row)+creases.z*0.5*sin(c*5.3-row*2.0);
	x+=-lean.y*push-ex*0.5; z+=lean.x*push-ez*0.5;
	p=base+side*x+rise*y+face*z; VERTEX=p; flat_at=vec2(c*3.0,UV.y); kinds=COLOR.rgb; int id=VERTEX_ID%3; bary=vec3(id==0?1.0:0.0,id==1?1.0:0.0,id==2?1.0:0.0); w=(MODEL_MATRIX*vec4(p,1.0)).xyz;
}
void fragment(){
	float dist=length(VERTEX); vec3 v=turn*normalize(w-CAMERA_POSITION_WORLD), N=turn*normalize(cross(dFdx(w),dFdy(w))); if(dot(N,v)>0.0) N=-N;
	vec3 wide=fwidth(bary); float px=max(length(fwidth(p))*0.6,0.0008); vec3 far=bary/max(wide,vec3(1e-5))*px*1.2; // 三つの辺までの隔たり (m)
	float live=clamp(dot(creases,vec3(1.0)),0.0,1.0); vec3 show=vec3(kinds.x>0.9||kinds.x>0.5?1.0:kinds.x>0.2?live:0.0,kinds.y>0.5?1.0:kinds.y>0.2?live:0.0,kinds.z>0.5?1.0:kinds.z>0.2?live:0.0);
	float edge=9.0; vec3 rim=vec3(0.0); for(int i=0;i<3;i++){ if(show[i]>0.0) edge=min(edge,far[i]/max(show[i],0.01)); rim[i]=kinds[i]>0.9?far[i]:9.0; } float blade=min(rim.x,min(rim.y,rim.z));
	vec4 t=texture(tile,flat_at*0.021); bool red=FRONT_FACING&&t.b*0.75+t.a*0.25>peel*1.15-0.08+0.0; vec3 c;
	vec3 r=reflect(v,N), mir=heaven(r,1.0)*vec3(0.91,0.95,0.98);
	if(r.y<-0.01){ float d=(arena.x-p.y)/r.y; vec3 q=p+r*d; if(d>0.0){ vec3 s=slab(q.xz,px+d*0.002)*mix(0.55,1.0,smoothstep(0.0,5.0,d)); mir=mix(mir,haze(s,r,d),smoothstep(arena.z,arena.z-1.5,length(q.xz))); } }
	if(red){ float f=pow(1.0-max(dot(N,-v),0.0),4.0), worn=smoothstep(0.30,0.05,blade)*smoothstep(0.42,0.62,t.a); c=vec3(0.80,0.095,0.030)*mix(vec3(0.46,0.36,0.46),vec3(1.10),smoothstep(-0.7,0.9,dot(N,SUN)))*(0.94+0.10*t.b)*(1.0-0.10*smoothstep(0.35,0.5,texture(tile,flat_at*vec2(0.30,0.006)).a)); c=mix(c,heaven(r,0.6),0.035+f*0.45); c=mix(c,mir*0.8,worn); } // 塗りの刷毛目と、縁で擦れて地金の出た所
	else c=mix(mir,heaven(v,1.0),melt);
	if(FRONT_FACING&&!red&&peel>0.0) c=mix(c,vec3(0.45,0.05,0.02),smoothstep(0.03,0.0,peel*1.15-0.08-(t.b*0.75+t.a*0.25))*(1.0-melt)*step(peel,0.97)); // はがれていく朱の縁
	float glow=warn*(exp(-edge*1.5)*0.9+0.05); c+=(red?vec3(1.5,0.80,0.35):vec3(0.9,0.16,0.05)*0.6)*glow; c+=vec3(1.0,0.9,0.8)*flash*exp(-edge*0.8);
	c=mix(c,vec3(0.98,0.94,0.90),line(edge,0.030,px)*0.55*(1.0-melt)); c=mix(c,vec3(1.0,0.97,0.93),line(blade,0.055,px)*0.9*(1.0-melt)); ALBEDO=haze(c,v,dist*(1.0-melt));
}
