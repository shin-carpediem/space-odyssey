shader_type spatial;
render_mode cull_disabled,depth_draw_never,skip_vertex_transform,shadows_disabled,specular_disabled,fog_disabled;
#include "noise.gdshaderinc"
#include "screen.gdshaderinc"
#include "haven.gdshaderinc"
// 大きな物が当たった所の土煙と土砂、海なら水しぶき (magic/crash.gd)。日に照らされる煙のかたまりを、こちらを向く板に描く。海では丸いかたまりにせず、縦に伸びる水の筋と、その上でほどける細かいしぶきにする
uniform sampler2D depth_tex:hint_depth_texture,filter_nearest;
uniform vec3 col; uniform float age=0.0; uniform float sea=0.0; uniform float thin=1.0; uniform float haste=1.0; // thin: 薄さ / haste: 早く消える割合 (magic/volley.gd)
varying float seed; varying float thick; varying float heat; varying float wide; varying float kind; varying float tall; varying vec3 right; varying vec3 upv; varying float torn; varying float foot; // torn = 水の筋のほどけ具合、foot = 筋の根元を薄くする長さ (全体に対する割合)
void vertex(){
	vec4 c=INSTANCE_CUSTOM; float s=c.y, t=max(age-c.x,0.0)*haste; vec3 out_=MODEL_MATRIX[0].xyz, up=MODEL_MATRIX[1].xyz; float size=length(MODEL_MATRIX[2].xyz); vec3 at=MODEL_MATRIX[3].xyz; kind=c.z; seed=s*50.0;
	float life,grow,high=0.0; torn=0.0; foot=0.05;
	if(kind<0.5){ float e=1.0-exp(-t*(1.5+0.5*s)); at+=out_*(0.12+0.88*e)+up*e*(0.6+0.12*t); grow=0.35+0.65*e+0.05*t; life=smoothstep(8.0,2.5+2.0*s,t); } // 地を走り、だんだん遅くなって漂う
	else if(kind<1.5){
		if(sea>0.5){ float q=min(t/(2.8+s),1.0), h=4.0*q*(1.0-q)*(0.85+0.3*s); at+=out_*(0.55+0.7*q)+up*h*0.5; high=length(up)*h; grow=0.7+0.8*q; life=smoothstep(1.0,0.8,q); torn=q; } // 水の筋は海面から伸び、ほどけながら落ちる
		else { float e=1.0-exp(-t*2.1); at+=out_*(0.3+0.9*e+0.08*t)+up*(e+0.03*t); grow=0.4+0.7*e+0.05*t; life=smoothstep(9.0,4.0+2.0*s,t); }
	} else if(sea>0.5){ float q=min(t/(2.4+1.6*s),1.0); at+=out_*(0.12+0.88*q)+up*(0.45+1.7*q-2.15*q*q); grow=0.35+0.9*q; life=smoothstep(1.0,0.55,q); torn=q; // 筋の上から散って、霧のように落ちる
	} else { float q=t/(1.7+1.3*s); at+=out_*q+up*4.0*q*(1.0-q); grow=0.6+0.9*q; life=smoothstep(1.0,0.75,q); }
	heat=c.w*exp(-t*(2.2+s)); thick=life*step(c.x,age)*smoothstep(0.0,0.12,t);
	vec3 v=(VIEW_MATRIX*vec4(at,1.0)).xyz; wide=size*grow*step(0.001,thick); tall=high>0.0?max(high/(wide*2.0+1e-4),0.5):1.0; thick*=smoothstep(wide*0.3,wide*1.3,-v.z);
	vec3 ahead=normalize(-v); right=normalize(cross(ahead,high>0.0?(VIEW_MATRIX*vec4(up,0.0)).xyz:vec3(0.0,1.0,0.0))); upv=cross(right,ahead); if(high>0.0) foot=mix(0.05,clamp(1.2/tall,0.3,0.95),smoothstep(0.02,0.4,1.0-dot(upv,normalize((VIEW_MATRIX*vec4(up,0.0)).xyz)))); v+=(right*VERTEX.x+upv*VERTEX.y*tall)*wide*2.0*step(0.001,thick);
	VERTEX=v; NORMAL=-ahead;
}
void fragment(){
	vec2 u=vec2(UV.x,1.0-UV.y)*2.0-1.0; float r=dot(u,u), n, f, k, a; bool jet=sea>0.5&&kind>0.5&&kind<1.5; if(!jet&&r>1.0) discard; if(sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; // 守りの円の中には描かない
	if(jet){ // 筋: 横は細かく、縦は長い模様が駆け昇る。上へ行くほど、遅くなるほど、糸と粒に分かれる
		float y=1.0-UV.y, x=u.x*(1.0+0.35*vnoise(vec3(y*tall*0.7,seed,age*0.6))), run=y*tall*0.55-age*1.6;
		n=vnoise(vec3(x*3.4+seed,run*0.6,seed)); f=vnoise(vec3(x*11.0-seed,run*2.2,age*0.5)); float drop=vnoise(vec3(x*15.0,y*tall*8.0-age*3.0,seed)); k=n*0.55+f*0.45;
		float loose=clamp(y*y*0.75+torn*0.5,0.0,1.0), side=1.0-smoothstep(0.35,1.0,abs(x)*(1.0+0.7*y)); a=side*smoothstep(loose*0.62,loose*0.62+0.3,mix(k,k*0.5+drop*0.5,loose)+0.12)*smoothstep(1.0,0.82,y+(1.0-n)*0.25)*smoothstep(0.0,foot,y-foot*0.6*f); // 根元は泡にほどける。見下ろすほど板の下の端が水面から離れて見えるので、長く。短い筋は、切れはしに見えるのでほとんど消す
	} else if(sea>0.5){ // 細かいしぶき: 薄い霧の中に、小さな粒が光る
		float c=cos(seed), d=sin(seed); vec2 w=mat2(vec2(c,d),vec2(-d,c))*u, w2=mat2(vec2(0.8,0.6),vec2(-0.6,0.8))*w; bool low=kind<0.5; // 海面を走るほうは、霧が主
		n=vnoise(vec3(w*2.2+seed,age*0.4))*0.6+vnoise(vec3(w2*5.1-seed,age*0.7))*0.4; f=vnoise(vec3(w*21.0-seed,age*1.3))*0.5+vnoise(vec3(w2*34.0+seed,age*1.7))*0.5; k=n*0.6+f*0.4;
		a=smoothstep(1.0,0.1,r+(1.0-n)*0.7)*((low?0.75:0.25)*smoothstep(0.3,0.75,n)+(low?0.25:0.95)*smoothstep(0.58+0.1*torn,0.8,f));
	} else { n=vnoise(vec3(u*1.9+seed,seed+age*0.25)); f=vnoise(vec3(u*4.7-seed,age*0.45)); k=n*0.62+f*0.38; a=smoothstep(0.05,0.42,1.0-r-(1.0-k)*0.75+0.12); }
	if(a<=0.0) discard; // 何も塗らない所は、日の当たりを計算しない
	float z=texture(depth_tex,SCREEN_UV).r, ndc=z;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc=z*2.0-1.0;
#endif
	vec4 b=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,ndc,1.0); float gap=z<=1e-7?1e6:VERTEX.z-b.z/b.w; // 地面に触れる所は、線にならずやわらかく消える
	vec2 lump=u*0.75+vec2(n-0.5,f-0.5)*1.5; float up=sqrt(max(1.0-dot(lump,lump),0.05)); NORMAL=normalize(right*lump.x+upv*lump.y-normalize(VERTEX)*up); // もこもこした面として日を受ける
	ALBEDO=enc(col*(0.55+0.7*k)); ROUGHNESS=1.0; BACKLIGHT=vec3(0.25-0.1*sea);
	EMISSION=enc(vec3(1.0,0.34,0.07)*heat*smoothstep(0.35,0.75,k+heat*0.25)*2.4);
	ALPHA=a*thick*thin*(kind<0.5?0.8:0.94)*smoothstep(0.0,wide*0.35,gap);
}
