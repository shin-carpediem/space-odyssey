shader_type spatial;
render_mode cull_disabled;
// 地球の動物の体。毛の層 (pelt_shell.gdshader) は、近くにいるときだけこの上に重なる
#include "pelt.gdshaderinc"
void vertex(){ gloss=COLOR.g; leafy=COLOR.b; way=(MODELVIEW_MATRIX*vec4(TANGENT,0.0)).xyz; }
void fragment(){
	vec4 t=texture(pelt,UV); if(leafy<0.5&&!FRONT_FACING) discard; // 薄い葉だけ、裏も描く
	if(leafy>0.5&&COLOR.r>0.01){ // 毛束は、先へ向かって細い毛に割れる
		float u=(1.0-UV.y)*1024.0/96.0*6.0; float k=fract(sin(floor(u)*12.99+4.0)*437.58); float open=smoothstep(7.0,3.0,length(VERTEX));
		if(abs(fract(u)-0.5)*2.0>1.05-open*smoothstep(0.1,0.55+0.5*k,COLOR.r)) discard; }
	vec3 c=tame(dec(t.rgb)); float fr=pow(1.0-max(dot(NORMAL,VIEW),0.0),3.0); c=mix(c,c*1.3+0.01,fr*(1.0-gloss)*0.5);
	dye=c; ALBEDO=enc(c); ROUGHNESS=mix(rough,0.3,gloss); SPECULAR=0.3; if(leafy<0.5) NORMAL=bump(NORMAL,VERTEX,(dot(t.rgb,vec3(0.5))-0.5)*relief*(1.0-0.9*smoothstep(0.7,0.95,gloss))*smoothstep(25.0,4.0,length(VERTEX)));
}
