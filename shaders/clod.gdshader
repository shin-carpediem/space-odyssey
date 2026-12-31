shader_type spatial;
render_mode cull_disabled;
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "screen.gdshaderinc"
#include "soil.gdshaderinc"
// 下から押し割られた地面の塊。上の面はもとの地表の色、割れ口は濃い土と岩。塊ごとの順番 (INSTANCE_CUSTOM.x) が来ると地面からせり上がり、last が過ぎると沈む
uniform vec4 turf:source_color; uniform float open=0.0; uniform float last=1e6; uniform float jolt=0.0; uniform bool fly=false; uniform float grassy=1.0; // fly: 弾け飛んでいる粒 / grassy: 草の縁と根があるか
varying float kind;
varying vec3 m; varying vec3 rn; varying float id;
void vertex(){
	kind=UV.x; if(kind>0.5&&grassy<0.5) VERTEX=vec3(0.0); float t=open-INSTANCE_CUSTOM.x; float up=smoothstep(0.0,0.35,t)*(1.0+0.25*exp(-6.0*max(t-0.2,0.0)))*(1.0-smoothstep(last,last+2.5,t)); id=INSTANCE_CUSTOM.y; if(fly){ id=fract(float(INSTANCE_ID)*0.379); } VERTEX*=1.0+0.55*(vnoise(VERTEX*2.1+id*31.0)-0.5); vec3 s=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	up=(fly?1.0:up)*smoothstep(fly?5.0:1.15,fly?9.0:1.75,length(transpose(mat3(MODEL_MATRIX))*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)/(s*s))); // 人のいる所の塊は沈める。飛ばされた先で、塊の中から見ることがないように。飛ぶ塊も、目の前を大きく横切らない
	m=VERTEX*s+id*37.0; rn=NORMAL; if(fly) VERTEX*=up; else { VERTEX.y+=jolt*0.12*sin(id*40.0+open*25.0); VERTEX=mix(vec3(0.0,-1.6,0.0),VERTEX,up); if(up<0.01) VERTEX=vec3(0.0,-1.6,0.0); } }
void fragment(){
	vec3 n=normalize(NORMAL)*(FRONT_FACING?1.0:-1.0); vec4 g=earthen(m,rn); float top=smoothstep(0.55,0.85,rn.y); float big=soft(m*0.22); vec3 dirt=dec(soil.rgb)*(0.30+0.95*g.g)*(0.7+0.6*big);
	vec3 c=mix(dirt*0.75,dec(stone.rgb)*(0.35+1.1*g.b),smoothstep(0.45,0.65,soft(m*0.13+id*9.0))*0.4); c=mix(c,dec(turf.rgb)*(0.3+0.75*g.r),top*0.9*smoothstep(0.38,0.56,fbm(m*0.24+3.0)+0.25*(id-0.5)));
	c*=mix(1.0,0.55+0.75*vnoise(vec3(m.x*0.35,m.y*2.6,m.z*0.35)),1.0-top); // 土の断面の段
	if(kind>1.5) c=dirt*1.5+0.03; else if(kind>0.5) c=dec(turf.rgb)*(0.7+0.8*id);
	float far=length(VERTEX), lumps=vnoise(m*1.1+5.0)*0.55+vnoise(m*2.9)*0.22; if(kind<0.5) c*=mix(1.0,0.62+0.62*smoothstep(0.18,0.55,lumps),1.0-top*0.7); // 崩れた土の粒: 粒の間は暗い
	ALBEDO=enc(c/(1.0+0.5*dot(c,c))); ROUGHNESS=0.97; SPECULAR=0.2; NORMAL=bump(n,VERTEX,(g.g*0.18+g.b*0.12)*smoothstep(120.0,10.0,far)+lumps*0.8*smoothstep(260.0,60.0,far)*(1.0-0.6*top));
}
