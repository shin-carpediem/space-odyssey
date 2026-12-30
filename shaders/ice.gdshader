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
void fragment(){
	float dist=length(VERTEX), near=smoothstep(30.0,4.0,dist), mid=smoothstep(260.0,30.0,dist); vec3 w=pow(abs(n),vec3(6.0)); w/=w.x+w.y+w.z; vec3 dx=dFdx(p), dy=dFdy(p); const vec3 wide=vec3(0.045,0.03,0.045);
	float g=fbm(p*0.35), fine=0.5, air=0.0; if(near>0.0){ fine=vnoise(p*vec3(7.0,1.1,7.0)+g*4.0)*0.6+vnoise(p*vec3(23.0,5.0,23.0))*0.4; vec3 b=p*vec3(34.0,20.0,34.0); air=smoothstep(0.80,0.93,vnoise(b))*smoothstep(0.50,0.72,vnoise(p*vec3(2.2,0.35,2.2)+3.0)); } // 手の届く近さ: 融けて縦に流れた面と、筋になって閉じこめられた気泡
	 vec3 b3=chip(p*wide,w,dx*wide,dy*wide), s3=chip(p*0.21+0.3,w,dx*0.21,dy*0.21); float big=b3.x, small=s3.x; float open=COLOR.r, wall=1.0-smoothstep(0.35,0.8,n.y);
	// 年ごとの層。厚さも濃さも不ぞろいで、塊ごとに少し傾く
	float y=p.y+(g-0.5)*2.6+p.x*0.05; float band=vnoise(vec3(y*0.55,2.0,1.0))*0.6+vnoise(vec3(y*2.1,5.0,1.0))*0.4;
	vec3 blue=mix(vec3(0.015,0.13,0.30),vec3(0.09,0.30,0.45),smoothstep(0.0,0.6,open)); vec3 c=mix(blue,dec(base.rgb)*vec3(0.42,0.52,0.58),smoothstep(0.25,1.0,open+(big-0.5)*0.5+(band-0.5)*0.35));
	c*=mix(1.0,0.72+0.5*band,wall)*(0.70+0.38*big+0.26*small)*mix(1.0,0.78+0.44*fine,near); c=mix(c,vec3(0.45,0.56,0.62),air*0.5*near);
	float vein=smoothstep(0.035,0.0,abs(vnoise(p*vec3(0.5,0.22,0.5)+9.0)-0.5))*mid; c=mix(c,vec3(0.03,0.22,0.42),vein*0.45*wall); // 凍り直した、澄んだ青い筋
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
