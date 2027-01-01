shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled,shadows_disabled;
#include "noise.gdshaderinc"
#include "lumen.gdshaderinc"
// 光の線と面でできた箱 (MultiMesh)。COLOR: 線の色 / INSTANCE_CUSTOM: x 段の間 (m。負なら縦の筋)、y 面の光、z 波が来なくても残る度合い、w 強さ
uniform float mirror=0.0; // 水に映る分
varying vec3 b; varying vec3 w; varying flat vec3 eye; varying flat vec3 s; varying flat vec4 k; varying flat vec3 c; varying flat float id;
void vertex(){ s=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz)); b=VERTEX*s; w=(home*MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; eye=(home*vec4(CAMERA_POSITION_WORLD,1.0)).xyz; k=INSTANCE_CUSTOM; c=COLOR.rgb; id=float(INSTANCE_ID); }
void fragment(){
	vec3 v=w-eye; float dist=length(v); v/=dist; vec3 h=s*0.5, q=b; float under=mirror>0.5?max(-high(w),0.0):0.0;
	if(mirror>0.5){ float t=TIME*0.5; q.x+=(0.07+under*0.006)*sin(w.y*2.3+w.x*0.7+t)+0.05*sin(w.y*5.9-w.z+t*1.7); q.z+=(0.07+under*0.006)*sin(w.y*2.7+w.z*0.6-t); } // さざ波で、映った線がゆれる
	vec3 dx=dFdx(b), dy=dFdy(b), nn=abs(normalize(cross(dx,dy))), e=abs(h-abs(q)); float px=max(length(dx),length(dy));
	float a=nn.x>0.7?min(e.y,e.z):nn.y>0.7?min(e.x,e.z):min(e.x,e.y); float thin=min(s.x,min(s.y,s.z)), wide=clamp(thin*0.25,0.02,0.07)*(1.0+under*0.05); bool deck=s.y<1.5&&max(s.x,s.z)>2.0&&k.y<0.2;
	float rank=hash13(vec3(id,3.0,7.0)), top=nn.y>0.7?1.0:smoothstep(wide*3.0+px,0.0,h.y-b.y); // 塔ごとに、縁の明るさを変える。頂の縁を主にし、ほかは控える
	float line=ln(a,wide,px)*(deck||k.y>0.2||k.w>0.87?1.0:mix(0.16+0.34*rank*rank,0.95,top));
	if(k.x>0.0){ if(deck){ float u=s.x>s.z?b.x:b.z; if(nn.y>0.7) line=max(line,0.5*ln((abs(fract(u/k.x)-0.5))*k.x,0.022,px)); }
		else if(nn.y<0.5) line=max(line,0.085*ln((fract((b.y+h.y)/k.x+0.5)-0.5)*k.x,0.03,px)*smoothstep(1.4,0.3,px)); }
	if(k.x<0.0&&nn.y<0.5){ float u=nn.x>0.7?b.z:b.x; line=max(line,0.10*ln((fract(u/-k.x)-0.5)*k.x,0.03,px)*smoothstep(0.7,0.15,px)); }
	vec2 wv=wave(w); float on=max(max(wv.x,deck?k.z:max(k.z,0.22)),near_feet(w)*(deck?1.0:0.55)); if(k.z<0.0) on=-k.z-0.01; if(on<0.01&&deck) discard; // 照らされていない床は、無い
	float sky=k.y*(0.60+0.40*smoothstep(-0.5,0.5,b.y/s.y))*(0.85+0.15*sin(b.y*1.3+id));   // 光の面
	// 黒い面: 磨いた黒い石の板。縁の灯りと、足もとの水からの照り返しが、板ごとに違う濃さでにじむ
	vec2 uv=nn.x>0.7?b.zy:nn.y>0.7?b.xz:b.xy; vec2 cell=floor(uv/vec2(1.7,2.6)); float slab=hash13(vec3(cell,id)), grain=dist<60.0?vnoise(vec3(uv*vec2(3.0,0.8),id)):0.5;
	float bleed=0.20*exp(-a*0.60)+0.075*exp(-a*0.14); float low=0.085*exp(-max(high(w),0.0)*0.10); float fr=pow(1.0-abs(dot(v,normalize(cross(dFdx(w),dFdy(w))))),3.0);
	vec2 seam=abs(fract(uv/vec2(1.7,2.6))-0.5)*vec2(1.7,2.6); float cut=1.0-0.55*smoothstep(0.05+px,0.0,min(0.85-seam.x,1.3-seam.y))*smoothstep(0.5,0.1,px); // 板の継ぎ目
	vec3 face=1.35*(c*bleed+PINK*low)*(0.70+0.45*slab)*(0.55+0.9*grain)*cut+mix(PINK,CYAN,0.35)*0.09*fr*(0.5+slab);
	vec3 o=(c*(line+sky)*k.w*(1.0+1.1*wv.y)+face*(deck?0.5:1.0))*on;
	if(mirror>0.5) o*=0.62*exp(-under*0.012);
	float keep=exp(-dist*0.0016); o=o*keep+damp(vec3(v.x,abs(v.y),v.z),dist)*(mirror>0.5?0.4:1.0);
	ALBEDO=lift(o/(1.0+0.22*o));
}
