shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,fog_disabled;
uniform vec3 col; uniform vec3 sun; uniform float fade=1.0;
varying vec3 wn;
void vertex(){ wn=NORMAL; }
void fragment(){
	float f=max(dot(normalize(NORMAL),VIEW),0.0); const float f0=0.38;
	float g=f<f0?pow(f/f0,2.5):mix(0.12,1.0,exp(-(f-f0)*5.0));
	ALBEDO=col*g*smoothstep(-0.35,0.4,dot(normalize(wn),sun))*fade*0.9;
}
