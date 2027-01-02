shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled,shadows_disabled;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
// 火山の奥に浮く、光を返さない塊 (life/umbra.gd)。割れると、すき間によその空が見える。part: 0 と 1 が左右の殻、2 が中の空、3 が離れたかけら (殻から、穴の形を切り出したもの)、4 が畳まれていく薄い膜。位置は塊の節の座標で、+z が人の方
uniform int part=0; uniform vec3 eye=vec3(0.0,0.0,9.0); // 見ている所 (塊の節の座標)
uniform float open=0.0; uniform float fold=0.0; uniform float torn=0.0; uniform int bit=0; // torn: かけらが抜けて、殻に穴があいているか / bit: 何番めのかけらか
uniform vec4 turns=vec4(0.0); uniform int crease=0; uniform float leak=0.0; uniform float thin=0.0; uniform float gone=0.0; // 四度の折りの進み / いまの折り目と、もれる光 / 線まで細る度合い / 線が縮んで消える度合い
const vec2 HALF=vec2(3.35,4.1); // 膜の半分の広さ
 uniform float ripple=-1.0; uniform vec3 touch=vec3(0.0,0.0,1.0); // 開き具合 / 畳まれる度合い / 技を吸った波紋の秒 (負なら無し) と、その向き
uniform float lurch=0.0; // 登場の場面で、見ている方へ、ゆがみながら膨れ上がる度合い。縮む時は負
uniform vec2 sun=vec2(0.0,12.0); // 黒い日の、よその空での場所
global uniform float game_time; varying vec3 p; varying vec3 q; varying vec3 n; varying vec3 dir; varying float fromline; varying float lean;
// かけらの形。中なら正で、ふちまでの角度 (ラジアン)
const vec3 SPOT[5]={vec3(0.55,0.42,0.72),vec3(-0.64,0.12,0.76),vec3(0.70,-0.38,0.60),vec3(-0.50,-0.60,0.62),vec3(-0.76,0.52,-0.39)}; const float WIDE[5]={0.33,0.30,0.27,0.24,0.32};
float zig(float x){ return abs(fract(x)-0.5)*4.0-1.0; }
float chip(vec3 d,int i){ vec3 c=normalize(SPOT[i]), x=normalize(cross(c,vec3(0.2,1.0,0.1))), y=cross(c,x); float a=acos(clamp(dot(d,c),-1.0,1.0)); if(a>0.6) return -1.0; float f=atan(dot(d,y),dot(d,x))/6.28318+float(i)*0.17; return WIDE[i]*(0.86+0.24*zig(f*2.0)+0.10*zig(f*5.0+0.3))-a; }
float cutline(vec3 a){ return a.x+0.55*sin(a.y*1.1+0.5)+0.28*sin(a.y*2.7+a.z*1.3)+0.12*sin(a.y*6.1); }
vec3 lump(vec3 v){ vec3 d=normalize(v); return v*(1.0+0.10*sin(d.x*2.3+d.y*1.7+0.6)+0.07*sin(d.y*3.1-d.z*2.0)); }
float inset(vec2 a){ vec2 e=lump(vec3(a,0.001)).xy; return (1.0-length(a/vec2(3.1,3.8))*length(a)/max(length(e),0.001))*3.4; } // 平たくした殻の輪郭から、内へどれだけ入った所か
void vertex(){
	dir=normalize(VERTEX); fromline=9.0; lean=0.0;
	if(part==5){ p=VERTEX; n=NORMAL; q=p; } // 部屋を包む面。道の通る所はあける
	else if(part==4){ // 半分、また半分と、折り目で畳む。折るたびに、残った所のまん中へ寄せる
		vec3 v=VERTEX; p=v; const vec4 LINE=vec4(0.0,0.0,1.675,0.8375); vec2 mid=vec2(0.0);
		for(int i=0;i<4;i++){ bool up=i==1; float s=up?v.y:v.x, d=i==0?-(s-LINE[i]):s-LINE[i], a=turns[i]*3.14159; if(i==crease) fromline=abs(d); if(d>0.0){ float k=d*cos(a); s=LINE[i]+(i==0?-k:k); v.z+=d*sin(a); lean=max(lean,i==crease?sin(a):0.0); if(up) v.y=s; else v.x=s; } }
		mid=vec2(1.675*turns.x-0.8375*turns.z-0.41875*turns.w,-2.05*turns.y); v.xy-=mid; v.x*=1.0-0.97*thin; v.y*=1.0-gone; n=vec3(0.0,0.0,1.0); q=v; VERTEX=v;
	} else {
	vec3 v=lump(VERTEX); p=v; if(part==3&&chip(dir,bit)<-0.25) v=lump(normalize(SPOT[bit])/length(normalize(SPOT[bit])/vec3(3.1,3.8,2.7))); float s=part==0?-1.0:part==1?1.0:0.0;
	if(ripple>=0.0&&part<2){ float a=acos(clamp(dot(normalize(v),touch),-1.0,1.0)); v+=normalize(v)*sin((a-ripple*1.9)*11.0)*0.16*exp(-pow((a-ripple*1.9)*2.2,2.0))*exp(-ripple*1.4); } // 面を、波紋がゆっくり広がる
	if(lurch!=0.0){ vec3 d=normalize(v), to=normalize(eye); float face=0.5+0.5*dot(d,to); v*=1.0+lurch*(0.50+0.30*sin(d.y*3.7+d.x*2.9+lurch*2.2)+0.22*sin(d.x*5.3-d.y*4.1+d.z*3.0-lurch*3.0)); v+=to*max(lurch,0.0)*3.6*face*face; }
	if(part<2){ float t=s*0.10*open, w=s*0.12*open; v.xy=mat2(vec2(cos(t),sin(t)),vec2(-sin(t),cos(t)))*v.xy; v.xz=mat2(vec2(cos(w),sin(w)),vec2(-sin(w),cos(w)))*v.xz; v.x+=s*open; }
	if(fold>0.0) v.z*=mix(1.0,0.02,smoothstep(0.0,0.1,fold)); // まず、紙のように平たくなる
	n=normalize(v/vec3(7.3,10.9,5.8)); q=v; VERTEX=v; }
}
vec3 beyond(vec3 o,vec3 v){ // よその空。水平線、黒い日、水に立つ塔。どれも奥行きのある所に置くので、横へ動くとずれて見える
	const float SEA=-2.6; float up=v.y; vec3 sky=mix(vec3(0.50,0.43,0.20),vec3(0.030,0.115,0.135),pow(clamp(up*1.9+0.06,0.0,1.0),0.55)); bool low=false;
	if(v.y<0.0){ float t=(SEA-o.y)/v.y; vec3 g=o+v*t; if(g.z>-400.0){ float rip=(vnoise(vec3(g.x*0.55,g.z*0.16,game_time*0.25))-0.5)*0.18*exp(t*-0.012); o=g; v=normalize(vec3(v.x+rip*0.3,-v.y+abs(rip)*0.35,v.z)); low=true; } } // 水は、空と塔をそのまま映す
	if(v.z<-0.02){ vec3 h=o+v*((-90.0-o.z)/v.z); float d=distance(h.xy,sun); sky=mix(vec3(0.50,0.43,0.20),vec3(0.030,0.115,0.135),pow(clamp(v.y*1.9+0.06,0.0,1.0),0.55)); sky=mix(sky,vec3(0.004,0.012,0.016),smoothstep(5.9,5.5,d)); sky+=smoothstep(5.45,5.75,d)*(vec3(1.0,0.86,0.52)*exp(-abs(d-5.7)*1.3)*0.9+vec3(0.5,0.40,0.18)*exp(-max(d-5.7,0.0)*0.16)*0.22);
		for(int i=0;i<3;i++){ float z=i==0?-62.0:i==1?-36.0:-19.0, w=i==0?3.4:i==1?3.8:4.6; h=o+v*((z-o.z)/v.z); float id=floor(h.x/w); vec3 s=vec3(id,float(i)*3.0,1.0); float x=(fract(h.x/w)-0.35-0.3*hash13(s))*w, tall=(i==0?8.0:i==1?6.5:4.2)*(0.25+pow(hash13(s+5.0),2.0)*1.6)*step(0.25,hash13(s+9.0)); float wide=0.42*(1.0-0.55*clamp((h.y-SEA)/max(tall,0.1),0.0,1.0)); // 先の細い塔
			if(h.y<SEA+tall&&abs(x)<wide) sky=i==0?vec3(0.075,0.115,0.105):i==1?vec3(0.035,0.065,0.065):vec3(0.008,0.020,0.024); } }
	return low?sky*vec3(0.55,0.66,0.66):sky; }
