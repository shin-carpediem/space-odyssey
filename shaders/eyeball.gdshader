shader_type spatial;
// 動物の目。UV は見つめる向きを中心にした円の座標。色のある輪 (虹彩)、ひとみの形、ぬれた面に映る空と日
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
uniform vec4 iris:source_color; uniform vec2 pupil=vec2(0.3,0.3); uniform float disc=0.78; // ひとみの (横, 縦) の半径、虹彩の半径
global uniform vec3 sky_col;
void fragment(){
	vec2 q=UV*2.0-1.0; float r=length(q); float a=atan(q.y,q.x); float ray=vnoise(vec3(a*9.0,r*2.5,3.0))*0.6+vnoise(vec3(a*23.0,r*5.0,9.0))*0.4;
	vec3 c=dec(iris.rgb)*(0.45+1.1*ray)*(1.0-0.75*smoothstep(disc*0.62,disc,r)); c=mix(c,vec3(0.035,0.022,0.016),smoothstep(disc*0.96,disc*1.06,r)); // 虹彩の外は暗い白目
	vec2 e=q/pupil; float hole=pow(pow(abs(e.x),2.6)+pow(abs(e.y),2.6),1.0/2.6); c=mix(vec3(0.002),c,smoothstep(0.92,1.10,hole)); c*=0.55+0.45*smoothstep(0.75,-0.1,q.y); // 上まぶたの陰
	float hi=dot(reflect(-VIEW,NORMAL),normalize(mat3(VIEW_MATRIX)*MODEL_MATRIX[1].xyz)); float fr=0.05+0.6*pow(1.0-max(dot(NORMAL,VIEW),0.0),4.0);
	ALBEDO=enc(c); ROUGHNESS=0.06; SPECULAR=0.7; EMISSION=sky_col*smoothstep(0.15,0.8,hi)*fr*2.0;
}
