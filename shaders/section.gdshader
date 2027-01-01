shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;
// 見えない体を、光の幕が切った切り口 (life/section.gd)。幕が一枚ずつ体を通り、通ったあとの切り口は、暗く残って消えていく。体そのものは世界に止まっていて、幕の向きだけが変わる
uniform mat4 into; // 世界から、体の座標へ
uniform vec3 way=vec3(0.0,0.0,1.0); // 幕の並ぶ向き (体の座標)
uniform float sweep=0.0; uniform float tail=7.0; uniform float keep=0.05; uniform float glow=1.0; // 光っている幕の所、残る長さ、いつも見える分
uniform float core=0.0; // 芯の穴の縁が光る度合い
uniform vec4 bites[3]; // 欠けた所 [中心, 大きさ]
uniform float mirror=0.0; uniform vec2 pane=vec2(0.0); // pane: 攻めに飛ぶ一枚の幕の、半分の大きさ
#include "lumen.gdshaderinc"
varying vec3 p; varying vec2 at; void vertex(){ at=VERTEX.xy; p=(into*MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
vec2 turn(vec2 q,float a){ float c=cos(a), s=sin(a); return vec2(q.x*c-q.y*s,q.x*s+q.y*c); }
float slab(vec3 q,vec3 h){ q=abs(q)-h; return -max(q.x,max(q.y,q.z)); } // 内なら正
float hole(vec3 q){ q-=vec3(-4.4,3.0,-2.0); q.xy=turn(q.xy,0.5); q.zy=turn(q.zy,-0.35); return abs(q.x)*0.9+abs(q.y)*0.62-1.75; } // 体を斜めに貫く、ひし形の芯の穴。外なら正
float body(vec3 q){ vec3 a=q-vec3(-5.0,1.5,-2.5); a.xy=turn(a.xy,0.34); a.xz=turn(a.xz,0.2+a.y*0.070); vec3 b=q-vec3(3.6,-7.6,0.5); b.xy=turn(b.xy,-0.16); b.zy=turn(b.zy,b.x*0.065); vec3 c=q-vec3(5.4,3.4,3.0); c.xy=turn(c.xy,-0.80); c.xz=turn(c.xz,0.4+c.y*0.085); vec3 e=q-vec3(12.4,8.8,-3.0); e.xy=turn(e.xy,0.35); e.xz=turn(e.xz,0.6);
	float d=max(slab(a,vec3(3.9,14.0,4.0)),max(slab(b,vec3(13.0,2.2,3.6)),max(slab(c,vec3(2.0,11.0,3.0)),slab(e,vec3(1.0,3.8,2.4))))); for(int i=0;i<3;i++) if(bites[i].w>0.0){ vec3 m=q-bites[i].xyz; m.xy=turn(m.xy,0.6+float(i)); m.xz=turn(m.xz,0.9*float(i)); d=min(d,-slab(m,vec3(bites[i].w))); } return d; }
void fragment(){
	float d=body(p), g=hole(p), z=dot(p,way), px=max(length(dFdx(p)),length(dFdy(p))); float in_=min(d,g); vec2 e=pane-abs(at); float edge=min(e.x,e.y), ppx=max(length(dFdx(at)),length(dFdy(at))); if(pane.x>0.0?edge<0.0:in_<-0.5-px) discard;
	float gr=max(length(vec2(dFdx(in_),dFdy(in_)))/px,0.12); in_/=gr; float back=sweep-z, lit=back<0.0?smoothstep(-1.1,0.0,back):exp(-back/tail); float lead=exp(-back*back/1.3); // 光っている幕と、通ったあとの尾
	float a=smoothstep(0.06+px,0.06,abs(in_))*clamp(0.20/(0.06+px),0.45,1.0), rim=step(g,d)*a, fill=smoothstep(0.0,px*1.5,in_);
	float deep=exp(-in_*0.8); vec3 c=mix(vec3(0.50,0.52,0.66),vec3(0.80,1.15,1.35),lead)*(1.0-0.72*core); float on=keep+lit;
	vec3 o=c*(a*1.25+fill*(0.24+0.62*deep)*(0.6+1.0*lead))*on*glow; o+=vec3(1.5,1.25,1.4)*rim*core*1.5+PINK*core*0.9*exp(-max(g,0.0)*0.9)*fill;
	vec3 hot=vec3(0.0); // 攻めの枠。lift は桃色へ寄せるので、通さない
	if(pane.x>0.0){ float r=smoothstep(0.09+ppx,0.05,edge); o=vec3(0.80,1.15,1.35)*(a*0.8+fill*0.45+0.10)*glow*(1.0-r); hot=WARN*(r*1.4+0.35*exp(-edge*1.6))*glow; a=max(a,r); fill=max(fill*0.8,0.45); on=1.0; }
	if(mirror>0.5) o*=0.6; ALBEDO=lift(o)+hot; ALPHA=clamp(fill*0.55+a,0.0,1.0)*(mirror>0.5?0.5:1.0)*smoothstep(0.0,0.30,on*glow+core); }
