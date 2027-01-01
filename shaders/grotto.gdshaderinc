// 水晶の別世界の中の明かり (world/grotto.gd)。外の日も霞も届かず、頼りは、頂点に焼いた水晶の光と、入口から差す空の明るさだけ
// 位置と向きは、すべて氷河の座標 (足もとの中心が原点、+Y が上)
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
global uniform vec3 air_sun; global uniform vec3 sky_up; global uniform float game_time;
uniform sampler2D facets:repeat_enable,filter_linear_mipmap_anisotropic; // 劈開面の型 (world/facets.py)
uniform vec3 stones[5]; // 石の色: 氷 / 青緑 / 藍 / 紫 / 薔薇 (Gem.LOW と HIGH)
uniform float gain=1.0; // 水晶の光の強さ
uniform bool fresh_cut=false; // 技で欠けた割れ口。道のりも明かりも頂点にないので、大空洞の水晶として描く
uniform float gate=243.0; // 大空洞の口までの道のり
// 触れた水晶から走る光 (grotto.gd の Glitter)。waves: [始まりの道のり, 始まってからの秒, 強さ, 床を走る震えの速さ (ほかの光は 0)]、froms: 始まりの所
uniform vec4 waves[3]; uniform vec3 froms[3]; const float RUN=48.0;
float wave(vec3 p,float s){
	float g=0.0; for(int i=0;i<3;i++){ vec4 w=waves[i]; if(w.z<=0.0) continue;
		if(w.w>0.0){ float x=w.y*w.w-length(p-froms[i]); g+=w.z*1.5*smoothstep(-1.5,0.0,x)*exp(-max(x,0.0)/7.0)*exp(-w.y*0.5); continue; }
		float d=length(p-froms[i]), away=w.x<gate-4.0?s-w.x:d, x=w.y*RUN-away, late=w.y-max(gate-w.x,0.0)/RUN-0.3;
		float here=exp(-d*d/7.0)*exp(-w.y*1.3)*min(w.y*14.0,1.0), run=smoothstep(-6.0,0.0,x)*exp(-max(x,0.0)/8.0)*smoothstep(-2.0,2.0,away);
		float hall=smoothstep(gate-8.0,gate+8.0,s)*smoothstep(0.0,1.1,late)*exp(-max(late-1.1,0.0)*0.6)*(0.75+0.25*sin(late*5.0-d*0.35)); // 大空洞が、少し遅れて応える
		g+=w.z*(here*0.9+run+hall*1.7); }
	return g;
}
vec3 stone(float hue){ float z=clamp(hue,0.0,3.999); int i=int(z); return mix(stones[i],stones[i+1],smoothstep(0.3,0.7,fract(z))); }
// 入口から差す、空の光。s: 入口からの道のり
vec3 day_in(float s){ return vec3(0.010,0.016,0.030)*(exp(-max(s-5.5,0.0)/6.0)*1.3+0.26*exp(-s/40.0)+0.55*exp(-pow((s-66.0)/8.0,2.0))); } // 途中の広い所には、天井の薄い氷を抜けた光も落ちる
// 奥ほど青い闇に沈め、明るい所を画面に収め、暗い所を締める
vec3 deepen(vec3 o,float dist){ o=mix(vec3(0.006,0.022,0.040)*(0.5+0.5*gain),o,exp(-dist/110.0)); o/=1.0+0.38*max(o.r,max(o.g,o.b)); return enc(o*mix(0.45,1.12,smoothstep(0.0,0.22,dot(o,vec3(0.3,0.5,0.2))))); }
