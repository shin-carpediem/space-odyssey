shader_type canvas_item;
#include "sigil.gdshaderinc"
#include "noise.gdshaderinc"
// 会心の映像に重ねる絵。shot 0: 瞳、1: 帯と光の粒だけ、2: 集中線
uniform int shot=0; uniform float k=0.0; uniform vec3 col=vec3(0.3,0.6,1.0); uniform vec2 size=vec2(1600.0,900.0); uniform float white=0.0;
float lid(float u){ return 0.345*pow(4.0*u*(1.0-u),0.62)*(1.18-0.36*u); }
vec4 eye(vec2 p){
	float open=smoothstep(0.08,0.4,k)*(1.0+0.12*smoothstep(0.6,0.7,k));
	vec2 q=p*(1.0-0.16*k); q.y+=0.03;
	float u=clamp((q.x+0.98)/1.98,0.0,1.0),slant=q.x*0.09,up=lid(u)*open+slant,lo=-0.25*open*pow(4.0*u*(1.0-u),0.95)*(0.75+0.5*u)+slant;
	// 肌: 逆光で暗く、下から魔法の光
	vec3 skin=mix(vec3(0.03,0.04,0.07),vec3(0.10,0.15,0.20),smoothstep(0.5,-0.9,p.y))*(0.7+0.5*vnoise(vec3(p*vec2(26.0,34.0),1.0)))+col*0.16*smoothstep(0.35,-1.0,p.y);
	skin*=1.0-0.4*smoothstep(0.24,0.0,q.y-up)*step(up,q.y);
	float crease=abs(q.y-up-0.10-0.05*open+0.05*q.x*q.x); skin*=1.0-0.75*smoothstep(0.012,0.002,crease)*smoothstep(0.95,0.6,abs(q.x));
	vec3 c=skin;
	float in_eye=smoothstep(-0.004,0.004,up-q.y)*smoothstep(-0.004,0.004,q.y-lo)*step(abs(q.x),1.0);
	vec3 ball=vec3(0.80,0.84,0.92)*(0.38+0.3*smoothstep(0.9,0.2,abs(q.x)))*mix(vec3(1.0),col,0.25);
	ball*=1.0-0.6*smoothstep(0.17,0.0,up-q.y);
	vec2 c0=q-vec2(0.0,0.03); float r=length(c0)/0.335,an=atan(c0.y,c0.x);
	float fib=vnoise(vec3(cos(an)*9.0,sin(an)*9.0,r*2.5)),fib2=vnoise(vec3(cos(an)*28.0,sin(an)*28.0,r*3.0));
	vec3 iris=mix(col*0.22,col*1.5,smoothstep(-0.5,-0.05,-c0.y*1.6-0.35+0.25*r))+col*(fib*0.5+fib2*0.45)*smoothstep(0.3,0.75,r);
	iris*=mix(1.0,0.1,smoothstep(0.84,1.0,r)); iris*=smoothstep(0.17,0.30,length(c0*vec2(3.4,0.8))/0.335)*0.95+0.05;   // 竜の縦長の瞳
	vec2 s=sigil(c0/0.335/0.9,6,3.0,smoothstep(0.35,0.75,k),TIME*1.5);
	iris+=(mix(col,vec3(1.0),0.55)*s.x*1.1+col*s.y*0.5)*smoothstep(0.35,0.5,k);
	ball=mix(ball,iris,smoothstep(1.01,0.985,r));
	ball+=vec3(1.0)*(smoothstep(0.085,0.07,length((c0-vec2(-0.13,0.15))*vec2(1.0,0.8)))+0.7*smoothstep(0.035,0.025,length(c0-vec2(0.13,-0.12))));
	c=mix(c,ball,in_eye);
	// まつ毛と目のふち
	float thick=0.05+0.05*smoothstep(-0.6,0.9,q.x)*open,lash=smoothstep(0.006,0.0,abs(q.y-up-thick*0.4)-thick*0.6)*smoothstep(1.02,0.92,abs(q.x));
	for(int i=0;i<7;i++){ float x=-0.55+float(i)*0.235; vec2 a=vec2(x,lid((x+0.98)/1.98)*open+x*0.09+0.03),b=a+vec2(0.05+0.13*x,0.13+0.02*float(i%3)); vec2 ab=b-a; float h=clamp(dot(q-a,ab)/dot(ab,ab),0.0,1.0); lash=max(lash,smoothstep(0.005,0.0,length(q-a-ab*h)-0.022*(1.0-h))); }
	lash=max(lash,smoothstep(0.005,0.0,abs(q.y-lo)-0.007)*smoothstep(0.9,0.6,abs(q.x-0.1))*0.8);
	c=mix(c,vec3(0.02,0.012,0.03),lash);
	// 前髪
	for(int i=0;i<6;i++){ float f=float(i); float x=-1.7+f*0.66+0.12*sin(f*4.1),sway=0.03*sin(TIME*5.0+f); float cx=x+(1.0-p.y)*(0.16+0.05*sin(f*2.7))+sway*(1.0-p.y),w=0.13*smoothstep(-0.35-0.4*h1(f),1.0,p.y);
		float hd=abs(p.x-cx)-w; vec3 hc=mix(vec3(0.03,0.025,0.06),col*0.55,smoothstep(-0.03,0.0,hd)*0.9+0.25*smoothstep(0.35,0.5,vnoise(vec3((p.x-cx)*40.0,p.y*1.5,f)))); c=mix(c,hc,smoothstep(0.006,0.0,hd)*step(0.001,w)); }
	c+=col*exp(-length(c0)*2.4)*0.45*smoothstep(0.45,0.7,k);
	return vec4(c,1.0);
}
void fragment(){
	vec2 p=(UV*2.0-1.0)*vec2(size.x/size.y,-1.0); vec4 o=vec4(0.0);
	if(shot==0) o=eye(p);
	if(shot!=1){
		float an=atan(p.y,p.x),fr=floor(TIME*24.0),r=length(p*vec2(0.62,1.0));
		float a1=an*38.0,id=floor(a1),ray=smoothstep(0.5,0.0,abs(fract(a1)-0.5))*step(0.45,h1(id+fr*7.0)),from=0.62+0.5*h1(id*3.0+fr)-0.2*float(shot==2);
		float l=ray*smoothstep(from,from+0.5,r)*(shot==2?1.0:0.35*smoothstep(0.55,0.7,k));
		o=vec4(mix(o.rgb,mix(col,vec3(1.0),0.7),l),max(o.a,l));
	}
	float bar=smoothstep(0.0,0.004,0.11-min(UV.y,1.0-UV.y));
	o=mix(o,vec4(0.0,0.0,0.0,1.0),bar);
	COLOR=mix(o,vec4(1.0),white);
}
