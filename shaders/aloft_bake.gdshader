shader_type canvas_item;
render_mode unshaded,blend_disabled;
#include "noise.gdshaderinc"
// 浮いた街の別世界の、雲と割れた板を、一度だけ絵にする。中身は aloft_sky.gdshaderinc が読む
uniform int kind=0;
float veil(vec2 q){ float a=vnoise(vec3(q*0.9,1.0)), b=vnoise(vec3(q*2.1+a*1.6,5.0)), c=vnoise(vec3(q*4.7+b*1.2,9.0)), d=vnoise(vec3(q*10.3+c,3.0)), e=vnoise(vec3(q*23.0+d*1.5,7.0)), f=vnoise(vec3(q*51.0+e,2.0)); return a*0.45+b*0.27+c*0.14+d*0.08+e*0.05+f*0.03; }
const float MANY=16.0;
float soft(vec2 p,float n){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f); vec2 j=mod(i+1.0,n); i=mod(i,n); return mix(mix(hash13(vec3(i,8.0)),hash13(vec3(j.x,i.y,8.0)),f.x),mix(hash13(vec3(i.x,j.y,8.0)),hash13(vec3(j,8.0)),f.x),f.y); }
void fragment(){
	if(kind==0){ vec2 v=(UV-0.5)/0.49; float r=min(dot(v,v),1.0); float y=(1.0-r)/(1.0+r); vec2 q=v*(1.0+y)/(y+0.10)*0.75; float a=veil(q), b=veil(q+vec2(-0.845,-0.532)*0.16); COLOR=vec4(smoothstep(0.44,0.66,a),clamp(0.5+(a-b)*3.6,0.0,1.0),0.0,1.0); }
	else{ vec2 q=UV*MANY, g=floor(q); float a=9.0, b=9.0, id=0.0;
		for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){ vec2 c=g+vec2(float(i),float(j)), k=mod(c,MANY); float d=length(c+vec2(hash13(vec3(k,1.0)),hash13(vec3(k,2.0)))*0.8+0.1-q); if(d<a){ b=a; a=d; id=hash13(vec3(k,5.0)); } else if(d<b) b=d; }
		COLOR=vec4(min(b-a,1.0),id,soft(q*0.5,8.0)*0.5+soft(q*1.0,16.0)*0.3+soft(q*3.0,48.0)*0.2,soft(q*4.0,64.0)*0.6+soft(q*9.0,144.0)*0.4); }
}
