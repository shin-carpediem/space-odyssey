shader_type canvas_item;
uniform float k=0.0; uniform float white=0.0; uniform vec2 size=vec2(1600,900);
float h(float n){ return fract(sin(n*127.1)*43758.5453); }
void fragment(){
	vec2 p=(UV-0.5)*vec2(size.x/size.y,1.0); float r=length(p)+0.001; float a=atan(p.y,p.x);
	vec3 c=vec3(0.0);
	for(int i=0;i<3;i++){ float n=120.0+float(i)*90.0; float s=floor((a/6.28318+0.5)*n); float q=h(s+float(i)*71.0);
		float z=fract(0.25/r*0.35+TIME*(1.2+q*2.0)+q*9.0);
		float cc=abs(fract((a/6.28318+0.5)*n)-0.5);
		c+=mix(vec3(0.3,0.5,1.0),vec3(0.9,0.8,1.0),q)*step(0.45,q)*pow(z,5.0)*smoothstep(0.5,0.0,cc)*smoothstep(0.02,0.4,r); }
	c+=vec3(0.35,0.5,1.0)*0.03/r;
	COLOR=vec4(mix(c*1.4,vec3(1.0),white),clamp(max(k,white),0.0,1.0));
}
