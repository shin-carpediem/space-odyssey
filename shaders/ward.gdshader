shader_type spatial;
render_mode cull_disabled,fog_disabled,ambient_light_disabled;
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "screen.gdshaderinc"
#include "crypt.gdshaderinc"
// 遺構の番人の体と、床を破る柱・棘・刃。石室の明かりだけで照らす。
// 体は二重: 外殻 (shell) は多角形のひと欠けずつに割れていて、段階 (broken) が進むごとに抜け落ち、下から光の走る芯の体がのぞく。残った殻も、割れ目に沿って光がもれる
uniform float grow=1.0; // 体を大きくした倍率。細かい肌理を、このぶん細かく刻む
uniform int kind=0; // 0石 1氷 2鋼
uniform bool shell=false; uniform bool mark=false; uniform bool raw=false; uniform bool blade=false; // 外殻 / 目や紋 / 彫った体でない物 (模様を実寸で描く) / 磨いた刃
uniform float broken=0.0; uniform float strain=0.0; uniform float heat=0.0; uniform float fall=0.0; // 砕けた段階 0〜3 / 次の段階までの傷み / 芯の明るさ / 崩れ落ちた度合い
uniform vec4 vein:source_color;
varying vec3 p; varying vec3 q; varying vec3 qn; varying vec3 eye;
void vertex(){
	p=vec3(UV,UV2.x); if(raw) p=VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz))*0.16+float(INSTANCE_ID)*3.1;
	if(shell) VERTEX+=NORMAL*0.03;
	mat4 m=crypt_to*MODEL_MATRIX; q=(m*vec4(VERTEX,1.0)).xyz; qn=mat3(m)*NORMAL; eye=(crypt_to*vec4(CAMERA_POSITION_WORLD,1.0)).xyz; }
// いちばん近い欠けの [境までの近さ, 固有の数, 中心までの、胸からの近さ]
vec3 shard(vec3 x){
	x+=(vec3(vnoise(x*1.7),vnoise(x*1.7+9.0),vnoise(x*1.7+19.0))-0.5)*0.5; vec3 i=floor(x),b=vec3(0.0); float f1=9.0,f2=9.0;
	for(int k=0;k<27;k++){ vec3 g=i+vec3(float(k%3)-1.0,float((k/3)%3)-1.0,float(k/9)-1.0); vec3 s=g+vec3(hash13(g),hash13(g+7.0),hash13(g+13.0)); float d=distance(x,s); if(d<f1){ f2=f1; f1=d; b=s; } else if(d<f2) f2=d; }
	return vec3(f2-f1,hash13(floor(b*7.0)),length((b/3.4-vec3(0.0,1.35,-0.45))*vec3(1.0,0.8,1.2))); }
