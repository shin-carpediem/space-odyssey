shader_type spatial;
render_mode cull_back;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
// 0漆喰 1木材 2瓦 3石積み 4金属パネル 5布・毛 6樹皮 7岩 8磨いた金属 9なめらか 10屋内の壁 11大きな切り石 12黒い板 13裂けた木
uniform vec4 base:source_color=vec4(1.0);
global uniform float game_time; global uniform vec3 sky_up; global uniform vec3 air_sun; global uniform float earthly;
uniform bool vivid=false; // 色を頂点から取る (花、名のある山)
uniform float sway=0.0; // 風に揺れる量(花)。高いところほど大きく揺れる
uniform float metal=0.0; uniform float rough=0.85; uniform float emit=0.0; uniform int kind=0; uniform float moss=1.0; uniform float lush=0.0; uniform float strata=0.0; // 木肌の苔 (地球の森) / 水平の地層の帯 (赤い一枚岩)。1 を超えると、うねらない
uniform float gather=0.0; // 巨神の割れ目の光を、中ほどに集めて端を暗くする強さ (UV.x が、彫ったときの横の位置)
uniform float crag=0.0; // 名のある高峰と花こう岩の一枚岩 (wonders.gd) を、遠くからも割れた岩に見せる強さ
uniform sampler2D ground:repeat_enable,filter_linear_mipmap_anisotropic; // 木肌の割れ目と苔 (bark.png) か、高峰と花こう岩の割れ (ground.png。まわりの山 terrain.gdshader と同じ絵)。どちらも world/ground.py が作る
#include "emerge.gdshaderinc"
uniform float vein=0.0; // 割れ口に走る、細い光の筋 (宙に止まった黒い立方体)
uniform float fresh=0.0; // 割れ口 (breakage.gd)。地球の夜は、まわりの面より白く浮かないように沈める
uniform vec2 inlay=vec2(0.0); // 11: 床の中心から縁まで (x, z)。縁に沿って金の帯がめぐる。負なら帯もずらしもない白い外板で、箱の面ごとの大きさで、継ぎ目を箱の向きに合わせる / 12: x が升の大きさ。y が 1 なら、升と線は上を向いた平らな面だけで、丸い所と横の面は黒いまま / 4: x が緑青の濃さ / 9: 負なら、箱の面ごとの長さと 1 (光る帯の枠と継ぎ目)
uniform vec3 trace:source_color=vec3(0.1,0.55,1.0); // 黒い板の、光る線の色 / 金属パネルの、緑青の色
uniform float star=0.0; // star: 空気のない星の遺構。日かげでも、切り石の上の縁と、基壇の段だけが星明かりで読める
#include "dent.gdshaderinc"
varying float char_; // 焼け跡の花と倒木は、草と一緒に焦げる
#ifdef REBIRTH
#include "rebirth.gdshaderinc"
#endif
varying vec3 p; varying vec3 n; varying float mossy; varying vec3 grain; varying vec2 peel_at; // 苔の付きやすさ: 北を向く面と、上を向く面 / 幹や枝の軸から見た実寸の場所 (z が軸に沿う長さ) / 木肌の絵の場所。周をぐるりと整数回で巻く
void vertex(){
#ifdef REBIRTH
	re_p=VERTEX;
#endif
	p=VERTEX; n=NORMAL; mossy=0.0; if(reach>0.0) VERTEX*=emerge(MODEL_MATRIX[3].xyz+INSTANCE_CUSTOM.xyz+dent_mid(MODEL_MATRIX[3].xyz+INSTANCE_CUSTOM.xyz),MAIN_CAM_INV_VIEW_MATRIX[3].xyz,INSTANCE_CUSTOM.w);
	if(lush>0.0){ vec3 u=normalize(MODEL_MATRIX[1].xyz), w=normalize(mat3(MODEL_MATRIX)*NORMAL); grain=vec3(vec2(cos(UV2.x),sin(UV2.x))*COLOR.r*2.0,UV2.y)*length(MODEL_MATRIX[0].xyz); peel_at=vec2(UV2.x/6.2831853*floor(COLOR.a*16.0+0.5),grain.z*0.7); mossy=dot(w,normalize(vec3(0.0,1.0,0.0)-u*u.y+1e-4))*0.6+dot(w,u)*0.9; }
	if(kind==7||kind==13) p*=length(MODEL_MATRIX[0].xyz); // 岩の模様は実寸で。大岩で模様が引き伸びない
	if(mess_n>0&&sway>0.0) VERTEX.y*=crushed(MODEL_MATRIX[3].xyz);
	if(sway>0.0){ vec3 o=MODEL_MATRIX[3].xyz; float ph=game_time*1.7+o.x*0.9+o.z*0.7; float k=VERTEX.y*VERTEX.y*sway; VERTEX.x+=(sin(ph)+0.5*sin(ph*2.3)+0.8)*k; VERTEX.z+=cos(ph*0.8)*k; }
	char_=0.0; if(dent_n>0||trench_near(MODEL_MATRIX[3].xyz-dent_at,dent_R)){ vec2 cut; vec3 move=dent_stand(MODEL_MATRIX,cut); if(reach>0.0||sway>0.0){ char_=max(charred(MODEL_MATRIX[3].xyz),cut.x); if(sway>0.0) VERTEX*=burnt_off(MODEL_MATRIX[3].xyz)*cut.y; } VERTEX+=move; }
}
float seam(float x,float w){ return smoothstep(w,w*0.35,0.5-abs(fract(x)-0.5)); }
// 岩のひび。升 (1 升 = 1) ごとに、傾いた割れ面を一枚、広さを限って置く。岩の肌と交わる所は、先が細って途切れる短い線になり、輪にならない。bend: 割れ面の折れ曲がり
float splits(vec3 q,float bend,float thick){
	vec3 b=floor(q-0.5); float most=0.0;
	for(int i=0;i<8;i++){
		vec3 cell=b+vec3(float(i&1),float((i>>1)&1),float(i>>2)); vec3 r=vec3(hash13(cell+7.3),hash13(cell+31.7),hash13(cell+59.1)); vec3 d=q-cell-0.5-(r-0.5)*0.4;
		float way=r.x*17.0, tip=fract(r.y*13.0)*1.6-0.8, k=1.0-length(d)/mix(0.45,0.8,fract(r.z*11.0)); if(k<=0.0) continue;
		vec3 v=vec3(cos(way)*sqrt(1.0-tip*tip),tip,sin(way)*sqrt(1.0-tip*tip)); float w=thick*sqrt(k); most=max(most,smoothstep(w,w*0.3,abs(dot(d,v)+bend))*smoothstep(0.0,0.25,k));
	}
	return most;
}
// 木肌の絵を一枚読む。x 割れ目の高さ y 苔の毛 zw 画面の一画素ぶんの高さの差 (絵が持つ傾きから解くので、画素の四角が出ない)
vec4 peel(vec2 q,vec2 dx,vec2 dy){ vec4 t=textureGrad(ground,q,dx,dy); vec2 s=(t.gb-0.5)*240.0; return vec4(t.r,t.a,dot(s,dx),dot(s,dy)); }
void fragment(){
#ifdef REBIRTH
	vec3 re=re_stage(re_one,re_p,length(VERTEX)); if(re.x<0.0) discard;
#endif
	vec3 base_c=dec(vivid?COLOR.rgb:base.rgb);
	vec3 a=abs(n); vec2 q=a.y>max(a.x,a.z)?p.xz:(a.x>a.z?p.zy:p.xy);
	float dist=length(VERTEX); float near=smoothstep(45.0,5.0,dist); float mid=smoothstep(260.0,30.0,dist);
	vec3 c=base_c; float ro=rough; float h=0.0; float me=metal; vec2 rise=vec2(0.0);
	float g=fbm(p*0.9); vec3 stars=vec3(0.0); float lamp=1.0;
	if(kind==0||kind==10){
		float f=vnoise(p*11.0), ff=vnoise(p*55.0);
		c*=mix(0.72,1.18,g)*mix(1.0,0.86+0.28*f,mid)*mix(1.0,0.92+0.16*ff,near);
		if(kind==0) c*=1.0-0.22*smoothstep(0.5,0.8,vnoise(vec3(p.x*2.5,p.y*0.25,p.z*2.5)))*(1.0-a.y); // 雨だれ
		h=(f*0.010+ff*0.003)*near;
	}else if(kind==1){
		float id=floor(q.x/0.24); float s=seam(q.x/0.24,0.05);
		float gr=fbm(vec3(q.x*26.0,q.y*1.6+hash13(vec3(id,1.0,2.0))*9.0,id*3.7));
		float ring=sin((gr*9.0+q.x*20.0)*2.0)*0.5+0.5;
		c*=(0.7+0.5*hash13(vec3(id,7.0,3.0)))*mix(1.0,0.62+0.7*gr,mid)*mix(1.0,0.86+0.2*ring,near)*(1.0-0.65*s*mid);
		h=(gr*0.004-s*0.012)*near; ro=mix(0.55,0.85,gr);
	}else if(kind==2){
		float v=q.y/0.42; float row=floor(v); float u=q.x/0.36+0.5*mod(row,2.0); float fv=fract(v), fu=fract(u)-0.5;
		c*=(0.68+0.55*hash13(vec3(floor(u),row,4.0)))*mix(1.0,0.45+0.75*smoothstep(0.0,0.25,fv),mid)*mix(0.8,1.1,g);
		h=((1.0-fv)*0.05+(0.25-fu*fu)*0.12)*mid; ro=0.6;
	}else if(kind==3){
		float v=q.y/0.8; float row=floor(v); float u=q.x/1.7+0.5*mod(row,2.0)+hash13(vec3(row,2.0,1.0))*0.2;
		float s=max(seam(u,0.022),seam(v,0.045)); float f=fbm(p*5.0);
		c*=(0.78+0.4*hash13(vec3(floor(u),row,9.0)))*mix(0.75,1.15,g)*mix(1.0,0.7+0.6*f,mid)*(1.0-0.5*s*mid);
		h=(f*0.035-s*0.05)*mid;
		if(star>0.0){ float tread=step(0.4,p.y)*step(p.y,1.6)*step(44.0,length(p.xz)); float lip=smoothstep(0.80,0.93,fract(v))*(1.0-a.y); lip=mix(lip,smoothstep(0.62,0.9,fract(p.y*2.0-0.01)),tread*(1.0-a.y));
			stars=vec3(0.55,0.68,1.0)*star*(0.6+0.8*f)*(lip*(0.4+0.6*hash13(vec3(floor(u),row,3.0)))*mix(0.007*smoothstep(0.38,0.62,vnoise(p*vec3(1.3,0.7,1.3)+4.0)),0.022,tread)*mid+tread*a.y*0.012); }
	}else if(kind==4){
		vec2 e=vec2(q.x/1.5,q.y/0.85); vec2 id=floor(e); float s=max(seam(e.x,0.012),seam(e.y,0.02));
		vec2 rv=abs(fract(e*vec2(6.0,4.0))-0.5)/vec2(6.0,4.0)*vec2(1.5,0.85); float edge=step(0.44,abs(fract(e.x)-0.5))+step(0.42,abs(fract(e.y)-0.5));
		float riv=smoothstep(0.018,0.010,length(rv))*min(edge,1.0);
		float sc=vnoise(vec3(q.x*3.0,q.y*90.0,1.0));
		c*=(0.82+0.3*hash13(vec3(id,5.0)))*mix(0.78,1.12,g)*(1.0-0.6*s*mid)*mix(1.0,0.9+0.2*sc,inlay.x>0.0?0.0:near);
		if(inlay.x>0.0){ sc=fbm(p*6.0); float old=smoothstep(0.50,0.78,fbm(p*0.33)*0.75+fbm(p*2.2+5.0)*0.35+0.10*s*mid); c=mix(c*mix(0.72,1.10,sc),dec(trace)*(0.45+0.6*sc),old*inlay.x); me*=1.0-old; } // 野ざらしの真鍮: 筋の代わりに細かなくすみ、継ぎ目から広がる緑青
		ro=clamp(rough+(g-0.5)*0.5+(sc-0.5)*0.15,0.1,1.0); h=(riv*0.006-s*0.012)*near;
	}else if(kind==5){
		float f=vnoise(vec3(q*vec2(34.0,16.0),g*4.0)), w=sin(q.x*260.0)*sin(q.y*260.0);
		c*=mix(0.78,1.14,g)*mix(1.0,0.82+0.36*f,near); h=(f*0.006+w*0.0008)*near; ro=0.95;
	}else if(kind==6){
		float an=atan(p.z,p.x)*3.0, al=p.y; vec3 gr=grain+vec3((g-0.5)*0.22,(g-0.5)*-0.16,0.0); // 筋は少しうねる
		float r=lush>0.0?vnoise(gr*vec3(7.0,7.0,1.1))*0.5+vnoise(gr*vec3(27.0,27.0,3.6)+4.0)*0.5:vnoise(vec3(an*2.6,al*1.3,1.0))*0.6+vnoise(vec3(an*7.0,al*4.0,4.0))*0.4;
		c*=mix(lush>0.0?0.85:0.45,lush>0.0?1.05:1.3,r)*mix(0.8,1.15,g); h=r*0.05*mid; ro=0.95; // 老木では、ぼやけた太い筋を弱め、割れ目の質感に任せる
		if(lush>0.0){
			vec2 q=peel_at, dx=dFdx(q), dy=dFdy(q); float seen=smoothstep(26.0,12.0,dist), close=smoothstep(7.0,3.0,dist); vec4 t=vec4(0.63,0.54,0.0,0.0);
			if(seen>0.0){ t=peel(q,dx,dy); if(close>0.0) t=mix(t,peel(q*3.0+0.37,dx*3.0,dy*3.0)*vec4(1.0,1.0,0.33,0.33),vec4(0.45,0.65,0.4,0.4)*close); } // 少し離れた幹にも、割れ目のくっきりした筋。間近では、同じ絵を細かく重ね、皮のかけらと苔の一本ずつまで見せる
			// 根もとと北側から這い上がる苔。割れ目に先に付き、日の当たる側には地衣の斑
			float cover=mossy+lush*0.9-0.75-max(p.y-0.4,0.0)*0.22/max(lush,0.2)+(g-0.5)*1.5+(vnoise(p*3.1)-0.5)*0.9-(r-0.5)*0.5-(t.x-0.63)*0.7*seen; float m=smoothstep(0.0,0.28,cover);
			if(seen<1.0){ float fur=min(abs(vnoise(gr*vec3(13.0,13.0,1.7)+7.0)-0.5)*3.2,1.0)*0.6+vnoise(gr*vec3(55.0,55.0,9.0)+2.0)*0.4; c*=mix(1.0,mix(0.62,1.2,smoothstep(0.25,0.7,fur)),mid*(1.0-seen)); } // 絵の届かない遠くの、深い割れ目
			c=mix(c,vec3(0.16,0.17,0.13),smoothstep(0.5,0.72,vnoise(p*4.3+3.0)*0.6+vnoise(p*11.0)*0.4+(t.x-0.63)*0.35*seen)*0.4*(1.0-m)*min(lush,1.0));
			c=mix(c,mix(vec3(0.018,0.030,0.008),vec3(0.085,0.115,0.026),(vnoise(p*17.0)*0.5+0.25)*mix(0.75,1.2,g)),m*0.93);
			c*=mix(1.0,mix(0.95+(t.x-0.63)*mix(0.75,1.25,close),0.12+1.65*t.y,m),seen); h*=1.0-seen; rise=t.zw*mix(0.007+0.015*close,0.006,m)*seen;
		}
	}else if(kind==7){
		float f, ff, wall=0.0;
		if(crag>0.0){
			vec3 w=pow(a,vec3(6.0)); w/=w.x+w.y+w.z; vec3 u=p*0.021, v=p.yzx*0.12; ff=texture(ground,v.yz).b*w.y+texture(ground,v.zx).b*w.z+texture(ground,v.xy).b*w.x; f=texture(ground,u.yz).b*w.x+texture(ground,u.zx).b*w.y+texture(ground,u.xy).b*w.z;
			c*=mix(1.0,0.52+0.48*f+0.56*ff,crag); if(near>0.0) c*=mix(1.0,0.7+0.6*vnoise(p*3.0),near); wall=(f*2.4*smoothstep(1500.0,250.0,dist)+ff*0.55*mid)*crag;
		}else{
			if(strata>1.0) mid=smoothstep(110.0,30.0,dist); // 地層を刻んだ谷は、画面を広く占める。形と縞で見せ、細かな模様は近くだけにして、ひびは入れない
			f=strata>1.0&&mid==0.0?vnoise(p*2.4)*0.5+vnoise(p*4.87+17.1)*0.25+0.11:fbm(p*2.4); ff=mid>0.0?fbm(p*9.0):0.5; float fg=near>0.0?fbm(p*38.0):0.5; float cr=mid>0.0&&strata<=1.0?splits(p*0.55,abs(fract(vnoise(p*1.3)*2.0)-0.5)*0.14+(ff-0.5)*0.03,0.012+dist*0.00025):0.0; // ひびは細く、縁をざらつかせる。太くなめらかだと大理石の筋に見える
			c*=mix(0.55,1.35,f)*mix(1.0,0.75+0.5*ff,mid)*mix(1.0,0.7+0.6*fg,near)*(1.0-0.4*cr*mid); h=(f*0.12+ff*0.04-cr*0.03)*mid+fg*0.012*near;
		}
		if(strata>0.0){ float y=p.y+((g-0.5)*2.0+vnoise(p*0.05)*5.0)*(strata>1.0?0.22:1.0); c*=mix(1.0,mix(0.64,1.28,smoothstep(0.25,0.75,vnoise(vec3(y*0.33,3.0,1.0))*0.65+vnoise(vec3(y*1.1,7.0,1.0))*0.35)),min(strata,1.0)*smoothstep(0.97,0.8,n.y)); } // 色の濃い層と薄い層が、壁に水平に重なる
		c=mix(c,vec3(0.10,0.14,0.04),smoothstep(0.55,0.75,f)*smoothstep(0.3,0.9,n.y)*0.5*moss); // 苔
		if(vivid){ float s=smoothstep(0.4,0.6,COLOR.a+((f-0.5)*0.4+(ff-0.5)*0.25)*mid); vec3 white=vec3(0.80,0.86,0.95)*mix(0.86,1.06,f);
			if(crag>0.0){ float fold=smoothstep(0.75,1.25,COLOR.g/0.31), day=smoothstep(0.05,0.45,dot(sky_up,air_sun)); // 高峰の雪: 日に背く面とくぼみ (頂点の明るさ) は淡い青に沈み、尾根の筋が雪の中でも読める。日が低いときと夜は、もともと白飛びしないので明るいまま
				white=mix(mix(vec3(0.40,0.48,0.62),vec3(0.76,0.81,0.88),fold),mix(vec3(0.13,0.19,0.30),vec3(0.46,0.48,0.50),smoothstep(0.0,0.85,dot(normalize(mat3(MODEL_MATRIX)*n),air_sun))*fold),day)*mix(0.9,1.05,f); }
			c=mix(c,white,s); h*=1.0-0.75*s; wall*=1.0-0.8*s; ro=mix(ro,0.6,s); } h+=wall; // 名のある山の雪 (wonders.gd の _carved)。縁は岩の凹凸に沿ってちぎれる
		float e=dot(sky_up,air_sun); float dark=smoothstep(0.05,-0.25,e); // 地球の月明かりと朝夕の靄の中では、赤い岩も色を失い、まわりの岩になじむ
		c=mix(c,vec3(dot(c,vec3(0.25,0.55,0.2)))*mix(vec3(1.12,1.0,0.88),vec3(0.92,1.0,1.1),dark),earthly*(0.65*smoothstep(0.36,0.08,e)+0.15*dark));
	}else if(kind==8){
		float sc=vnoise(vec3(q.x*4.0,q.y*120.0,2.0)); ro=clamp(rough+(g-0.45)*0.35+(sc-0.5)*0.1*near,0.05,1.0); c*=mix(0.8,1.1,g);
	}else if(kind==11){ // 4m×3m の切り石を、半分ずつずらして敷く。石ごとに色が違い、うすい汚れが広がる
		if(inlay.x<0.0) q=fract(UV*vec2(3.0,2.0))*-inlay;
		vec2 e=vec2(q.x/4.0,q.y/3.0); float clean=step(inlay.x,-0.5); e.x+=0.5*mod(floor(e.y),2.0)*(1.0-clean); vec2 id=floor(e); float far=smoothstep(mix(420.0,170.0,clean),mix(60.0,40.0,clean),dist), f=vnoise(p*7.0), s=max(seam(e.x,0.011),seam(e.y,0.015)), old=vnoise(p*0.16)*0.6+vnoise(p*0.55+7.0)*0.4;
		c*=0.80*mix(1.0,mix(0.74,0.92,clean)+mix(0.34,0.12,clean)*hash13(vec3(id,6.0)),far)*mix(mix(mix(0.90,0.66,far),0.98,clean),1.08,smoothstep(0.25,0.7,old))*mix(1.0,0.86+0.28*f,mid)*(1.0-0.62*s*far); c=mix(c,c*vec3(0.78,0.70,0.54),smoothstep(0.5,0.75,vnoise(p*0.38+3.0))*0.7*far*(1.0-clean));
		h=(f*0.008-s*0.03)*near;
		if(inlay.x>0.0&&a.y>0.9){ vec2 o=inlay-abs(p.xz); float d=min(o.x,o.y), w=max(fwidth(d),0.02); // 縁の帯と、その内側の細い線
			float band=max(smoothstep(0.45+w,0.45,abs(d-2.6)),smoothstep(0.08+w,0.08,abs(d-3.9)))*step(0.0,d); c=mix(c,dec(vec3(0.80,0.55,0.18))*(0.75+0.35*f),band); me=mix(me,0.35,band); ro=mix(ro,0.34,band); h*=1.0-band; }
	}else if(kind==12){ // 黒い板。升ごとに、わずかに向きが違い、見る角度で鈍く照り返す。升の境に、空と地面の六角の光と同じ色の、細い目地
		vec2 e=q/inlay.x, id=floor(e), d=0.5-abs(fract(e)-0.5), w=max(fwidth(e),vec2(0.003)); vec3 hue=dec(trace); if(trace.b>trace.r) hue=mix(hue,hue.zxy,smoothstep(0.3,0.7,vnoise(p*0.06)));
		vec3 lean=normalize(NORMAL+(vec3(hash13(vec3(id,1.0)),hash13(vec3(id,2.0)),hash13(vec3(id,3.0)))-0.5)*0.22); float edge=pow(1.0-clamp(dot(lean,normalize(VIEW)),0.0,1.0),3.0), wear=vnoise(p*1.7)*0.6+vnoise(p*6.0)*0.4*mid;
		vec2 l=smoothstep(w*2.0,w,d)*min(vec2(0.007)/w,1.0); float line=max(l.x,l.y);
		float flat_=n.y>0.98&&length(fwidth(n))<0.02*length(fwidth(p))?1.0:0.0, here=smoothstep(170.0,40.0,dist)*mix(1.0,flat_,step(0.5,inlay.y)); c*=1.0+hash13(vec3(id,4.0))*0.8*here; ro=clamp(rough+(0.10+0.34*hash13(vec3(id,5.0))+(wear-0.5)*0.2)*here,0.05,1.0); // 遠くでは、升も線も消えて、ただの黒
		stars=mix(vec3(0.10,0.11,0.17),hue,0.08*(1.0-inlay.y))*(1.0-0.7*inlay.y)*here*(0.008+0.11*edge)*(0.6+0.8*wear)*(0.6+0.8*hash13(vec3(id,6.0)))+hue*line*0.15*here;
	}else if(kind==13){ // 繊維は縦に通る。立った面では長い筋、上を向いた面では細かな木口になる
		vec3 s=vec3(p.x,p.y*0.045,p.z); float fine=smoothstep(10.0,3.0,dist), slab=vnoise(s*11.0+2.0), thread=vnoise(s*42.0), hair=fine>0.0?vnoise(s*130.0):0.5;
		c*=mix(0.85,1.12,g)*mix(1.0,0.5+0.95*slab,mid)*mix(1.0,0.32+1.3*thread,near)*mix(1.0,0.72+0.56*hair,fine); h=(slab*0.03+thread*0.012)*near+hair*0.003*fine; ro=0.92;
	}else{ c*=mix(0.93,1.05,g);
		if(inlay.x<0.0){ q=fract(UV*vec2(3.0,2.0))*-inlay; lamp=mix(0.10,1.0,smoothstep(0.10,0.26,min(q.y,1.0-q.y)))*(1.0-0.9*seam(q.x/2.6,0.04)*mid)*(0.75+0.25*cos(q.x*0.483)); c=mix(vec3(0.10,0.12,0.14),c*0.30,lamp); } // 光る帯: 縁の枠と、2.6m ごとの継ぎ目が、灯りより暗い
	}
	if(fresh>0.0){ float dark=earthly*smoothstep(0.05,-0.25,dot(sky_up,air_sun)); c=mix(c,vec3(dot(c,vec3(0.25,0.55,0.2)))*vec3(0.92,1.0,1.1),dark)*(1.0-0.45*dark); }
	float top=max(c.r,max(c.g,c.b)); c*=1.0/(1.0+0.4*top*top); // 白い壁や石も、日なたで陰影が残る明るさに収める
	c=mix(c,vec3(0.030,0.026,0.022),char_*0.85);
	float ebb=exp(-UV.x*UV.x*gather); ALBEDO=c*ebb; METALLIC=me; ROUGHNESS=ro; SPECULAR=0.4; EMISSION=base_c*emit*lamp*ebb+stars;
	if(vein>0.0){ float v=abs(vnoise(p*0.3+vnoise(p*1.1)*0.35)-0.5), w=fwidth(v), k=smoothstep(0.02+w,0.006,v)*min(0.02/max(w,1e-4),1.0)*smoothstep(0.45,0.6,vnoise(p*0.17+9.0)); EMISSION+=mix(vec3(1.0,0.1,0.55),vec3(0.1,0.75,1.0),step(0.5,vnoise(p*0.09+3.0)))*k*vein; }
	if(kind==6) NORMAL=tilt(NORMAL,VERTEX,vec2(dFdx(h),dFdy(h))+rise); else if(h!=0.0){ vec3 bare=NORMAL; NORMAL=bump(NORMAL,VERTEX,h); if(kind==7&&earthly>0.0) NORMAL=graze(bare,NORMAL,(VIEW_MATRIX*vec4(air_sun,0.0)).xyz); }
#ifdef REBIRTH
	ALBEDO=mix(ALBEDO,re_dust*(0.6+0.7*vnoise(re_p*6.0)),re.x)*(1.0-re.z); EMISSION=EMISSION*(1.0-re.x)*(1.0-re.z)+re_light*re.y;
#endif
	ALBEDO=enc(ALBEDO); EMISSION=enc(EMISSION);
}
