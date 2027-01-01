shader_type spatial;
render_mode cull_disabled,alpha_to_coverage,specular_disabled; // 照り返しは付けない。低い日が葉をかすめると、葉の色を失って白く光る
#include "screen.gdshaderinc"
global uniform float game_time; global uniform vec3 sky_up; global uniform vec3 air_sun; global uniform float earthly; global uniform float sun_block; global uniform vec4 pale; // 夜空でいちばん明るい星 (world/heavens.gd)
global uniform vec4 sweep; // 低く飛ぶ光の矢の下 (magic/volley.gd)。放った所と、強さ
#include "noise.gdshaderinc"
#include "emerge.gdshaderinc"
#include "dent.gdshaderinc"
uniform vec4 col:source_color; uniform int mode=0; // 0広葉 1針葉 2草 4地球の森の木 5羊歯 6落ち葉
uniform float wind=1.0; uniform sampler2D twig:filter_linear_mipmap_anisotropic,repeat_disable; // 小枝と葉 (world/ground.py が作る)
uniform sampler2D clump:filter_linear_mipmap_anisotropic,repeat_disable; // 遠くの葉むら。mode 4 の色: g 樹冠の奥ほど暗い / b 1小枝 0.5葉むら 0木肌
#ifdef REBIRTH
#include "rebirth.gdshaderinc"
#endif
varying vec2 crown; varying float char_; // 焼け跡に立つ草は、地面 (terrain.gdshader) と一緒に焦げる
varying float arid; varying float tone; varying float top; varying float dry; varying float gust; varying float ny; varying float swept;
void vertex(){
#ifdef REBIRTH
	re_p=VERTEX;
#endif
	vec3 o=MODEL_MATRIX[3].xyz; tone=hash13(floor(MODEL_MATRIX[0].xyz*400.0)); top=VERTEX.y;
	float k=mode==2?VERTEX.y*VERTEX.y*0.35:max(VERTEX.y-1.0,0.0)*0.014+fract(UV.x)*0.03;
	crown=COLOR.gb; if(mode==5) k=VERTEX.y*0.05; if(mode==6) k=0.0;
	arid=mode==2?1.0-COLOR.r:0.0; ny=NORMAL.y; dry=vnoise(o*0.035); gust=wind>0.0?0.6+0.8*vnoise(vec3(o.xz*0.02+game_time*0.25,o.y*0.02)):0.0; // 風は波になって草原を渡る
	float ph=game_time*1.7+tone*6.0+VERTEX.x*0.7;
	VERTEX.x+=(sin(ph)+0.5*sin(ph*2.3)+(mode==2?gust*2.0:0.0))*k*wind*gust; VERTEX.z+=cos(ph*0.8)*k*wind*gust;
	swept=0.0; if(mode==2&&sweep.w>0.0){ vec3 w=o-sweep.xyz; float d=length(w); swept=sweep.w*smoothstep(45.0,12.0,d)*smoothstep(1.0,4.0,d)*pow(0.5+0.5*sin(d*0.4-game_time*30.0+tone*1.5),2.0); // 明るみは、矢と同じく奥へ走る
		VERTEX+=normalize(w*mat3(MODEL_MATRIX))*vec3(1.0,0.0,1.0)*VERTEX.y*VERTEX.y*(0.5+0.3*sin(game_time*31.0+tone*9.0))*swept; }
	if(mess_n>0&&(mode==2||reach>0.0)) VERTEX.y*=crushed(o);
	if(reach>0.0) VERTEX*=emerge(o+INSTANCE_CUSTOM.xyz+dent_mid(o+INSTANCE_CUSTOM.xyz),MAIN_CAM_INV_VIEW_MATRIX[3].xyz,INSTANCE_CUSTOM.w);
	char_=mode==2?1.0-COLOR.a:0.0; // 溝や穴が動き終わって置き直した草は、焦げた度合いを株の色に持つ (world/planet.gd の _press)
	if(dent_n>0||trench_near(o-dent_at,dent_R)){ vec2 cut; vec3 move=dent_stand(MODEL_MATRIX,cut);
		if(mode==2||reach>0.0){ char_=max(char_,max(charred(o),cut.x)); if(reach>0.0) VERTEX*=burnt_off(o)*cut.y; }
		if(mode==6) VERTEX*=smoothstep(0.3,0.05,length(dented(normalize(o-dent_at),length(o-dent_at)-dent_R,vec3(0.0)).xyz)); // 地面が傾いた所では、積もった落ち葉は滑り落ちる
		VERTEX+=move;
	}
}
void fragment(){
#ifdef REBIRTH
	vec3 re=re_stage(re_one+vec4(re_one.y*0.4,0.0,0.0,0.0),re_p,length(VERTEX)); if(re.x<0.0||re.z>0.0) discard; // 葉は、幹のあとから
#endif
	vec3 c=dec(col.rgb)*(0.72+0.5*tone); c=mix(c,vec3(dot(c,vec3(0.3,0.6,0.1)))*vec3(1.1,1.0,0.6),0.3); // 生の緑は鮮やかすぎる。くすんだ草色へ寄せる
	if(mode==2){ c=mix(c,vec3(0.38,0.33,0.15)*(0.7+0.5*tone),clamp(smoothstep(0.45,0.75,dry)*0.75+arid*0.8,0.0,0.9)); c*=mix(0.5,1.3,clamp(top*1.4,0.0,1.0)); c=mix(c,c*vec3(1.25,1.2,0.7),smoothstep(0.45,0.75,top)*0.5); } // 根元は暗く、穂先は黄ばむ。所々に枯れ草
	else{
		float al=0.0; float shade=1.0; vec2 uv=fract(UV);
		if(mode==4){
			vec2 px=max(abs(dFdx(UV)),abs(dFdy(UV))); float mip=log2(max(max(px.x,px.y)*(crown.y>0.75?512.0:256.0),1.0));
			vec4 lf=crown.y>0.75?textureGrad(twig,UV*0.5,dFdx(UV)*0.5,dFdy(UV)*0.5):textureGrad(clump,UV*0.5,dFdx(UV)*0.5,dFdy(UV)*0.5);
			al=lf.a*(1.0+mip*(crown.y>0.75?0.42:0.12)); shade=(0.3+1.0*lf.r)*mix(0.28,1.15,crown.x)*(crown.y>0.75?1.0:0.72); // 大きな板は葉どうしの陰を持たないので、近くの木に合わせて暗くする // 縮んだ絵は薄くなるので、そのぶん濃く戻す。樹冠の奥は葉どうしの陰で暗い
			if(!IN_SHADOW_PASS&&pale.w<1.0){ // 明るい星の手前だけ、葉の細かなすき間をふさぐ。白いかけらが、光る葉に見えるため
				float near_pale=smoothstep(1.0+(pale.w-1.0)*4.0,pale.w,dot(-VIEW,(VIEW_MATRIX*vec4(pale.xyz,0.0)).xyz));
				if(near_pale>0.0) al=max(al,(crown.y>0.75?textureGrad(twig,UV*0.5,dFdx(UV)*0.5+vec2(0.08,0.0),dFdy(UV)*0.5+vec2(0.0,0.08)):textureGrad(clump,UV*0.5,dFdx(UV)*0.5+vec2(0.08,0.0),dFdy(UV)*0.5+vec2(0.0,0.08))).a*3.0*near_pale);
			}
			if(IN_SHADOW_PASS&&crown.y<0.75) al*=step(0.24,lf.r); // 影には、葉のすき間からこぼれる日を残す
			if(crown.y<0.25){ al=1.0; shade=1.0; c=mix(vec3(0.072,0.056,0.043)*(0.6+0.8*vnoise(vec3(top*7.0,ny*5.0,tone*30.0))),vec3(0.045,0.058,0.020),smoothstep(2.6,0.2,top)*0.65); } // 遠くの幹も、根もとは苔むす
		}else if(mode==5){ // 羊歯: 葉軸から両側へ並ぶ小葉
			float x=uv.x, y=abs(uv.y-0.5)*2.0; float len=sin(3.1416*pow(clamp(x,0.0,1.0),0.62))*0.92+0.02; float q=x*14.0-y*1.6; float s=abs(fract(q)-0.5);
			float fine=clamp(1.4-fwidth(q)*2.2,0.0,1.0); al=step(y,len)*mix(1.0,step(s,0.33*(1.0-0.8*y/len)+0.02),fine); al=max(al,step(y,0.03)); shade=(0.45+0.7*x)*mix(1.0,mix(0.45,1.3,1.0-s*2.0),fine)*(0.55+0.75*crown.x); // 遠くでは小葉を分けない(ちらつく)
			c=mix(c,vec3(0.070,0.052,0.030),step(0.9,tone)*0.85); c*=0.85*mix(0.2,1.0,smoothstep(0.0,0.5,top))*(0.75+0.5*vnoise(vec3(uv.x*9.0,floor(q),tone*9.0))); // 所々に枯れた株。株の中ほどは暗い
		}else if(mode==6){ // 木の根もとに吹きだまった落ち葉。twig には地面の質感 (world/ground.png) を渡す
			vec2 g=UV*0.85; vec4 lf=textureGrad(twig,fract(uv*0.85+crown),dFdx(g),dFdy(g)); vec2 e=abs(uv-0.5)*2.0; al=smoothstep(0.42,0.62,lf.a+0.25-0.45*dot(e,e)); c=mix(vec3(0.034,0.021,0.013),vec3(0.088,0.060,0.032),fract(lf.a*7.0+tone+top*9.0))*(0.35+0.9*lf.a);
		}else if(mode==0){
			vec4 lf=texture(twig,UV*0.5); al=lf.a; shade=0.35+0.95*lf.r;
			vec2 fc=uv-0.5; float fa=atan(fc.y,fc.x)+tone*40.0; float fill=smoothstep(22.0,60.0,length(VERTEX))*step(length(fc),0.34+0.07*sin(fa*5.0)+0.04*sin(fa*11.0+1.7)); // 遠くの葉むらは一枚ずつ抜かず、丸い塊にまとめる(細かな抜きは遠目にちらつく)
			if(al<0.5&&fill>0.5){ al=1.0; shade=0.5+0.3*uv.y; } // 葉むらの縁は不ぞろいに。まん丸だと円盤に見える。近くの木は葉が互いに影を落とすので、そのぶん暗くして合わせる
		}else{
			float x=uv.x, y=uv.y-0.5; float len=0.46*(1.0-x*0.75);
			float s=fract((x-abs(y)*0.7)*26.0); al=max(step(abs(y),len)*step(0.42,s)*step(0.02,x),step(abs(y),0.018)); shade=0.65+0.6*abs(y)/len+0.3*x;
		}
		ALPHA=al; ALPHA_SCISSOR_THRESHOLD=0.35; ALPHA_ANTIALIASING_EDGE=0.6; c*=shade;
		if(mode!=6) c*=mix(vec3(0.72,0.9,0.86),vec3(1.0),smoothstep(0.0,0.3,tone))*mix(vec3(1.0),vec3(1.22,1.02,0.6),smoothstep(0.6,1.0,tone)*0.6); // 一本ごとに、暗い青緑から黄みの緑まで
		c*=mix(0.5,1.15,smoothstep(-0.5,0.7,ny)); c=mix(c,c*vec3(1.3,1.08,0.5),smoothstep(0.55,0.85,dry)*0.55); c=mix(c,c*vec3(0.7,0.85,0.75),smoothstep(0.45,0.15,dry)*0.5); // 樹冠の下は暗く、木立ごとに色が違う
	}
	c=mix(c,vec3(0.030,0.026,0.022),char_*0.85);
	if(mode==6) c*=1.0+0.35*sun_block; // 地面 (terrain.gdshader) と同じく、夜だけ明るく
	if(!FRONT_FACING) NORMAL=-NORMAL;
	ALBEDO=c; BACKLIGHT=c*0.7;
	float e=dot(sky_up,air_sun); if(mode==4&&earthly>0.0&&e>-0.08&&e<0.32){ // 低い日を背にした樹冠のふちだけ、日が葉を透けて淡い金色に見える。白くはならず、影の中でも光らない
		vec3 sv=normalize((VIEW_MATRIX*vec4(air_sun,0.0)).xyz); float edge=1.0-abs(dot(NORMAL,VIEW)); if(reach>0.0) edge*=0.85*smoothstep(0.6,0.95,crown.x); // 低木は小さく、どの葉もふちに近い。外側の葉だけ、弱く
		float low=smoothstep(-0.1,0.7,-dot(VIEW,sv))*smoothstep(-0.08,-0.02,e)*smoothstep(0.32,0.12,e)*(1.0-char_);
		ALBEDO=mix(c,dot(c,vec3(0.3,0.6,0.1))*vec3(1.7,1.1,0.4),low*edge*0.3); BACKLIGHT+=vec3(1.8,0.8,0.15)*edge*edge*low;
	}
	ALBEDO=enc(ALBEDO); BACKLIGHT=enc(BACKLIGHT); EMISSION=enc(vec3(0.055,0.20,0.66)*swept*clamp(top*1.6,0.1,1.0)*(0.4+0.6*c.g/0.2));
}