void fragment(){
	float weak=clamp((broken+strain)/3.0,0.0,1.0); vec3 hot=dec(vein.rgb); vec3 white=mix(hot,vec3(1.0),0.55);
	if(p.y>mix(3.4,-0.3,fall)+(vnoise(p*7.0)-0.5)*0.7&&fall>0.0) discard;
	if(kind==0&&!raw&&broken>1.5&&p.x<-0.74+(vnoise(p*5.0)-0.5)*0.22) discard; // 石の番人は一枚岩なので、骨で縮めず、肩から先を割って落とす
	vec3 n=normalize(NORMAL)*(FRONT_FACING?1.0:-1.0); vec3 c,em=vec3(0.0); float h=0.0,ro=0.92,sp=0.2; float near=smoothstep(70.0,8.0,length(VERTEX));
	float grain=fbm(p*24.0*(raw?1.0:grow)),wide=fbm(p*3.0+4.0);
	if(kind==0){ float st=fbm(vec3(p.x*2.0,p.y*22.0+wide*4.0,p.z*2.0)); c=mix(vec3(0.060,0.056,0.052),vec3(0.185,0.160,0.128),smoothstep(0.3,0.7,st*0.6+wide*0.4))*(0.5+1.0*grain); h=(grain*0.05+st*0.03); }
	else if(kind==1){ float w=abs(fbm(p*vec3(9.0,5.0,9.0))-0.5)*2.0; float cr=smoothstep(0.10,0.0,w); c=mix(vec3(0.030,0.075,0.105),vec3(0.20,0.33,0.40),wide*wide*1.4)*(0.8+0.4*grain)+cr*vec3(0.10,0.15,0.17); h=cr*0.02+grain*0.012; ro=0.16; sp=0.7; }
	else{ vec3 f=abs(fract(p*4.5)-0.5); float seam=smoothstep(0.455,0.49,max(f.x,max(f.y,f.z))); float scr=vnoise(vec3(p.x*30.0,p.y*320.0,p.z*30.0)); float rust=smoothstep(0.42,0.68,fbm(vec3(p.x*7.0,p.y*2.0,p.z*7.0)+2.0));
		c=mix(vec3(0.080,0.086,0.096)*(0.7+0.5*scr),vec3(0.115,0.050,0.022)*(0.5+grain),rust*0.75)*(1.0-0.65*seam); h=-seam*0.05+scr*0.004; ro=mix(0.38,0.9,rust); sp=0.6; }
	if(blade){ c=vec3(0.30,0.33,0.38)*(0.6+0.6*grain); ro=0.3; } // 降ってくる刃は、錆びずに白く光る
	if(!raw){ c*=1.0-0.75*COLOR.b; c=mix(c,c*0.25,COLOR.g); }
	if(mark){ c=hot*0.012; em=mix(hot,white,clamp(heat*0.18,0.0,0.6))*heat*0.8; }
	if(mark&&kind==1){ float d=p.y<1.7?abs(p.y-1.5)/0.04:length(vec2(p.x/0.055,(p.y-1.98)/0.23)), fire=heat/(1.0+heat*0.45); ro=0.9; sp=0.0; // 氷の番兵の目と帯 (形は creatures/make.py の prism)。縁は暗く、氷の奥で火がともる
		em=mix(hot*0.55,white,smoothstep(0.55,0.0,d)*0.5)*fire*(0.02+(p.y<1.7?0.7:1.5)*pow(smoothstep(1.0,0.0,d),1.8))*(0.75+0.5*vnoise(p*14.0+vec3(0.0,TIME*0.5,0.0))); }
	else if(raw){ if(!blade){ ro=0.95; sp=0.1; } float w=abs(fbm(p*7.0)-0.5)*2.0; em=hot*heat*(smoothstep(4.5,0.5,q.y+wide*2.0)*(0.05+0.8*smoothstep(0.05,0.0,w))); } // 床から突き出た根もとだけが、まだ熱い
	else{
		vec3 s=shard(p*3.4); float rank=s.y*0.55+s.z*0.42; float gone=broken<0.5?-1.0:broken<1.5?0.50:broken<2.5?0.86:9.0;
		if(shell){
			if(rank<gone) discard;
			float open_=smoothstep(1.02-weak*1.25,1.12-weak*1.25,vnoise(p*2.2+5.0)*0.75+s.y*0.12+0.12); // 傷むほど、光のもれる割れ目が増える
			float w=mix(0.030,0.120,weak); float k=smoothstep(w,w*0.25,s.x+(grain-0.5)*0.05); c*=1.0-0.75*smoothstep(0.09,0.02,s.x); h-=smoothstep(0.10,0.0,s.x)*0.10;
			em=mix(hot,white,k*k*weak)*k*open_*heat*(0.5+0.8*weak)+hot*smoothstep(0.30,0.0,s.x)*open_*heat*0.04*weak;
			em+=hot*smoothstep(0.10,0.0,rank-gone)*heat*0.12*step(0.0,gone); // 抜けた穴のふちは、下からの光に染まる
			if(!FRONT_FACING) c*=0.4;
		}else{ // 芯の体: 黒く焼けた岩の奥で、光の筋がうごめく
			float w=abs(fbm(p*5.0+vec3(0.0,TIME*0.05,0.0))-0.5)*2.0; float k=smoothstep(0.16,0.0,w), t=smoothstep(0.045,0.0,w); c*=0.22;
			em=(hot*k*0.16+white*t*0.9)*heat*(0.6+0.2*broken)+hot*heat*0.006*broken; h-=k*0.05; }
	}
	if(!FRONT_FACING&&!raw&&!mark) em=hot*heat*(shell?0.10:0.35)*(0.15+1.3*grain*wide); // 割れ口の奥
	vec3 bn=normalize(qn)*(FRONT_FACING?1.0:-1.0); NORMAL=bump(n,VERTEX,h*near*(raw?0.35:1.0));
	vec3 vn=normalize(inverse(mat3(VIEW_MATRIX))*NORMAL); vn=normalize(mat3(crypt_to)*vn);
	vec3 l=crypt_light(q,vn); float fr=pow(1.0-max(dot(NORMAL,VIEW),0.0),3.0); vec3 lit=c*l*3.2+COLD*crypt_lines*fr*0.05*(kind==0?0.6:1.6)*smoothstep(-0.3,0.6,vn.y+0.4);
	float u=used_to(eye); ALBEDO=enc(c)*u; EMISSION=enc((lit*mix(0.45,1.0,smoothstep(1.5,5.0,q.y))+em)*u); ROUGHNESS=ro; SPECULAR=sp; METALLIC=0.0;
}
