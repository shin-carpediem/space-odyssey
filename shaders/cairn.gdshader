shader_type spatial;
render_mode cull_disabled;
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "fog.gdshaderinc"
#include "soil.gdshaderinc"
// 巨神の体のかけら (life/cairn.gd)。岩、土、抜けた根を、その土地の地面と同じ土と岩で描く
uniform vec4 turf:source_color; uniform float grassy=1.0; uniform float rocky=0.0; uniform float moss=0.0; // grassy: 上の面に草が残るか / rocky: 1 なら岩 / moss: 苔に覆われた割合
varying float kind; varying vec3 m; varying vec3 rn; varying float id; // kind: 0 土か岩、2 根
void vertex(){
	kind=UV.x; id=INSTANCE_CUSTOM.y;
	VERTEX*=1.0+mix(0.55,0.5,rocky)*(vnoise(VERTEX*2.1+id*31.0)-0.5); vec3 s=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	VERTEX*=smoothstep(3.0,9.0,distance(MODEL_MATRIX[3].xyz,CAMERA_POSITION_WORLD)); // 通り抜ける鳥の目の前を、ふさがない
	m=VERTEX*s+id*37.0; rn=NORMAL; }
void fragment(){
	vec3 n=normalize(NORMAL)*(FRONT_FACING?1.0:-1.0); float far=length(VERTEX); vec4 g=earthen(m,rn); float big=soft(m*0.22), lumps=vnoise(m*1.1+5.0)*0.55+vnoise(m*2.9)*0.22;
	vec3 dirt=dec(soil.rgb)*(0.30+0.95*g.g)*(0.7+0.6*big); vec3 c; float h; float damp=0.0;
	if(rocky>0.5){ // 風化した岩: 色の違う層がゆるく傾き、くぼみに土が残る
		float bed=vnoise(vec3(m.x*0.10,m.y*0.75+m.x*0.2,m.z*0.10)); c=dec(stone.rgb)*(0.30+1.15*g.b)*(0.40+0.45*big+0.45*bed)*(0.6+0.5*id); c=mix(c,dirt*0.8,smoothstep(0.55,0.8,soft(m*0.3+9.0))*0.75); h=bed*0.35+lumps*0.35;
	} else {
		float top=smoothstep(0.55,0.85,rn.y); c=mix(dirt*0.75,dec(stone.rgb)*(0.35+1.1*g.b),smoothstep(0.45,0.65,soft(m*0.13+id*9.0))*0.35); c=mix(c,dec(turf.rgb)*(0.3+0.75*g.r),top*0.5*grassy);
		c*=mix(1.0,0.55+0.75*vnoise(vec3(m.x*0.35,m.y*2.6,m.z*0.35)),1.0-top)*mix(1.0,0.62+0.62*smoothstep(0.18,0.55,lumps),1.0-top*0.7); h=lumps*0.8*(1.0-0.6*top); // 土の断面の段と、崩れた粒
		damp=smoothstep(0.25,0.5,soft(m*0.35+id*5.0)+0.25)*(1.0-0.6*top); c*=mix(1.0,0.34,damp); // 抜けたばかりの、濡れた黒い土
	}
	if(kind>0.5){ c=dec(soil.rgb)*vec3(0.95,0.66,0.44)*(0.35+0.75*vnoise(vec3(m.x*3.0,m.y*0.6,m.z*3.0))); h=0.0; damp=0.0; } // 根の茶色
	if(moss>0.0){ float grow=smoothstep(0.92-0.5*moss,1.02-0.5*moss,soft(vec3(m.x*0.5,m.y*0.16,m.z*0.5)+id*3.0)+0.18*g.g); c=mix(c,vec3(0.055,0.095,0.022)*(0.5+1.1*g.g+0.5*lumps),grow*0.92); h+=grow*0.4*lumps; damp*=1.0-grow; } // 下へ垂れる苔
	ALBEDO=enc(c/(1.0+0.5*dot(c,c))); ROUGHNESS=mix(0.95,0.38,damp); SPECULAR=0.2+0.3*damp; NORMAL=bump(n,VERTEX,((g.g*0.18+g.b*0.12)*smoothstep(120.0,10.0,far)+h)*smoothstep(420.0,60.0,far)); vec4 f=haze(far); FOG=vec4(f.rgb,f.a*0.5); // 現れると空が白く煙るので、霞は弱めて掛ける。山の巨体 (fur.gdshader の VAST) と同じ
}
