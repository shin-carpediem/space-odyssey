shader_type spatial;
// 地をはう雪煙: 奥行きから足もとの地面の場所を求め、風の向きに長い筋を流す。視線が低い層を長く通る遠くほど濃い。空は、雪雲で閉ざし、日のにじみだけを残す
render_mode unshaded,blend_mix,depth_draw_never,depth_test_disabled,fog_disabled,cull_disabled,shadows_disabled;
#include "noise.gdshaderinc"
uniform sampler2D depth_tex:hint_depth_texture,filter_nearest;
global uniform vec3 sky_up; global uniform vec3 air_sun;
uniform vec3 wind=vec3(1.0,0.0,0.0); uniform vec3 eye; uniform float eye_h=1.7; uniform float flow; uniform float amount=0.0; uniform vec3 tone=vec3(0.8); // eye: 星の中心から見た目の位置
float wisps(vec3 v,float len){
	vec3 h=eye+v; float x=dot(h,wind)-flow; float y=dot(h,cross(wind,sky_up))+dot(v,sky_up)*1.7; y+=1.6*sin(x*0.045)+0.5*sin(x*0.13+y*0.2); float fine=smoothstep(160.0,50.0,len);
	return smoothstep(0.34,0.68,vnoise(vec3(x*0.03,y*0.16,flow*0.012))*0.5+mix(0.25,vnoise(vec3(x*0.10,y*0.75,flow*0.03))*0.5,fine));
}
void vertex(){ POSITION=vec4(VERTEX.xy,0.5,1.0); }
void fragment(){
	float z=texture(depth_tex,SCREEN_UV).r; float ndc=z;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc=z*2.0-1.0;
#endif
	vec4 q=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,ndc,1.0); vec3 v=(INV_VIEW_MATRIX*vec4(q.xyz/q.w,0.0)).xyz; float len=length(v);
	if(z<=1e-7||len>3500.0){ // 雪雲の向こうの日は、弱くにじむ
		vec3 d=v/len; float s=max(dot(d,air_sun),0.0); vec3 far=vnoise(d*vec3(3.0)+flow*0.0015)*vec3(0.05)-0.02+vec3(0.10,0.085,0.06)*(pow(s,14.0)+0.9*pow(s,160.0));
		ALBEDO=tone*(0.88+far); ALPHA=0.88*amount;
	}else{
	float n=0.5*(wisps(v*0.45,len*0.45)+wisps(v,len)); // 手前と奥の二か所の平均。岩の面に、くっきりした縞を付けない
	float layer=1.0-exp(-0.030*len/max(eye_h,1.2)); ALPHA=amount*layer*mix(0.10,0.74,n)*exp(-max(dot(v,sky_up)-1.0,0.0)*0.07);
	ALBEDO=min(tone*1.06,vec3(0.97)); }
}
