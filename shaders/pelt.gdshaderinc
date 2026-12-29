// 地球の動物の肌。色は、体ごとに焼いた絵 (creatures/earth/*.png)。凹凸はその濃淡から起こす。頂点の色は R=毛の長さ (葉では根もとから先までの位置) G=ぬれ・つや B=薄い葉 (たてがみ・羽)。接線は毛の流れる向き
#include "bump.gdshaderinc"
#include "screen.gdshaderinc"
uniform sampler2D pelt:filter_linear_mipmap_anisotropic,repeat_disable;
uniform float relief=0.006; uniform float rough=0.85; uniform float sheen=0.25; uniform float wool=0.0; // 凹凸の深さ (m)、ざらつき、毛並みのつや、羊毛のように光を散らす度合い
varying float gloss; varying float leafy; varying vec3 way; varying vec3 dye; // dye: 毛の色。つやは毛の色に染まる。 way: 毛の流れる向き (カメラから見て)
// 焼いた色を、日なたでも白く飛ばず、ほかの景色となじむ明るさと鮮やかさに収める
vec3 tame(vec3 c){ c=mix(vec3(dot(c,vec3(0.3,0.6,0.1))),c,0.84)*0.88; float top=max(c.r,max(c.g,c.b)); return c/(1.0+1.5*top*top); }
// 毛は細い円柱の集まりなので、つやは流れの向きに直角な帯になる。光は毛の間へ回りこむ
void light(){
	float nl=dot(NORMAL,LIGHT); float furry=(1.0-gloss); float w=mix(0.0,0.22+0.2*wool,furry); vec3 day=ATTENUATION*LIGHT_COLOR/PI;
	DIFFUSE_LIGHT+=mix(clamp((nl+w)/((1.0+w)*(1.0+w)),0.0,1.0),0.5*abs(nl)+0.3*clamp(nl,0.0,1.0),leafy*0.5)*day;
	vec3 hv=normalize(LIGHT+VIEW); float th=dot(normalize(way),hv); float band=pow(max(1.0-th*th,0.0),24.0)*smoothstep(-0.1,0.5,nl); float nh=max(dot(NORMAL,hv),0.0);
	SPECULAR_LIGHT+=day*mix(band*sheen*(dye*1.5+0.08),vec3((pow(nh,110.0)*0.9+pow(nh,14.0)*0.06)*clamp(nl*3.0,0.0,1.0)),gloss);
}