void fragment(){
	vec3 v=normalize(q-eye), N=normalize(n);
	if(part==5){ if(length(p.yz)<0.62&&p.x<0.0) discard; ALBEDO=enc(vec3(0.040,0.025,0.020)); } // 壁の欠けた跡の継ぎ目に、針穴のように見えるので、岩の色にする
	else if(part==4){ float far=inset(p.xy); if(far<0.0) discard;
		for(int i=1;i<8;i++){ vec2 a=p.xy; if((i&1)>0){ if(turns.x<1.0) continue; a.x=-a.x; } if((i&2)>0){ if(turns.y<1.0) continue; a.y=-a.y; } if((i&4)>0){ if(turns.z<1.0) continue; a.x=sign(a.x)*(3.35-abs(a.x)); } far=max(far,inset(a)); } // 重なった面は、合わせて一つの輪郭にする。別々に光らせると、内側にもふちが出る
		if(turns.x>=1.0) far=min(far,abs(p.x)); if(turns.y>=1.0) far=min(far,abs(p.y)); if(turns.z>=1.0) far=min(far,abs(abs(p.x)-1.675)); // 前に折った辺も、ふちになる
		vec3 c=vec3(0.0012)+vec3(0.85,0.90,0.60)*lean*smoothstep(0.05,0.015,far)+vec3(1.0,0.86,0.50)*leak*(1.6*smoothstep(0.07,0.015,fromline)+0.30*exp(-fromline*5.5)); ALBEDO=enc(mix(c,vec3(1.5,1.3,0.85),smoothstep(0.75,1.0,thin))); }
	else if(part==3){ float e=chip(normalize(dir),bit); if(e<0.0) discard; ALBEDO=enc(vec3(0.0012)+vec3(0.85,0.90,0.60)*smoothstep(0.022,0.004,e)); } // 塊と同じ黒。ふちだけが光る
	else if(part==2) ALBEDO=enc(beyond(q,v)*0.8*smoothstep(0.0,0.25,open)*(1.0-smoothstep(0.7,1.0,fold)));
	else {
		float cut=cutline(p); if(part==0?cut>0.0:cut<0.0) discard; float lip=smoothstep(0.075,0.0,abs(cut))*smoothstep(0.02,0.3,open)*smoothstep(0.30,0.75,abs(dot(N,v))); // 輪郭へ回り込む所では消す。残すと、ふちに白い点や鉤が出る
			if(torn>0.0) for(int i=0;i<5;i++){ float e=chip(normalize(dir),i); if(e>0.0) discard; lip=max(lip,smoothstep(-0.020,-0.002,e)); } // かけらの抜けた穴
			if(FRONT_FACING){ float rim=pow(1.0-abs(dot(N,v)),5.0); vec3 c=vec3(0.0012)+rim*vec3(0.030,0.012,0.010)+vec3(0.80,0.88,0.60)*lip*0.8;
				if(ripple>=0.0){ float a=acos(clamp(dot(normalize(p),touch),-1.0,1.0)), w=(a-ripple*1.9)*7.0; c+=vec3(0.16,0.20,0.15)*exp(-w*w)*exp(-ripple*1.3); } ALBEDO=enc(c); } // 光を返さない。縁だけが、かすかに部屋の赤を拾う
			else ALBEDO=enc(vec3(0.50,0.62,0.42)*(0.04+0.30*smoothstep(1.4,0.0,abs(cut)))*smoothstep(0.02,0.4,open)); }
}
