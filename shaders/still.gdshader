shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_always,cull_disabled,fog_disabled,shadows_disabled;
#include "noise.gdshaderinc"
// 敵が抜け出てくる裂け目。後ろの景色が、色も模様も残したまま、筋になって上へ引き伸ばされ、足もとから細い暗がりが立ちのぼる。
// 縁取りはない。幅は変わらず、上へ伸びるだけ。UV.x が高さ(0 下 1 上)、UV.y が幅。x は暗がりのまわりの幅を 1 とした横の位置で、景色の乱れは横に span、上に loft まで届く
uniform float pull=0.0; uniform float rise=0.0; uniform float aspect=5.0; uniform float seed=0.0; // pull 景色の歪み, rise 暗がりの伸びた高さ
uniform float span=1.0; uniform float loft=1.0; uniform float dark=0.0; uniform vec3 hub; uniform float sea=0.0; uniform vec3 water; // dark 夜 1 昼 0, hub 星の中心, sea 海面の半径, water 海の色
uniform sampler2D view:hint_screen_texture,filter_linear,repeat_disable; uniform sampler2D depth_tex:hint_depth_texture,filter_nearest;
varying vec3 tall; varying vec3 wide; varying vec3 core; varying vec3 foe; // foe 出てくる敵の芯の通る点
void vertex(){ tall=(MODELVIEW_MATRIX*vec4(1.0,0.0,0.0,0.0)).xyz/loft; wide=(MODELVIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz/span; core=(MODELVIEW_MATRIX*vec4(hub,1.0)).xyz; foe=(MODELVIEW_MATRIX*vec4(0.0,0.0,0.154*length(MODEL_MATRIX[1].xyz)/span,1.0)).xyz; }
vec2 look(vec3 v,mat4 proj){ vec4 c=proj*vec4(v,1.0); return clamp(c.xy/c.w*0.5+0.5,0.002,0.998); }
vec3 hit(vec2 t,mat4 inv){ // 画面のその点に写っている物の位置
	float z=texture(depth_tex,t).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z=z*2.0-1.0;
#endif
	vec4 b=inv*vec4(t*2.0-1.0,z,1.0); return b.xyz/b.w;
}
bool body(vec3 h){ vec3 r=h-foe, a=normalize(tall); return length(r-a*dot(r,a))<0.7*length(wide); } // 敵のいる円柱の中か
float strand(float x,float y,float n){ return vnoise(vec3(x*n,y*0.8,seed+n)); }
void fragment(){
	float seen=texture(depth_tex,SCREEN_UV).r; if(seen>FRAGCOORD.z) discard; // 手前の物に隠れる
	float y=UV.x*loft, x=(UV.y-0.5)*2.0*span; const float foot=0.055; // foot: 地面の高さ
	float fine=strand(x,y,34.0), hair=strand(x,y,10.0)*0.55+fine*0.45, lobe=strand(x,0.0,2.6); // 縦の筋。細いもの、束、大きなうねり
	float top=foot+0.86*rise*(0.72+0.4*hair); float q=clamp((y-foot)/max(top-foot,0.001),0.0,1.0); // 先は、筋ごとに違う高さでほどける
	float mid=0.17*sin(y*2.9+seed)+0.06*sin(y*6.1+seed*2.0)-0.17*sin(foot*2.9+seed); // まっすぐでも左右対称でもない、ゆるい曲がり
	float half_w=(0.075+0.03*sin(y*4.3+seed*3.0)+0.07*(hair-0.5))*pow(1.0-q,0.35)*step(0.001,rise);
	float off=x-mid, side=abs(off), lean=sin(seed*5.0)*0.5+0.5; float d=max(side-half_w,0.0);
	float roof=0.62+0.38*lobe+0.25*(hair-0.5)-0.16*abs(off); float frame=smoothstep(span,span*0.35,abs(x))*smoothstep(roof,roof-0.4,y)*smoothstep(1.0,0.9,y)*pull; // 乱れの上の端は、束ごとに違う高さで薄れる
	// 引き伸ばし。左右で広がりが違い、筋と束ごとに伸びが違うので、輪郭はなめらかな山にならない
	float w=exp(-d*mix(0.55,1.7,off>0.0?lean:1.0-lean))*(0.5+0.5*lobe)*(0.76+0.3*strand(x,y,10.0)+0.08*fine)*smoothstep(span,span*0.35,abs(x))*smoothstep(1.0,0.75,y)*pull*1.12;
	float reach=max(y-foot-0.03,0.0)*min(w,0.95); vec3 from=VERTEX-tall*reach; vec2 at=look(from,PROJECTION_MATRIX); vec3 h=hit(at,INV_PROJECTION_MATRIX);
	vec2 px=1.5/VIEWPORT_SIZE;
	if(body(h)||body(hit(at+px,INV_PROJECTION_MATRIX))||body(hit(at-px,INV_PROJECTION_MATRIX))){ at=look(from-wide*((off<0.0?-1.5:1.5)-x)*0.5,PROJECTION_MATRIX); h=hit(at,INV_PROJECTION_MATRIX); } // 出てくる敵は引き伸ばさず、その円柱のすぐ外の景色を使う
	float sky=step(20000.0,-h.z); float wet=step(length(h-core),sea)*(1.0-sky);
	vec3 c=texture(view,at).rgb; px.y=-px.y; vec3 near=max(texture(view,at+px).rgb,texture(view,at-px).rgb); c=min(c,near*1.3+0.01); // 透ける体のふちは、奥行きには出ずに色の写しにだけ白く残る。まわりより明るい一点を抑える
	c=mix(c,water,wet); // 海は画面の写しに入っていないので、色で補う
	// 夜の星は、地平から上へ長い光の筋になる。昼は淡い空の筋。筋ごとに高さも明るさも違う。遠いほど細くなって見えにくいので、近くでは控えめに
	float tip=foot+(loft-foot)*(0.35+0.65*strand(x,0.0,17.0)); vec3 star=mix(vec3(0.22),vec3(0.62,0.72,0.82),dark)*sky*pull*pow(smoothstep(0.5,0.85,strand(x+0.31,y*0.3,27.0)),2.0)*smoothstep(tip,tip*0.3,y)*mix(0.5,1.0,smoothstep(130.0,260.0,-VERTEX.z))*smoothstep(0.0,0.2,y)*smoothstep(span,0.2,abs(x));
	float g=dot(c,vec3(0.3,0.59,0.11)); float drain=exp(-d*0.8)*frame; // 色と光の抜け。広く、薄く
	c=mix(c,vec3(g),drain*mix(mix(0.75,0.5,sky),0.35,dark));
	// 昼: 引かれた空と雲の筋。 夜: 星雲の色が濃い筋になり、星は長い光の筋になる
	c*=1.0-(1.0-dark)*drain*(0.05+0.34*(1.0-hair)); c+=(1.0-dark)*sky*drain*0.14*smoothstep(0.5,0.9,fine);
	vec3 lift=c*(1.0+16.0*hair*hair*(1.0-wet)); c=mix(c,lift/(1.0+1.8*dot(lift,vec3(0.33))),dark*min(drain*1.4,1.0)); c+=star;
	c*=1.0-0.45*exp(-d*16.0)*frame*step(0.001,rise);
	// 中: 奥行きの読めない暗がり。いちばん奥に、ごくかすかな冷たい明るみ
	float in_=smoothstep(0.012,-0.012,side-half_w)*smoothstep(1.0,0.8,q)*step(0.001,rise);
	float deep=pow(clamp(1.0-side/max(half_w,0.001),0.0,1.0),1.5)*(0.25+0.75*fbm(vec3(x*9.0,y*2.0-TIME*0.05,TIME*0.1+seed)))*smoothstep(1.0,0.2,q);
	c=mix(c,vec3(0.42,0.6,0.72)*deep*mix(0.05,0.8,dark),in_);
	// ほかの半透明の物(透ける体の敵、技の光、硝子、雨、海、雲)より先に描かれる。暗がりと引き上げられた地面と星の筋だけが奥行きを残し、後ろの海や雲を隠す。手前の物はそのまま上に描かれる
	ALBEDO=c; ALPHA=max(max(max(smoothstep(0.0,0.04,star.g),smoothstep(0.0,0.05,reach)),smoothstep(0.02,0.25,drain)*(1.0-wet)*smoothstep(0.0,0.05,y)),in_*pull);
	bool over=length(hit(SCREEN_UV,INV_PROJECTION_MATRIX)-core)<sea; bool solid=in_*pull>0.5||(star.g>0.1&&!over)||(ALPHA>0.5&&sky+wet<0.5); DEPTH=solid?FRAGCOORD.z:seen+2e-7;
}
