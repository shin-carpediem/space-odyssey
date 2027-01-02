shader_type spatial;
render_mode unshaded,fog_disabled,shadows_disabled;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "crypt.gdshaderinc"
// 登場の場面の氷 (life/intro_ice.gd)。突き出た柱と、砕けた破片。光を透かす: 向こう側の明かりが中を抜け、縁と角が明るく、根もとから白く霜が付く
// COLOR: 三角の角ごとの重み。0 に近い所が、面と面の角
uniform vec4 vein:source_color; uniform float heat=0.0; // 奥の火の色と強さ
varying vec3 q; varying vec3 qn; varying vec3 eye; varying float id;
void vertex(){ mat4 m=crypt_to*MODEL_MATRIX; q=(m*vec4(VERTEX,1.0)).xyz; qn=mat3(m)*(NORMAL/vec3(dot(MODEL_MATRIX[0].xyz,MODEL_MATRIX[0].xyz),dot(MODEL_MATRIX[1].xyz,MODEL_MATRIX[1].xyz),dot(MODEL_MATRIX[2].xyz,MODEL_MATRIX[2].xyz))); eye=(crypt_to*vec4(CAMERA_POSITION_WORLD,1.0)).xyz; id=fract(float(INSTANCE_ID)*0.618); }
void fragment(){
	vec3 n=normalize(qn), v=normalize(eye-q); float nv=abs(dot(n,v)), up=q.y-FLOOR;
	vec3 in_=q-(v*0.5+n*0.5)*0.7; // 面の少し奥。見る向きで、中の曇りと割れ目がずれて見える
	float milk=vnoise(in_*vec3(1.3,0.45,1.3)+id*9.0), fine=vnoise(q*5.0+id*5.0)*0.6+vnoise(q.zxy*11.3+q.yzx*3.1)*0.4, sheet=abs(vnoise(in_*vec3(0.9,0.6,0.9)+30.0+id*7.0)-0.5), flaw=smoothstep(0.022,0.0,sheet)*(0.4+0.6*fine);
	vec3 pale=vec3(0.50,0.80,0.92), deep=vec3(0.035,0.20,0.30); vec3 c=mix(deep,pale,0.15+0.55*milk*milk);
	vec3 front=crypt_light(q,n), behind=crypt_light(q,-v); // 面に当たる光 / 向こうから抜けてくる光
	vec3 lit=c*(front*2.2+behind*3.6)+pale*flaw*(behind*4.0+0.012);
	float rim=pow(1.0-nv,3.0), edge=smoothstep(0.09,0.0,min(COLOR.r,min(COLOR.g,COLOR.b)));
	lit+=pale*(rim*0.5+edge*0.45*(0.4+0.6*fine))*(front+behind+0.02)*2.6;
	lit+=dec(vein.rgb)*heat*(0.02+0.10*milk)*exp(-up*0.28); // 根もとの下の火が、氷の中を昇る
	float frost=smoothstep(0.15,0.75,exp(-max(up,0.0)*0.55)*1.15+(fine-0.5)*0.5+(milk-0.5)*0.4); lit=mix(lit,vec3(0.78,0.90,0.96)*(0.55+0.6*fine)*((front+behind)*2.4+0.014),frost*0.85);
	ALBEDO=enc(lit*used_to(eye)); }
