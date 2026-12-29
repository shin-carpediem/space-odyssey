shader_type spatial;
render_mode blend_mix,depth_draw_never,cull_back,shadows_disabled;
// 毛の層。体を毛の向きへ少しずつふくらませて重ね、毛の一本ずつの断面だけを残す。遠ざかるほど短くなり、消える所では体とぴったり重なるので、切りかわりは見えない
#include "pelt.gdshaderinc"
uniform sampler2D strand:filter_linear_mipmap,repeat_enable; // R=毛の高さ G=束の高さ
uniform float at=0.5; // この層の高さ (0 根もと 〜 1 毛先)
uniform float fur=0.02; uniform float comb=0.8; uniform float fine=40.0; uniform float ends=9.0; // 毛の長さ (m)、寝かせ方、毛の細かさ、毛が見えなくなる距離 (m)
varying float len;
void vertex(){
	gloss=0.0; leafy=0.0; way=(MODELVIEW_MATRIX*vec4(TANGENT,0.0)).xyz; float far=length((MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz); len=COLOR.r*(1.0-COLOR.b)*smoothstep(ends,ends*0.55,far);
	VERTEX+=(NORMAL*at+TANGENT*comb*at*at)*fur*len; NORMAL=normalize(NORMAL+TANGENT*comb*at*0.35);
}
void fragment(){
	vec2 s=texture(strand,UV*fine).rg; float tall=s.r*(0.55+0.45*texture(strand,UV*fine*0.17).g); float a=clamp((tall-at*0.92)*7.0+0.35,0.0,1.0)*smoothstep(0.03,0.12,len);
	if(a<0.02) discard;
	vec3 c=tame(dec(texture(pelt,UV).rgb))*(0.62+0.62*at)*(0.88+0.24*s.g); float fr=pow(1.0-max(dot(NORMAL,VIEW),0.0),3.0); c=mix(c,c*1.35+0.012,fr*0.6*at);
	dye=c; ALBEDO=enc(c); ALPHA=a; ROUGHNESS=0.9; SPECULAR=0.2;
}
