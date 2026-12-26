shader_type spatial;
#include "fog.gdshaderinc"
uniform vec3 c_low; uniform vec3 c_mid; uniform vec3 c_high; uniform vec3 c_rock;
uniform float R; uniform float amp; uniform float sea=-1e9; uniform float lava=0.0;
uniform sampler2D tex: repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 lp; varying vec3 ln;
void vertex(){ lp=VERTEX; ln=NORMAL; }
vec3 tri(vec3 p){ return vec3(texture(tex,p.yz).r,texture(tex,p.zx).r,texture(tex,p.xy).r); }
void fragment(){
	vec3 up=normalize(lp); vec3 n=normalize(ln);
	vec3 w=pow(abs(n),vec3(4.0)); w/=w.x+w.y+w.z;
	float dist=length(VERTEX);
	vec3 a=tri(lp*0.21), b=tri(lp*0.017), c=tri(lp*0.0013);
	float fine=mix(dot(a,w),0.5,smoothstep(40.0,250.0,dist));
	float mid=dot(b,w), big=dot(c,w);
	float h=length(lp)-R; float t=h/amp+(mid-0.5)*0.12+(big-0.5)*0.35;
	float slope=1.0-dot(n,up);
	vec3 col=mix(c_low,c_mid,smoothstep(0.02,0.14,t));
	col=mix(col,c_high,smoothstep(0.55,0.8,t));
	col=mix(col,c_rock,smoothstep(0.12,0.3,slope+(mid-0.5)*0.15));
	col*=0.55+0.45*fine+0.45*mid+0.25*(big-0.5);
	if(sea>-1e8) col*=mix(0.5,1.0,smoothstep(sea-3.0,sea+1.5,h));
	ALBEDO=col; ROUGHNESS=0.95; SPECULAR=0.2;
	NORMAL=normalize(NORMAL+(a-0.5)*0.35*smoothstep(150.0,10.0,dist)+(b-0.5)*0.35);
	EMISSION=vec3(1.0,0.25,0.04)*lava*smoothstep(0.06,-0.02,t)*3.0*mid;
	FOG=haze(dist);
}
