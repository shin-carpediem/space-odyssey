shader_type spatial;
render_mode cull_back;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "dent.gdshaderinc"
// 氷河の氷 (world/icefield.gd)。上向きの面には雪が積もり、切り立った面には青い氷と、年ごとの雪の層が見える。割れ目は奥ほど青く暗い
// 頂点の色: r 空の見え方 (割れ目の底で 0) / g 流れに沿って運ばれる土砂の帯 / b 融け水で濡れた所
uniform vec4 base:source_color=vec4(1.0); uniform sampler2D ground:repeat_enable,filter_linear_mipmap_anisotropic; // 割れて面の立った岩の絵 (ground.png の b)。氷の欠けた面と細かなひびに使う
global uniform vec3 sky_up; global uniform vec3 air_sun;
varying vec3 p; varying vec3 n;
void vertex(){ p=VERTEX; n=NORMAL; if(dent_n>0) VERTEX+=dent_local(MODEL_MATRIX); }
float crack(vec3 q,vec3 w,vec3 dx,vec3 dy){ float h=0.0; if(w.x>0.05) h+=textureGrad(ground,q.yz,dx.yz,dy.yz).b*w.x; if(w.y>0.05) h+=textureGrad(ground,q.zx,dx.zx,dy.zx).b*w.y; if(w.z>0.05) h+=textureGrad(ground,q.xy,dx.xy,dy.xy).b*w.z; return h; }
// 割れの高さと、画面の右と上へ一画素進んだ差。絵を少しずらして読み直して解くので、近くでも画素の四角が出ない
vec3 chip(vec3 q,vec3 w,vec3 dx,vec3 dy){ float h=crack(q,w,dx,dy), k=max(1.0,0.003/max(max(length(dx),length(dy)),1e-7)); return vec3(h,(crack(q+dx*k,w,dx,dy)-h)/k,(crack(q+dy*k,w,dx,dy)-h)/k); }
// 絵の一画素が画面で何画素にも広がる近さでは、ぼかして読む。細い線が数珠や階段に見えない。u: 絵の上で画面の一画素が進む長さ
float blur(vec3 dx,vec3 dy){ float u=max(max(length(dx),length(dy)),1e-6)*512.0; return max(1.0,3.0*smoothstep(1.4,0.3,u)/u); }
// 氷の中を通る割れ目の面。場所だけで決まるので、氷の面の境でも線がつながる。角で折れ、ところどころで細って消える。px: 画面の一画素の幅 (m)、v: 消える所を決めるむら
float sheet(vec3 q,vec3 a,vec3 b,float gap,float px,float v){
	float t=dot(q,b), s=dot(q,a)/gap+abs(fract(t*0.37)-0.5)*0.36+abs(fract(t*1.31+0.3)-0.5)*0.12+abs(fract(t*4.7)-0.5)*0.022, id=floor(s); float r=fract(sin(id*127.1+gap*31.7)*43758.5453);
	float d=abs(s-id-0.3-0.4*r)/(fwidth(s)+1e-5), w=0.006*smoothstep(0.40,0.66,r<0.5?v:1.0-v)/px; return clamp((w+0.6-d)/1.2,0.0,1.0)*min(w,1.0)+0.22*exp(-d*px*22.0)*min(w,1.0); // d と w は画素で数える。面が割れ目に沿って傾いていても、帯に広がらない
}
void fragment(){
	float dist=length(VERTEX), near=smoothstep(30.0,4.0,dist), mid=smoothstep(260.0,30.0,dist); vec3 w=pow(abs(n),vec3(6.0)); w/=w.x+w.y+w.z; vec3 dx=dFdx(p), dy=dFdy(p); const vec3 wide=vec3(0.045,0.03,0.045);
	float g=fbm(p*0.35), fine=0.5, air=0.0; if(near>0.0){ fine=vnoise(p*vec3(7.0,1.1,7.0)+g*4.0)*0.6+vnoise(p*vec3(23.0,5.0,23.0))*0.4; vec3 b=p*vec3(34.0,20.0,34.0); air=smoothstep(0.80,0.93,vnoise(b))*smoothstep(0.50,0.72,vnoise(p*vec3(2.2,0.35,2.2)+3.0)); } // 手の届く近さ: 融けて縦に流れた面と、筋になって閉じこめられた気泡
	 float kb=blur(dx*wide,dy*wide), ks=blur(dx*0.21,dy*0.21); vec3 b3=chip(p*wide,w,dx*wide*kb,dy*wide*kb), s3=chip(p*0.21+0.3,w,dx*0.21*ks,dy*0.21*ks); b3.yz*=mix(1.0,0.25,clamp(kb*0.5-0.5,0.0,1.0))/kb; s3.yz/=ks; float big=b3.x, small=s3.x; /* 目の前で凹凸を弱めないと、へこみの斜面が光に背いて、暗い斑になる */ float open=COLOR.r, wall=1.0-smoothstep(0.35,0.8,n.y);
	// 年ごとの層。厚さも濃さも不ぞろいで、塊ごとに少し傾く
	float y=p.y+(g-0.5)*2.6+p.x*0.05; float band=vnoise(vec3(y*0.55,2.0,1.0))*0.6+vnoise(vec3(y*2.1,5.0,1.0))*0.4;
	vec3 blue=mix(vec3(0.015,0.13,0.30),vec3(0.09,0.30,0.45),smoothstep(0.0,0.6,open)); vec3 c=mix(blue,dec(base.rgb)*vec3(0.42,0.52,0.58),smoothstep(0.25,1.0,open+(big-0.5)*0.5+(band-0.5)*0.35));
	c*=mix(1.0,0.72+0.5*band,wall)*(0.70+0.38*big+0.26*small)*mix(1.0,0.78+0.44*fine,near); c=mix(c,vec3(0.45,0.56,0.62),air*0.5*near);
	float v=vnoise(p*vec3(0.5,0.22,0.5)+9.0), vein=smoothstep(0.035,0.0,abs(v-0.5))*mid; c=mix(c,vec3(0.03,0.22,0.42),vein*0.45*wall); // 凍り直した、澄んだ青い筋
	if(dist<24.0){ float px=length(fwidth(p))*0.5, k=max(max(sheet(p,vec3(0.80,0.18,0.57),vec3(-0.12,0.98,-0.14),1.7,px,v),sheet(p,vec3(-0.55,0.35,0.76),vec3(0.30,0.93,-0.21),2.3,px,v)),sheet(p,vec3(0.22,0.93,-0.29),vec3(0.75,0.03,0.66),2.9,px,v)*0.8); c=mix(c,vec3(0.02,0.15,0.30),k*0.7*smoothstep(24.0,12.0,dist)); } // 近くで見える、細い割れ目
	float dirt=COLOR.g*smoothstep(0.25,0.65,g*0.6+small*0.5)+smoothstep(0.72,0.86,band)*0.30*wall*open; vec3 mud=vec3(0.13,0.115,0.10)*(0.55+0.9*small)*mix(1.0,0.6+0.8*fine,near);
	float snow=smoothstep(0.52,0.74,n.y+(small-0.5)*0.22+(g-0.5)*0.35+0.9*big*smoothstep(0.80,1.0,open)*wall)*smoothstep(0.12,0.5,open);
	float drift=vnoise(p*vec3(1.1,0.6,3.2)+g*3.0); vec3 white=vec3(0.44,0.49,0.56)*mix(0.86,1.05,g)*(0.93+0.12*drift);
	if(near>0.0) white*=mix(1.0,0.90+0.2*vnoise(p*42.0),near*0.7); // 雪の粒
	c=mix(c,white,snow); c=mix(c,mud,clamp(dirt,0.0,1.0)*mix(0.88,0.6,snow)*smoothstep(0.1,0.5,open)); c=mix(c,mud*0.75,COLOR.b); snow*=1.0-COLOR.b; // 濡れた土砂
	float shine=(1.0-snow)*(1.0-clamp(dirt,0.0,1.0)); float day=smoothstep(-0.1,0.35,dot(sky_up,air_sun));
	vec2 rise=(b3.yz*0.9+s3.yz*0.13*mid*(1.0-0.6*near))*(1.0-0.85*snow); float h=drift*0.05*snow*mid+fine*0.02*near*(1.0-snow);
	ALBEDO=enc(c); ROUGHNESS=mix(mix(0.85,0.25+0.5*small,COLOR.b),0.36+0.3*small,shine); SPECULAR=mix(0.25,0.5,shine); METALLIC=0.0;
	EMISSION=enc(blue*0.10*day*shine*wall); // 氷の中を抜けてくる光
	NORMAL=tilt(NORMAL,VERTEX,rise+vec2(dFdx(h),dFdy(h)));
}
