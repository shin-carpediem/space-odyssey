shader_type spatial;
render_mode specular_disabled,cull_back,fog_disabled,ambient_light_disabled;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "works.gdshaderinc"
#include "works_skin.gdshaderinc"
// 丘の中の歯車、管、受け台。COLOR: r すれて光る度合い、g 油と汚れのたまる度合い、b 金物の種類 (0 真鍮、0.5 銅、0.66 灯りの火、0.8 白い石、1 鉄)、a 通路の小さな灯りの暗さ (1 なら届かない)
uniform vec4 coat=vec4(-1.0); // 点の色を持たない形 (街の屋根や飾り) に、まとめて付ける印
varying vec3 o; varying vec3 q; varying vec4 mark;
void vertex(){ o=VERTEX; q=(works_to*MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; mark=coat.x<0.0?COLOR:coat; }
void fragment(){
	float dist=length(VERTEX), near=smoothstep(30.0,4.0,dist)*(coat.x<0.0?1.0:0.25), mid=smoothstep(90.0,20.0,dist); float g=fbm3(o*0.7), f=vnoise(o*6.0), ff=vnoise(o*31.0), s=vnoise(vec3(o.x*3.0,o.y*60.0,o.z*3.0));
	vec3 c=mark.b<0.25?vec3(0.46,0.275,0.085):mark.b<0.6?vec3(0.36,0.150,0.068):vec3(0.090,0.085,0.083);
	float stone=step(0.73,mark.b)*step(mark.b,0.9); c=mix(c,vec3(0.66,0.63,0.56),stone); // 階段の白い石 (stairs.gd)
	float wear=clamp(mark.r+(g-0.5)*0.5+(f-0.5)*0.35*mid,0.0,1.0), dirt=clamp(mark.g+(g-0.5)*1.1+(f-0.5)*0.4,0.0,1.0); wear*=wear; dirt=smoothstep(0.35,0.85,dirt)*(1.0-wear);
	float green=smoothstep(0.50,0.72,fbm3(o*0.45+9.0)*0.75+mark.g*0.30+0.08*f)*(1.0-smoothstep(0.35,0.7,wear))*(mark.b<0.6?1.0:0.15); // 緑青は、すれない所に付く
	c=mix(c*mix(0.55,0.95,g),c*1.55,wear)*mix(1.0,0.86+0.28*s,near); c=mix(c,vec3(0.080,0.225,0.175)*(0.6+0.7*f),green*0.9); c=mix(c,vec3(0.020,0.014,0.010),dirt*0.85);
	NORMAL=bump(NORMAL,VERTEX,(f*0.012+ff*0.002)*near*(0.3+dirt+green)); if(!FRONT_FACING) NORMAL=-NORMAL; vec3 bn=normalize(mat3(works_to)*mat3(INV_VIEW_MATRIX)*NORMAL), v=normalize((works_to*vec4(CAMERA_POSITION_WORLD,1.0)).xyz-q);
	float blur=clamp(0.42-0.36*wear+0.45*green+0.10*(f-0.5)-0.18*dirt,0.03,1.0), fr=pow(1.0-max(dot(bn,v),0.0),4.0);
	vec3 near_l=vec3(1.0,0.62,0.30)*(1.0-mark.a)*4.0; vec3 lit, seen; works_shine(q,bn,reflect(-v,bn),blur,lit,seen); vec3 e=c*(lit+near_l)*0.55+mix(c*1.5,vec3(0.6),fr*0.35)*(seen+near_l*0.25*(0.5+0.5*bn.y))*(1.0-0.8*green)*(1.0-0.96*stone); if(mark.b>0.6&&mark.b<0.72) e=vec3(1.0,0.62,0.28)*3.0;
	float hz=1.0-exp(-max(dist-8.0,0.0)*0.0075); e=mix(e,vec3(0.17,0.125,0.085),hz);
	ALBEDO=enc(c)*0.3; EMISSION=enc(e); ROUGHNESS=mix(0.7,0.25,wear); SPECULAR=0.4; METALLIC=0.0;
}
