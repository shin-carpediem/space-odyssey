shader_type spatial;
render_mode cull_back;
#include "screen.gdshaderinc"
#include "bump.gdshaderinc"
// 滝の崖。水平の地層と縦の割れ目。水の落ちるまわりと水ぎわは暗く濡れる。上の面と棚は、まわりの地面 (terrain.gdshader) と同じ決まりで、雪・乾いた土・苔のどれかになる。
// 座標は滝の節のもの (水面が高さ 0)。濡れ方は頂点の色で受け取る (world/falls.gd の _damp) ので、どんな形の崖にも使える
// 画面の多くを占めるので、模様は計算せず、地面と同じ継ぎ目のない模様の画像を、壁に沿った向きに引き伸ばして読む
uniform sampler2D tex:repeat_enable,filter_linear_mipmap;
uniform vec2 heart; uniform vec3 at=vec3(0.0,1.0,0.0); uniform float arid=0.0; // 崖の中心 (x,z) / 星の中心から見た節の場所 / 乾いた土地か浜なら1
uniform float span=85.0; // 岩の模様を刻む半径
varying vec3 p; varying vec3 n; varying vec2 land; varying vec3 damp; // land: 雪 / 乾いた土
void vertex(){
	p=VERTEX; n=NORMAL; damp=COLOR.rgb;
	vec3 l=at+mat3(MODEL_MATRIX)*VERTEX, u=normalize(at); vec3 w=pow(abs(u),vec3(4.0)); w/=w.x+w.y+w.z; vec3 q=l*0.0013;
	float big=dot(vec3(textureLod(tex,q.yz,0.0).r,textureLod(tex,q.zx,0.0).r,textureLod(tex,q.xy,0.0).r),w); float lat=abs(u.y)+(big-0.5)*0.25;
	land=vec2(smoothstep(0.86,0.93,lat),max(arid,smoothstep(0.2,0.3,lat)*smoothstep(0.56,0.46,lat)*smoothstep(0.44,0.56,textureLod(tex,l.xz*0.00021,0.0).r+(big-0.5)*0.3)));
}
float T(vec2 u){ return texture(tex,u).r; }
void fragment(){
	float dist=length(VERTEX); float mid=smoothstep(420.0,60.0,dist), near=smoothstep(45.0,5.0,dist);
	float s=atan(p.x-heart.x,p.z-heart.y)*span; float flat_=smoothstep(0.55,0.85,n.y); vec2 q=n.y>0.7?p.xz:vec2(s,p.y);
	float g=textureLod(tex,q*0.011,3.0).r, f=T(q*0.083+0.3), ff=dist<160.0?T(q*0.7):0.5;
	float y=p.y+(g-0.5)*2.5; float lay=T(vec2(s*0.0016+0.7,y*0.07));
	float bed=T(vec2(s*0.0006,y*0.019))*0.6+lay*0.4; // 層ごとの濃さ
	float split=smoothstep(0.03+dist*0.0003,0.0,abs(T(vec2(s*0.0012+0.5,y*0.026))-0.5))*(1.0-flat_); // 層の境目の、暗い筋
	float joint=smoothstep(0.03+dist*0.0003,0.0,abs(T(vec2(s*0.022+f*0.05,y*0.0035))-0.5))*(1.0-flat_)*smoothstep(0.4,0.6,lay); // 縦の割れ目は、層ごとに途切れる
	vec3 c=mix(vec3(0.05,0.046,0.043),vec3(0.185,0.16,0.135),smoothstep(0.38,0.62,bed))*mix(0.55,1.4,f)*mix(1.0,0.6+0.8*ff,near);
	c=mix(c,vec3(0.26,0.16,0.1)*mix(0.6,1.3,f),0.35*smoothstep(0.55,0.72,g)*(1.0-flat_)); // 鉄錆の染み
	c=mix(c,vec3(0.25,0.21,0.16)*mix(0.6,1.25,f),0.85*damp.b*(1.0-flat_)); // 両端は、まわりの斜面の岩の色へ
	c*=1.0-0.6*max(split,joint)*mix(0.6,1.0,mid);
	float front=smoothstep(0.3,0.7,damp.r+(0.5-g)*0.5*step(0.01,damp.r)); // 滝の裏と両脇
	float wet=clamp(max(front,smoothstep(2.6,0.4,p.y+(f-0.5)*2.5)*step(0.0,p.z)),0.0,1.0);
	float ledge=smoothstep(0.3,0.75,n.y+(f-0.5)*1.1); // 上の面と棚
	float moss=max(ledge*0.9,damp.g*smoothstep(0.45,0.6,g*0.5+f*0.5)*0.8*(1.0-0.75*land.y))*(1.0-0.8*land.x); // しぶきのかかる壁にも。乾いた土地や雪の中では少ない
	vec3 turf=mix(mix(vec3(0.03,0.05,0.014),vec3(0.10,0.13,0.04),ff*0.6+f*0.4),vec3(0.115,0.085,0.055)*(0.6+0.6*f),0.85*smoothstep(0.5,0.6,textureLod(tex,p.xz*0.0031+0.2,1.0).r+(f-0.5)*0.12)*flat_*step(8.0,p.y)); // 上の面では、まわりの地面と同じく、草のあいだに土がのぞく
	vec3 soil=mix(vec3(0.30,0.22,0.12),vec3(0.40,0.29,0.14),g)*(0.45+0.5*f+0.4*ff);
	c=mix(c,mix(turf,soil,land.y*smoothstep(0.75,0.35,damp.g*(1.0-flat_)+(g-0.5)*0.6)),moss*(1.0-0.75*front*(1.0-flat_)));
	c*=mix(1.0,0.42,wet);
	float px=length(fwidth(p)); float fine=smoothstep(0.2,0.03,px)*smoothstep(0.08,0.45,dot(NORMAL,VIEW)); // 斜めに見て、1画素に何十cmも入る所では凹凸を付けない。付けると点線になる
	float snow=0.0; if(land.x>0.0){ // 雪: 上の面を覆い、壁では張り出した層の上にだけ細く残る。水のかかる所では溶ける
		float over=T(vec2(s*0.0006,(y+0.9)*0.019))*0.6+T(vec2(s*0.0016+0.7,(y+0.9)*0.07))*0.4;
		snow=land.x*max(smoothstep(0.25,0.55,n.y+(f-0.5)*0.6),smoothstep(0.045,0.1,bed-over+(f-0.5)*0.07+(g-0.55)*0.12)*smoothstep(0.9,0.3,px)*0.85)*(1.0-0.9*max(front,wet));
		c=mix(c,vec3(0.62,0.68,0.78)*(0.27+0.1*f),snow);
	}
	ALBEDO=enc(c); ROUGHNESS=mix(0.95,0.5,wet*(1.0-moss*0.6)*(1.0-snow)); SPECULAR=mix(0.3,0.5,wet);
	if(fine*mid>0.0){ vec3 bare=NORMAL; NORMAL=mix(bump(NORMAL,VERTEX,((f*0.5+bed*mix(1.0,0.6,wet))*mid-(split*0.3+joint*0.4)*smoothstep(110.0,30.0,dist)+ff*mix(0.09,0.13,moss)*near*smoothstep(0.08,0.02,px))*fine*mix(1.0,0.4,wet)),bare,max(0.85*snow,mix(0.5,0.7,wet))); }
}
