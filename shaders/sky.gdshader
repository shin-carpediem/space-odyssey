shader_type sky;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
uniform vec3 neb_a; uniform vec3 neb_b; uniform float seed;
uniform float atmo; uniform vec3 atmo_col; uniform vec3 up=vec3(0,1,0); uniform vec3 sun=vec3(1,0,0); uniform float overcast=0.0; uniform float aurora=0.0;
void sky(){
	vec3 d=EYEDIR; vec3 q=d*2.2+seed;
	float w=fbm(q); float n=fbm(q+w*1.8); float m=fbm(q*2.1+n*2.0+40.0);
	vec3 c=neb_a*pow(smoothstep(0.42,0.85,n),1.6)*0.9+neb_b*pow(smoothstep(0.45,0.85,m),2.0)*0.7;
	c*=smoothstep(0.75,0.3,fbm(q*3.0+9.0))+0.25;
	c*=0.55*mix(0.3,1.0,smoothstep(0.8,0.15,abs(d.y+0.3*sin(d.x*2.0+seed)))); // 星雲は空を横切る一本の帯に集まり、ほかは暗い
	vec3 p=d*170.0; vec3 ip=floor(p); float r=hash13(ip+3.0);
	if(r>0.9){ vec3 o=vec3(hash13(ip+7.0),hash13(ip+13.0),hash13(ip+29.0))*0.6+0.2;
		c+=smoothstep(0.17,0.0,length(fract(p)-o))*pow((r-0.9)*10.0,4.0)*1.3*mix(vec3(1.0,0.8,0.6),vec3(0.7,0.85,1.0),hash13(ip+51.0)); }
	float e=dot(up,sun); float day=smoothstep(-0.2,0.25,e);
	float hz=pow(1.0-clamp(dot(d,up),0.0,1.0),3.0);
	vec3 air=mix(atmo_col*atmo_col*0.4,mix(atmo_col,vec3(0.8),0.3)*0.7,hz)*day;
	float dusk=smoothstep(0.45,0.0,abs(e-0.05));
	air+=vec3(1.0,0.38,0.12)*dusk*hz*pow(max(dot(d,sun),0.0),3.0)*0.9;
	air+=vec3(1.0,0.9,0.7)*pow(max(dot(d,sun),0.0),60.0)*day*0.35;
	if(aurora>0.0){ // 夜空にかかる光の帳
		float hh=clamp(dot(d,up),0.0,1.0); vec3 q2=(d-up*dot(d,up))/(hh+0.3);
		float band=fbm(q2*1.6+seed+fbm(q2*4.0)*0.5); float cur=pow(smoothstep(0.42,0.7,band),2.0)*smoothstep(0.04,0.3,hh)*smoothstep(1.0,0.55,hh);
		float ray=0.85+0.15*sin((q2.x-q2.z)*70.0+band*30.0);
		air+=mix(vec3(0.1,1.0,0.45),vec3(0.55,0.3,1.0),smoothstep(0.2,0.8,hh))*cur*ray*aurora*(1.0-day)*1.2;
	}
	air=mix(air,vec3(0.36,0.39,0.43)*day*(0.75+0.25*hz),overcast); // 雨雲に覆われた空
	COLOR=c*(1.0-atmo*max(day,0.45))+air*atmo; // 大気の底から見る夜空は、宇宙で見るより淡い
	COLOR=enc(COLOR);
}
