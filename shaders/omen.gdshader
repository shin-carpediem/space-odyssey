shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
// 攻めの前ぶれ。攻めの届く地面のひびから、光がにじむ (life/omen.gd)。UV=(始まりからの割合, 縁までの割合 0〜1) COLOR.r=縁に立つ光の高さ 0〜1
uniform vec3 col; uniform float heat=0.0; uniform float spread=1.0; uniform float soft=0.0; // heat: 前ぶれの進み 0〜1 / spread: どこまで伸びたか / soft: 1 に近いほど、ひびを細く暗くして、足もとの土が見えるようにする。縁の明るさは変えない
varying vec3 at;
void vertex(){ at=VERTEX; }
void fragment(){
	float y=UV.y; float on=smoothstep(spread,spread-0.04,UV.x);
	float crack=smoothstep(0.07,0.0,abs(vnoise(at*0.16)-0.5))+smoothstep(0.05,0.0,abs(vnoise(at*0.45+7.0)-0.5))*0.6;
	float rim=smoothstep(0.86,0.97,y); float beat=0.75+0.25*sin(TIME*(6.0+14.0*heat));
	crack=mix(crack,crack*crack*0.32,soft); vec3 c=mix(col,vec3(1.0),0.45*heat*(1.0-soft*0.85))*(crack*(0.15+1.3*heat)+rim*(0.5+0.9*heat)*beat*(1.0-0.35*soft))+col*(0.05+0.22*heat*heat)*(1.0-0.75*soft);
	if(COLOR.r>0.0) c=col*pow(1.0-COLOR.r,2.0)*(0.35+0.9*heat)*beat; // 縁に立つ薄い光の幕。低い目の高さからも、線の幅が分かる
	ALBEDO=enc_add(c*on); }
