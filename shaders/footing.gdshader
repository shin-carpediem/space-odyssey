shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
// 番人の攻撃が当たる所 (life/ward_arts.gd の sheet)。色だけに頼らず、太い縁と斜めの縞で形を見せる。来る時が近いほど中が満ち、満ちきった所から当たって消える
// UV=形の中の位置 m (横, 先へ) UV2=(半径か長さ, 扇の半分の角・筋の半分の幅・輪の穴の半径) COLOR=(形の番号/8, 遅れ/8, 走りきる秒/8, 影の濃さ)
uniform vec3 col; uniform float clock=0.0; uniform float wind=1.0; uniform vec3 holes[8]; uniform int safe=0; // 前ぶれからの秒 / 前ぶれの長さ / 安全な丸 (石室の x, z, 半径) / その数
void fragment(){
	int form=int(COLOR.r*8.0+0.5); float len=length(UV), r=UV2.x, b=UV2.y, d, go=len/r;
	if(form==0){ float a=abs(atan(UV.x,UV.y))-b; d=max(len-r,a>0.0?len*sin(min(a,1.5)):-len*sin(min(-a,1.5))); }
	else if(form==1){ d=max(abs(UV.x)-b,abs(UV.y-r*0.5)-r*0.5); go=UV.y/r; }
	else if(form==2) d=len-r;
	else if(form==3) d=max(len-r,b-len);
	else{ d=len-r; go=0.0; for(int i=0;i<safe;i++) d=max(d,holes[i].z-length(UV-holes[i].xy)); }
	float hit=wind+COLOR.g*8.0+COLOR.b*8.0*clamp(go,0.0,1.0), px=max(fwidth(d),0.001);
	float inside=1.0-smoothstep(-px,px,d), rim=inside*smoothstep(-0.28-px,-0.20,d), full=clamp(clock/hit,0.0,1.0);
	float stripe=smoothstep(0.0,0.12,abs(fract((UV.x+UV.y)*0.55)-0.5)-0.25), grit=vnoise(vec3(UV*3.0,1.0));
	float fill=smoothstep(1.0,0.0,clamp(-d/max(0.02,min(r,form==1||form==3?max(b,1.0):r)*full),0.0,1.0)); // 縁から中へ満ちる
	float on=smoothstep(0.0,0.25,clock)*(1.0-smoothstep(hit,hit+0.35,clock));
	float a=max(rim*0.95,inside*(0.10+0.26*stripe*(0.6+0.4*grit)+0.34*fill*full)); vec3 c=mix(col,vec3(1.0),0.30*rim)*(0.35+0.9*max(rim,fill*full));
	float dim=COLOR.a*inside*(0.35+0.45*full); // 頭上から落ちる物の影
	ALBEDO=enc(c*a/max(a+dim*(1.0-a),0.001)); ALPHA=(a+dim*(1.0-a))*on; }
