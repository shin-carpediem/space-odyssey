shader_type spatial;
render_mode cull_back;
#include "haven.gdshaderinc"
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "crypt.gdshaderinc"
global uniform vec3 haze_col; global uniform float haze_density;
// 大地から引きはがした岩。地層の縞が走り、割れたばかりの面は明るく、もとの地表だった側は土ぼこりをかぶる
uniform vec4 tint:source_color=vec4(0.0); // 色を指定すると、その色の石や土くれになる
uniform float soil=0.0; uniform vec3 turf=vec3(0.0); // soil が 1 なら、割れて持ち上がった地面。上には、まわりの草や地面の色 (turf) が残り、割れ目には土がのぞく
uniform float clear=0.0; // 目からこの距離より近い塊は描かない。飛んできた塊が、目の前をふさぐのを防ぐ
uniform vec3 ember=vec3(0.0); // 光る体から剝がれたかけらは、割れ口にその光が残る
varying float cut; varying vec3 p; varying vec3 n; varying vec3 q; varying vec3 qn; // q, qn は石室から見た位置と向き
void vertex(){ if(clear>0.0&&distance(MODEL_MATRIX[3].xyz,CAMERA_POSITION_WORLD)<clear) VERTEX=vec3(0.0); p=VERTEX*length(MODEL_MATRIX[0].xyz); n=NORMAL; cut=soil*COLOR.r; mat4 m=crypt_to*MODEL_MATRIX; q=(m*vec4(VERTEX,1.0)).xyz; qn=mat3(m)*NORMAL; } // 模様は実寸で。大岩で模様が引き伸びない
void fragment(){
	if(sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; // 守りの円の中には描かない
	float dist=length(VERTEX); float near=smoothstep(45.0,5.0,dist), mid=smoothstep(260.0,30.0,dist);
	float f=fbm(p*0.6), ff=fbm(p*4.5), fg=fbm(p*30.0);
	float s=(p.y*0.9+p.x*0.3+(fbm(p*0.3)-0.5)*3.0)*1.6; float id=floor(s), fs=fract(s); // 傾いて波打つ地層
	float tone=mix(hash13(vec3(id,3.0,7.0)),hash13(vec3(id+1.0,3.0,7.0)),smoothstep(0.8,1.0,fs));
	float seam=smoothstep(0.1,0.0,fs)*(0.4+0.6*ff); // 層の境は風化してへこむ
	float cr=smoothstep(0.03,0.0,abs(fbm(p*1.3+5.0)+(ff-0.5)*0.14-0.5));
	vec3 c=mix(vec3(0.045,0.045,0.05),vec3(0.2,0.14,0.095),tone*0.85+f*0.15); // 冷たい灰の層と、赤みのある砂岩の層
	c*=mix(0.6,1.3,f)*mix(1.0,0.72+0.56*ff,mid)*mix(1.0,0.75+0.5*fg,near);
	c=mix(c,vec3(0.2,0.19,0.175),smoothstep(0.62,0.75,fbm(p*0.9+9.0))*0.45); // 割れたての明るい面
	c+=vec3(0.5,0.48,0.42)*smoothstep(0.78,0.86,vnoise(p*70.0))*0.12*near; // 鉱物の粒がきらつく
	c*=1.0-0.55*max(cr,seam*0.7)*mid;
	c=mix(c,vec3(0.11,0.08,0.05)*(0.6+0.8*fg),smoothstep(0.25,0.8,n.y+(ff-0.5)*0.9)*0.75); // 土
	float lump=0.0; if(soil>0.0){ // 遠くからも見える大きさの割れ目 (およそ15 m) とでこぼこ。起きた面と割れ目からは草が落ちて、土がのぞく
		float far=smoothstep(100.0,400.0,dist); f=mix(f,0.48,far); // 画素より細かい模様は、遠くでは白と黒の粒になってちらつくので、大きな起伏だけを残す
		float big=fbm(p*0.02), knob=mix(fbm(p*0.09),0.5*vnoise(p*0.09)+0.235,far), rift=smoothstep(0.045,0.0,abs(fbm(p*0.05+7.0)-0.48)), grip=dot(normalize(n),normalize(p));
		float field=0.6*vnoise(p*0.012+3.0)+0.4*vnoise(p*0.034+9.0); // 遠くで見える、土と草の大きなむら (30〜80 m)
		float top=smoothstep(0.0,mix(0.16,0.55,far),grip-0.58+(knob-0.5)*0.9+(f-0.5)*0.3-cut*0.35-rift*0.5+(field-0.36)*1.7*far);
		vec3 dirt=vec3(0.1,0.068,0.042)*mix(vec3(1.0),vec3(1.25,1.02,0.78),far), sod=turf*mix(vec3(1.0),vec3(0.85,0.95,0.6),far); // 霞は色を灰色へ寄せるので、遠くでは土の茶と草の緑を濃くしておく
		c=mix(dirt*(0.35+0.8*f+0.5*knob),sod*(0.4+0.6*f+0.6*knob)*mix(0.7,1.3,big),top)*(1.0-0.7*max(rift,cut*0.6)); seam=0.0; lump=knob*mix(9.0,5.0,far)+(top*1.2-rift*4.0)*(1.0-far);
	}
	if(tint.a>0.0) c=dec(tint.rgb)*c/0.12;
	EMISSION=ember*(0.10+0.9*smoothstep(0.55,0.75,ff)+cr);
	ALBEDO=enc(c); ROUGHNESS=0.93-0.25*smoothstep(0.78,0.86,vnoise(p*70.0))*near; SPECULAR=0.3;
	if(in_crypt(q)){ AO=0.0; AO_LIGHT_AFFECT=0.0; EMISSION+=enc(c*crypt_light(q,normalize(qn))*3.2); } // 石室の中では、空の光を受けず、床や番人と同じ明かりで照らされる
	FOG=vec4(enc(haze_col),0.4*(1.0-exp(-dist*haze_density))*step(0.001,soil)); // 遠くで盛り上がる地面は、山の巨体 (fur.gdshader の VAST) と同じだけ霞む。飛ぶ岩には掛けない
	NORMAL=bump(NORMAL,VERTEX,(f*0.16+ff*0.06-cr*0.05-seam*0.05)*mid+fg*0.014*near+lump);
}
