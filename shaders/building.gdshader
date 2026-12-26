shader_type spatial;
#include "noise.gdshaderinc"
uniform vec3 base; uniform vec3 lit; uniform float lit_rate=0.4; uniform float energy=1.5; uniform vec2 cell=vec2(2.2,3.2); uniform float metal=0.2;
varying vec3 p; varying vec3 n; varying float id;
void vertex(){ p=VERTEX; n=NORMAL; id=float(INSTANCE_ID); }
void fragment(){
	float side=step(abs(n.y),0.5);
	vec2 q=vec2(abs(n.x)>abs(n.z)?p.z:p.x,p.y)/cell; vec2 f=fract(q);
	float fade=smoothstep(900.0,250.0,length(VERTEX));
	float w=side*step(0.18,f.x)*step(f.x,0.82)*step(0.25,f.y)*step(f.y,0.85);
	float on=step(1.0-lit_rate,hash13(vec3(floor(q)+0.5,id+floor(n.x*2.0+n.z*5.0))));
	ALBEDO=mix(base,mix(vec3(0.07,0.1,0.14),lit*0.5,on),w*mix(0.45,0.9,fade));
	ROUGHNESS=mix(0.7,0.15,w); METALLIC=metal;
	EMISSION=lit*w*on*energy*mix(0.6,1.0,fade);
}
