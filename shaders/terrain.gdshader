shader_type spatial;
#include "fog.gdshaderinc"
uniform vec3 c_low; uniform vec3 c_mid; uniform vec3 c_high; uniform vec3 c_rock;
uniform float R; uniform float amp; uniform float sea=-1e9; uniform float lava=0.0;
uniform float earth=0.0;
uniform int city_n=0; uniform vec3 city_c[8]; uniform vec3 city_t[8];
uniform vec3 road=vec3(0.3); uniform vec3 road_line=vec3(0.0); uniform float road_glow=0.0;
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
	if(earth>0.5){ // 緯度による気候帯
		float lat=abs(up.y)+(big-0.5)*0.25;
		float dry=smoothstep(0.2,0.3,lat)*smoothstep(0.56,0.46,lat)*smoothstep(0.44,0.56,texture(tex,lp.xz*0.00021).r+(big-0.5)*0.3);
		col=mix(col,vec3(0.72,0.55,0.32),dry*smoothstep(0.7,0.4,t));
		col=mix(col,vec3(0.92,0.95,1.0),smoothstep(0.86,0.93,lat));
	}
	col*=0.55+0.45*fine+0.45*mid+0.25*(big-0.5);
	if(sea>-1e8) col*=mix(0.5,1.0,smoothstep(sea-3.0,sea+1.5,h));
	ALBEDO=col; ROUGHNESS=0.95; SPECULAR=0.2;
	NORMAL=normalize(NORMAL+(a-0.5)*0.35*smoothstep(150.0,10.0,dist)+(b-0.5)*0.35);
	EMISSION=vec3(1.0,0.25,0.04)*lava*smoothstep(0.06,-0.02,t)*3.0*mid;
	for(int i=0;i<city_n;i++){
		float cd=distance(up,city_c[i])*R;
		if(cd<262.0){ // 街区グリッドの道路(CELL=34m)
			vec3 bt=cross(city_t[i],city_c[i]); float k=R/dot(up,city_c[i]);
			vec2 g=vec2(dot(up,city_t[i]),dot(up,bt))*k;
			vec2 e=abs(fract(g/34.0)-0.5)*34.0; float m=min(e.x,e.y);
			float aa=max(0.15,dist*0.0015); float in_c=smoothstep(262.0,246.0,cd);
			float rd=smoothstep(3.6+aa,3.6-aa,m)*in_c;
			ALBEDO=mix(ALBEDO,road*(0.75+0.5*fine),rd);
			ALBEDO=mix(ALBEDO,road*1.25*(0.8+0.4*fine),smoothstep(5.0+aa,5.0-aa,m)*(1.0-rd)*in_c);
			EMISSION+=road_line*road_glow*smoothstep(0.35+aa,0.35,abs(m-3.4))*in_c;
		}
	}
	FOG=haze(dist);
}
