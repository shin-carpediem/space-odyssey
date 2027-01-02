shader_type spatial;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "canyon.gdshaderinc"
// グランドキャニオンの崖と、その奥の洞窟。奥へ入るほど、外の光を受けずに自分の明かりだけで見える
#ifdef REBIRTH
#include "rebirth.gdshaderinc"
#endif
uniform float sink=0.0; // 息をする岩肌 (breath.gdshader) の裏の岩を、奥へ引っこめる深さ (m)。引っこめないと、岩肌がへこんだ時に、こちらが手前に出る
uniform bool vivid=false; // 色を頂点から取る
varying vec3 p; varying vec3 n;
void vertex(){
#ifdef REBIRTH
	re_p=VERTEX;
#endif
	p=VERTEX; n=NORMAL; if(sink>0.0&&p.z<-58.0){ vec2 u=abs(p.xy-vec2(-21.0,8.7))/vec2(9.6,6.0); VERTEX.z-=sink*smoothstep(1.0,0.78,u.x)*smoothstep(1.0,0.78,u.y)*smoothstep(0.7,0.3,n.y); } }
void fragment(){
#ifdef REBIRTH
	vec3 re=re_stage(re_one,re_p,length(VERTEX)); if(re.x<0.0) discard;
#endif
	float h, deep=vivid?COLOR.a*64.0:inner(p), k=smoothstep(3.0,15.0,deep), hall=smoothstep(26.0,38.0,deep), sand=hall>0.0?smoothstep(0.82,0.93,n.y)*smoothstep(7.0,5.0,p.y)*hall:0.0;
	vec3 bare=NORMAL, c=rock(p,mix(n,vec3(0.0,1.0,0.0),sand),dec(vivid?mix(COLOR.rgb,vec3(0.60,0.47,0.33),sand):base.rgb),length(VERTEX),hall>0.5,h);
	if(hall>0.0){ h*=1.0-0.65*hall; if(sand<1.0) c*=mix(1.0,strata(p),hall*(1.0-sand)); if(sand>0.0){ vec2 d=dune(p,length(VERTEX)); h+=d.x*sand; c*=mix(1.0,d.y,sand); } } // 部屋の岩は、磨かれてなめらか
	NORMAL=bump(NORMAL,VERTEX,h); if(k<1.0) NORMAL=mix(graze(bare,NORMAL,(VIEW_MATRIX*vec4(air_sun,0.0)).xyz),NORMAL,k);
	vec3 lit=vec3(0.0); if(k>0.0) lit=c*cavern(p,normalize(NORMAL*mat3(VIEW_MATRIX*MODEL_MATRIX)),deep,1.0)*k;
	c=mix(aired(c),c,k); ROUGHNESS=0.95; SPECULAR=0.4*(1.0-k); AO=1.0-k;
#ifdef REBIRTH
	c=mix(c,re_dust*(0.6+0.7*vnoise(re_p*6.0)),re.x)*(1.0-re.z); lit=lit*(1.0-re.x)*(1.0-re.z)+re_light*re.y;
#endif
	ALBEDO=enc(c); EMISSION=enc(lit);
}
