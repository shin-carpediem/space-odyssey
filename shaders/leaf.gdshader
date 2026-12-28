shader_type spatial;
render_mode cull_disabled,alpha_to_coverage;
#include "screen.gdshaderinc"
global uniform float game_time;
#include "noise.gdshaderinc"
uniform vec4 col:source_color; uniform int mode=0; // 0広葉 1針葉 2草
uniform float wind=1.0;
varying float arid; varying float tone; varying float top; varying float dry; varying float gust; varying float ny;
void vertex(){
	vec3 o=MODEL_MATRIX[3].xyz; tone=hash13(floor(MODEL_MATRIX[0].xyz*400.0)); top=VERTEX.y;
	float k=mode==2?VERTEX.y*VERTEX.y*0.35:max(VERTEX.y-1.0,0.0)*0.014+UV.x*0.03;
	arid=mode==2?1.0-COLOR.r:0.0; ny=NORMAL.y; dry=vnoise(o*0.035); gust=0.6+0.8*vnoise(vec3(o.xz*0.02+game_time*0.25,o.y*0.02)); // 風は波になって草原を渡る
	float ph=game_time*1.7+tone*6.0+VERTEX.x*0.7;
	VERTEX.x+=(sin(ph)+0.5*sin(ph*2.3)+(mode==2?gust*2.0:0.0))*k*wind*gust; VERTEX.z+=cos(ph*0.8)*k*wind*gust;
}
void fragment(){
	vec3 c=dec(col.rgb)*(0.72+0.5*tone); c=mix(c,vec3(dot(c,vec3(0.3,0.6,0.1)))*vec3(1.1,1.0,0.6),0.3); // 生の緑は鮮やかすぎる。くすんだ草色へ寄せる
	if(mode==2){ c=mix(c,vec3(0.38,0.33,0.15)*(0.7+0.5*tone),clamp(smoothstep(0.45,0.75,dry)*0.75+arid*0.8,0.0,0.9)); c*=mix(0.5,1.3,clamp(top*1.4,0.0,1.0)); c=mix(c,c*vec3(1.25,1.2,0.7),smoothstep(0.45,0.75,top)*0.5); } // 根元は暗く、穂先は黄ばむ。所々に枯れ草
	else{
		float al=0.0; float shade=1.0;
		if(mode==0){
			for(int i=0;i<9;i++){ float fi=float(i); vec2 ce=vec2(hash13(vec3(fi,1.0,3.0)),hash13(vec3(fi,5.0,2.0)))*0.72+0.14; float an=hash13(vec3(fi,8.0,1.0))*6.28;
				vec2 d=UV-ce; d=vec2(d.x*cos(an)-d.y*sin(an),d.x*sin(an)+d.y*cos(an)); float x=d.x/0.17; float hw=0.075*(1.0-x*x);
				float fw=fwidth(d.y)+1e-4; if(abs(x)<1.0&&abs(d.y)<hw+fw){ al=max(al,smoothstep(-fw,fw,hw-abs(d.y))); shade=0.72+0.45*hash13(vec3(fi,3.0,3.0))-0.25*smoothstep(0.012,0.0,abs(d.y))+0.2*x; } }
			vec2 fc=UV-0.5; float fa=atan(fc.y,fc.x)+tone*40.0; float fill=smoothstep(22.0,60.0,length(VERTEX))*step(length(fc),0.34+0.07*sin(fa*5.0)+0.04*sin(fa*11.0+1.7)); // 遠くの葉むらは一枚ずつ抜かず、丸い塊にまとめる(細かな抜きは遠目にちらつく)
			if(al<0.5&&fill>0.5){ al=1.0; shade=0.42+0.3*UV.y; } // 葉むらの縁は不ぞろいに。まん丸だと円盤に見える。近くの木は葉が互いに影を落とすので、そのぶん暗くして合わせる
		}else{
			float x=UV.x, y=UV.y-0.5; float len=0.46*(1.0-x*0.75);
			float s=fract((x-abs(y)*0.7)*26.0); al=max(step(abs(y),len)*step(0.42,s)*step(0.02,x),step(abs(y),0.018)); shade=0.65+0.6*abs(y)/len+0.3*x;
		}
		ALPHA=al; ALPHA_SCISSOR_THRESHOLD=0.35; ALPHA_ANTIALIASING_EDGE=0.6; c*=shade;
		c*=mix(vec3(0.72,0.9,0.86),vec3(1.0),smoothstep(0.0,0.3,tone))*mix(vec3(1.0),vec3(1.22,1.02,0.6),smoothstep(0.6,1.0,tone)*0.6); // 一本ごとに、暗い青緑から黄みの緑まで
		c*=mix(0.5,1.15,smoothstep(-0.5,0.7,ny)); c=mix(c,c*vec3(1.3,1.08,0.5),smoothstep(0.55,0.85,dry)*0.55); c=mix(c,c*vec3(0.7,0.85,0.75),smoothstep(0.45,0.15,dry)*0.5); // 樹冠の下は暗く、木立ごとに色が違う
	}
	if(!FRONT_FACING) NORMAL=-NORMAL;
	ALBEDO=c; ROUGHNESS=0.75; SPECULAR=0.25; BACKLIGHT=c*0.7;
	ALBEDO=enc(ALBEDO); BACKLIGHT=enc(BACKLIGHT);
}
