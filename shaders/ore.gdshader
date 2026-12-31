shader_type spatial;
render_mode cull_disabled;
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "screen.gdshaderinc"
#include "soil.gdshaderinc"
// 鉱脈蛇の肌。割れた鉱石の板: 背は土にこすれて鏡のように磨かれ、継ぎ目と腹は赤く錆び、くぼみに土が詰まる。結晶の筋が頭から尾まで続く
// 頂点の色 (creatures/beasts.py): R 磨かれた度合い G 結晶 (1) と頭の割れ口 (.5) B 奥まった陰
uniform vec4 skin:source_color; uniform vec4 accent:source_color; uniform vec4 vein:source_color; // 鉱石 / 錆 / 結晶
uniform float metres=16.5; uniform float wear=0.0; uniform float shine=1.0; uniform float gape=0.0; // 大きさ1が何mか / 傷み 0〜4 / 磨かれ方 / 頭の開き 0〜1
global uniform float game_time;
global uniform vec3 sky_up; global uniform vec3 air_sun; // 夜だけ、継ぎ目の奥の光を強める
varying vec3 p; varying vec3 rn;
void vertex(){ p=vec3(UV,UV2.x); rn=NORMAL; if(COLOR.g>0.8) VERTEX+=NORMAL*min(length((MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz)*0.00016,0.09); } // 結晶は、遠いほど少しふくらませて、筋が途切れて見えないように
void fragment(){
	float dist=length(VERTEX); float near=smoothstep(130.0,15.0,dist); vec3 n=normalize(NORMAL)*(FRONT_FACING?1.0:-1.0); vec3 m=p*metres; vec4 g=earthen(m,rn);
	vec3 ore=dec(skin.rgb), rusty=dec(accent.rgb), gem=dec(vein.rgb);
	float big=soft(p*2.3), mid=soft(p*9.0+3.0), fine=vnoise(p*vec3(160.0,160.0,22.0)); // fine: 進む向きに走る擦り傷
	float layer=vnoise(vec3(p.x*3.0+big*2.0,p.y*26.0+mid*3.0,p.z*2.0)); // 鉱石の縞
	float pol=smoothstep(0.35,0.75,COLOR.r+(big-0.5)*0.9+(mid-0.5)*0.4)*shine; float seam=COLOR.b;
	vec3 c=ore*(0.55+0.9*layer)*(0.75+0.5*g.b); float ro=0.62, me=0.25, h=(layer*0.05+g.b*0.10)*(1.0-0.8*pol);
	c=mix(c,mix(ore,vec3(dot(ore,vec3(0.33))),0.4)*1.35+0.02,pol*(0.55+0.45*fine)); ro=mix(ro,0.16+0.16*fine,pol); me=mix(me,0.85,pol); // 磨かれた面
	float rust=smoothstep(0.50,0.72,soft(vec3(p.x*9.0,p.y*9.0,p.z*4.0)+7.0)+seam*0.62-0.22*COLOR.r)*(1.0-pol*0.8); float flake=vnoise(p*60.0);
	c=mix(c,rusty*mix(0.35,1.2,flake)*(0.5+0.8*mid),rust*0.85); ro=mix(ro,0.95,rust); me*=1.0-rust; h+=rust*flake*0.03;
	float dirt=smoothstep(0.34,0.62,seam*1.35+(g.g-0.5)*0.9+(mid-0.5)*0.5); vec3 mud=dec(soil.rgb)*(0.35+1.1*g.g); c=mix(c,mud,dirt); ro=mix(ro,0.98,dirt); me*=1.0-dirt; h+=dirt*g.g*0.22; // 継ぎ目に詰まった、その土地の土
	vec3 em=vec3(0.0);
	if(COLOR.g>0.8){ // 結晶
		float in_=pow(1.0-abs(dot(n,VIEW)),2.0); c=gem*gem*(0.25+0.9*vnoise(p*vec3(14.0,14.0,60.0))); ro=0.06; me=0.0; em=gem*gem*(0.55+1.1*in_+0.6*mid)*(0.8+0.2*sin(game_time*0.9-p.z*0.7))*(1.0+3.0*smoothstep(120.0,480.0,dist))*(1.0+1.2*gape*smoothstep(-0.2,-0.4,p.z)); h=0.0; }
	else if(COLOR.g>0.3){ // 頭の割れ口: 段になって欠けた暗い鉱石に、細い鉱物の筋がまばらに走る
		float cut=smoothstep(0.05,0.4,-dot(rn.xy,normalize(p.xy-vec2(0.0,0.62)+1e-4))); vec3 q=p*vec3(6.0,6.0,3.5)+(vec3(soft(p*5.0),soft(p*5.0+9.0),soft(p*5.0+17.0))-0.5)*2.4; float chip=hash13(floor(q)+3.0); vec3 e=abs(fract(q)-0.5); float edge=smoothstep(0.44,0.50,max(e.x,max(e.y,e.z)));
		float line=smoothstep(0.022,0.0,abs(soft(p*vec3(4.0,4.0,2.4)+21.0)-0.5)); vec3 a=mix(ore*(0.35+0.75*chip),rusty*0.55,smoothstep(0.55,0.8,mid)*0.7)*(0.6+0.8*g.b)*(1.0-0.55*edge); a=mix(a,gem*0.45+0.04,line*0.7);
		c=mix(c,a,cut*(1.0-dirt*0.7)); ro=mix(ro,0.45+0.4*chip,cut); me*=1.0-cut*0.6; h=mix(h,chip*0.10-edge*0.08+g.b*0.08,cut); em+=gem*gem*cut*gape*(0.55*smoothstep(-0.80,-0.20,p.z)+0.7*line*smoothstep(-1.25,-0.3,p.z)); } // 開いた時は、奥の結晶の光が、内側の根元と筋に当たる
	if(wear>0.0){ // 傷み: ひびが走り、段が進むほど広がって、奥の結晶の光がもれる
		float w=abs(soft(p*3.1+11.0)-0.5)*2.0; float k=smoothstep(0.012+0.030*wear,0.0,w)*smoothstep(0.75-0.16*wear,0.95-0.16*wear,big+0.35); c*=1.0-0.8*smoothstep(0.03+0.05*wear,0.0,w)*step(0.01,wear); em+=gem*k*(0.5+0.8*wear)*(0.85+0.15*sin(game_time*(1.5+wear))); h-=k*0.2; }
	float night=smoothstep(0.08,-0.12,dot(sky_up,air_sun)); em*=1.0+0.9*night; em+=gem*gem*night*0.075*smoothstep(0.55,0.95,seam)*smoothstep(0.32,0.6,mid)*smoothstep(-0.1,0.4,p.z); // 全身は光らせない。節の継ぎ目の奥だけ
	c*=1.0-0.72*seam;
	if(!FRONT_FACING) c*=0.35;
	ALBEDO=enc(c/(1.0+0.5*dot(c,c))); EMISSION=enc(em); ROUGHNESS=ro; METALLIC=me; SPECULAR=0.5; NORMAL=bump(n,VERTEX,h*near);
}
