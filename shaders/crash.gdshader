shader_type spatial;
render_mode cull_disabled,depth_draw_never,skip_vertex_transform,shadows_disabled,specular_disabled,fog_disabled;
#include "noise.gdshaderinc"
#include "screen.gdshaderinc"
#include "haven.gdshaderinc"
// 大きな物が当たった所の土煙と土砂、海なら水しぶき (magic/crash.gd)。日に照らされる煙のかたまりを、こちらを向く板に描く
uniform sampler2D depth_tex:hint_depth_texture,filter_nearest;
uniform vec3 col; uniform float age=0.0; uniform float sea=0.0;
varying float seed; varying float thick; varying float heat; varying float wide; varying float kind; varying float tall; varying vec3 right; varying vec3 upv;
void vertex(){
	vec4 c=INSTANCE_CUSTOM; float s=c.y, t=max(age-c.x,0.0); vec3 out_=MODEL_MATRIX[0].xyz, up=MODEL_MATRIX[1].xyz; float size=length(MODEL_MATRIX[2].xyz); vec3 at=MODEL_MATRIX[3].xyz; kind=c.z; seed=s*50.0;
	float life,grow;
	if(kind<0.5){ float e=1.0-exp(-t*(1.5+0.5*s)); at+=out_*(0.12+0.88*e)+up*e*(0.6+0.12*t); grow=0.35+0.65*e+0.05*t; life=smoothstep(8.0,2.5+2.0*s,t); } // 地を走り、だんだん遅くなって漂う
	else if(kind<1.5){
		if(sea>0.5){ float q=t/(2.6+s); at+=out_*(0.5+1.6*q)+up*max(4.0*q*(1.0-q),-0.2); grow=0.5+0.7*q; life=smoothstep(1.05,0.7,q); } // 水柱は昇って、くずれ落ちる
		else { float e=1.0-exp(-t*2.1); at+=out_*(0.3+0.9*e+0.08*t)+up*(e+0.03*t); grow=0.4+0.7*e+0.05*t; life=smoothstep(9.0,4.0+2.0*s,t); }
	} else { float q=t/(1.7+1.3*s); at+=out_*q+up*4.0*q*(1.0-q); grow=0.6+0.9*q; life=smoothstep(1.0,0.75,q); }
	heat=c.w*exp(-t*(2.2+s)); thick=life*step(c.x,age)*smoothstep(0.0,0.12,t);
	vec3 v=(VIEW_MATRIX*vec4(at,1.0)).xyz; tall=sea>0.5&&kind>0.5&&kind<1.5?1.9:1.0; wide=size*grow*step(0.001,thick); thick*=smoothstep(wide*0.3,wide*1.3,-v.z);
	vec3 ahead=normalize(-v); right=normalize(cross(ahead,vec3(0.0,1.0,0.0))); upv=cross(right,ahead); v+=(right*VERTEX.x+upv*VERTEX.y*tall)*wide*2.0*step(0.001,thick);
	VERTEX=v; NORMAL=-ahead;
}
void fragment(){
	vec2 u=vec2(UV.x,1.0-UV.y)*2.0-1.0; float r=dot(u,u); if(r>1.0) discard; if(sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; // 守りの円の中には描かない
	float n=vnoise(vec3(u*vec2(1.9*sqrt(tall),1.9)+seed,seed+age*0.25)), f=vnoise(vec3(u*vec2(4.7*sqrt(tall),4.7)-seed,age*0.45)), k=n*0.62+f*0.38;
	float a=smoothstep(0.05,0.42,1.0-r-(1.0-k)*(0.75-0.35*sea)+0.12);
	float z=texture(depth_tex,SCREEN_UV).r, ndc=z;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc=z*2.0-1.0;
#endif
	vec4 b=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,ndc,1.0); float gap=z<=1e-7?1e6:VERTEX.z-b.z/b.w; // 地面に触れる所は、線にならずやわらかく消える
	vec2 lump=u*0.75+vec2(n-0.5,f-0.5)*1.5; float up=sqrt(max(1.0-dot(lump,lump),0.05)); NORMAL=normalize(right*lump.x+upv*lump.y-normalize(VERTEX)*up); // もこもこした面として日を受ける
	ALBEDO=enc(col*(0.55+0.7*k)); ROUGHNESS=1.0; BACKLIGHT=vec3(0.25-0.1*sea);
	EMISSION=enc(vec3(1.0,0.34,0.07)*heat*smoothstep(0.35,0.75,k+heat*0.25)*2.4);
	ALPHA=a*thick*(kind<0.5?0.8:0.94)*smoothstep(0.0,wide*0.35,gap);
}
