shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_back,fog_disabled,shadows_disabled;
#include "noise.gdshaderinc"
#include "screen.gdshaderinc"
// 床や体の面に刻まれた跡 (magic/close.gd)。箱の中に写っている物の奥行きを読み、その面にじかに描くので、丸い体にも、でこぼこの床にも沿う。箱の y が、面から外への向き
// kind 0 切り跡: 細長い溝と、割れたての明るい縁  1 へこみ: 板のはがれた跡  2 ひび: 水が染みて凍る、枝分かれした筋
uniform int kind=0; uniform float seed=0.0; uniform float grow=1.0; uniform float fade=1.0; uniform float ice=0.0; uniform bool air=false; uniform vec3 cut=vec3(0.4); uniform vec3 lamp=vec3(0.5); uniform vec3 size=vec3(1.0); uniform float borrow=0.0; uniform float glint=0.0; uniform float hard=1.0; uniform sampler2D view:hint_screen_texture,filter_linear,repeat_disable; // borrow: 跡の色を、いま写っている面から取る。hard: 切り跡の深さ // size: 箱の寸法 (m)
uniform sampler2D depth_tex:hint_depth_texture,filter_nearest;
varying mat4 back; varying vec3 out_;
void vertex(){ out_=normalize((MODELVIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz); back=inverse(MODELVIEW_MATRIX); }
void fragment(){
	float z=texture(depth_tex,SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z=z*2.0-1.0;
#endif
	vec4 h=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,z,1.0); vec3 p=(back*vec4(h.xyz/h.w,1.0)).xyz;
	if(air){ vec3 from=back[3].xyz, d=(back*vec4(normalize(VERTEX),0.0)).xyz; float t=-from.y/d.y; if(t<0.0) discard; p=from+d*t; } // 形のない光の体には、体のあった所の宙に残す
 if(max(abs(p.x),max(abs(p.y),abs(p.z)))>0.5) discard;
	vec2 q=p.xz*size.xz; float n=vnoise(vec3(q*9.0,seed)), n2=vnoise(vec3(q*31.0,seed)); vec3 c=vec3(0.0); float a=0.0; vec3 skin=texture(view,SCREEN_UV).rgb, own=skin; vec3 chip=floor(vec3(q*vec2(3.0,7.0)+vec2(n*1.5,n2),seed)); float facet=hash13(chip), flash=pow(hash13(chip+5.0),3.0); // 結晶の面は、欠けた小さな面がそれぞれ違う明るさで光る
	if(kind==0){ float s=p.x*2.0; float run=smoothstep(grow*2.0-1.0+0.02,grow*2.0-1.0-0.05,s); float half_w=size.z*0.17*pow(max(1.0-s*s,0.0),0.6)*(1.0-0.45*s)*(0.55+0.9*n)*hard; float d=abs(q.y+0.05*size.x*s*s+(n-0.5)*0.05*size.z); float deep=smoothstep(half_w,half_w*0.55,d), rim=smoothstep(half_w*2.4,half_w*1.1,d)*(1.0-deep)*(0.55+0.6*n2); float lit=smoothstep(-half_w,half_w,q.y);
		c=mix(cut*lamp*(1.0+0.9*lit),cut*lamp*(0.05+0.25*lit*lit),deep*hard); own=mix(skin*1.35+0.10+(skin+0.3)*(0.15*facet+0.35*flash)*(0.3+glint),skin*(0.20+0.40*lit*lit)+(skin+0.3)*0.30*flash*glint*lit,deep*(0.45+0.5*hard)); a=max(deep,rim)*run; if(!air) a*=smoothstep(0.12,0.35,abs(dot(normalize(cross(dFdx(h.xyz/h.w),dFdy(h.xyz/h.w))),out_))); }
	else if(kind==1){ vec2 e=abs(p.xz)*2.0; float d=length(e*vec2(1.0,0.96))+(n-0.5)*0.34; float in_=smoothstep(0.86,0.78,d); float rim=smoothstep(0.98,0.88,d)*(1.0-in_); float wall=smoothstep(0.45,0.8,d)*in_; c=mix(cut*lamp*(0.16+0.14*n2)*(1.0-0.7*wall*step(0.0,-q.y*0.7+q.x*0.3)),cut*lamp*(1.0+0.5*n2),rim); own=mix(skin*(0.30+0.40*facet)*(1.0-0.55*wall*step(0.0,-q.y*0.7+q.x*0.3)),skin*1.3+0.05+(skin+0.3)*0.5*flash*glint,rim); a=max(in_*0.94,rim*0.9); }
	else{ float r=length(p.xz)*2.0; float best=9.0; vec2 x=q*1.15+vec2(vnoise(vec3(q*2.0,seed+3.0)),vnoise(vec3(q*2.0,seed+9.0)))*0.42; vec2 g=floor(x); float f1=9.0,f2=9.0; for(int i=0;i<9;i++){ vec2 k=g+vec2(float(i%3)-1.0,float(i/3)-1.0); float d=distance(x,k+vec2(hash13(vec3(k,seed)),hash13(vec3(k,seed+5.0)))); if(d<f1){ f2=f1; f1=d; } else if(d<f2) f2=d; } best=f2-f1;
		float reach=smoothstep(grow,grow-0.35,r+(n-0.5)*0.3); float wide=mix(0.075,0.15,ice)*(1.15-r)*mix(1.0,smoothstep(0.32,0.60,vnoise(vec3(q*1.1,seed+21.0))),smoothstep(0.15,0.55,r)); float line=smoothstep(wide,wide*0.4,best), wet=smoothstep(wide*4.0,wide,best); vec3 cold=vec3(0.62,0.80,0.88)*(lamp+0.12)*(0.7+0.9*n2); float front=smoothstep(0.35,0.0,abs(r+(n-0.5)*0.3-grow+0.2)); c=mix(vec3(0.02,0.03,0.035)*(1.0+3.0*n2),cold*(1.0+0.8*front*(1.0-ice)),max(ice,0.75)*line); own=enc(c); a=max(line,wet*0.55)*reach; } // 染みた水は、広がる先から白く霜になる
	a*=fade*smoothstep(0.5,0.38,abs(p.y)); if(a<0.01) discard; ALBEDO=mix(enc(c),own,borrow); ALPHA=a;
}
