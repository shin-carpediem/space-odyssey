shader_type spatial;
render_mode cull_back;
#include "screen.gdshaderinc"
#include "bump.gdshaderinc"
// 滝の崖。水平の地層と縦の割れ目。水の落ちるまわりと水ぎわは暗く濡れ、棚には苔が付く。座標は滝の節のもの (水面が高さ 0)。
// 画面の多くを占めるので、模様は計算せず、地面と同じ継ぎ目のない模様の画像を、壁に沿った向きに引き伸ばして読む
uniform sampler2D tex:repeat_enable,filter_linear_mipmap;
varying vec3 p; varying vec3 n;
void vertex(){ p=VERTEX; n=NORMAL; }
float T(vec2 u){ return texture(tex,u).r; }
void fragment(){
	float dist=length(VERTEX); float mid=smoothstep(420.0,60.0,dist), near=smoothstep(45.0,5.0,dist);
	float s=atan(p.x,p.z+42.0)*85.0; float flat_=smoothstep(0.55,0.85,n.y); vec2 q=n.y>0.7?p.xz:vec2(s,p.y);
	float g=textureLod(tex,q*0.011,3.0).r, f=T(q*0.083+0.3), ff=T(q*0.7);
	float y=p.y+(g-0.5)*2.5; float lay=T(vec2(s*0.0016+0.7,y*0.07));
	float bed=T(vec2(s*0.0006,y*0.019))*0.6+lay*0.4; // 層ごとの濃さ
	float split=smoothstep(0.03+dist*0.0003,0.0,abs(T(vec2(s*0.0012+0.5,y*0.026))-0.5))*(1.0-flat_); // 層の境目の、暗い筋
	float joint=smoothstep(0.03+dist*0.0003,0.0,abs(T(vec2(s*0.022+f*0.05,y*0.0035))-0.5))*(1.0-flat_)*smoothstep(0.4,0.6,lay); // 縦の割れ目は、層ごとに途切れる
	vec3 c=mix(vec3(0.05,0.046,0.043),vec3(0.185,0.16,0.135),smoothstep(0.38,0.62,bed))*mix(0.55,1.4,f)*mix(1.0,0.6+0.8*ff,near);
	c=mix(c,vec3(0.26,0.16,0.1)*mix(0.6,1.3,f),0.35*smoothstep(0.55,0.72,g)*(1.0-flat_)); // 鉄錆の染み
	c*=1.0-0.6*max(split,joint)*mix(0.6,1.0,mid);
	float front=smoothstep(-20.0,8.0,p.z)*smoothstep(38.0,22.0,abs(p.x)+(g-0.5)*20.0); // 滝の裏と両脇
	float wet=clamp(max(front,smoothstep(2.6,0.4,p.y+(f-0.5)*2.5)*step(0.0,p.z)),0.0,1.0);
	float moss=max(smoothstep(0.3,0.75,n.y+(f-0.5)*1.1)*0.9,smoothstep(50.0,24.0,abs(p.x))*smoothstep(0.0,20.0,p.z)*smoothstep(0.45,0.6,g*0.5+f*0.5)*0.8); // 棚の上と、しぶきのかかる壁
	c=mix(c,mix(vec3(0.03,0.05,0.014),vec3(0.10,0.13,0.04),ff*0.6+f*0.4),moss*(1.0-0.75*front*(1.0-flat_)));
	c*=mix(1.0,0.42,wet);
	ALBEDO=enc(c); ROUGHNESS=mix(0.95,0.38,wet*(1.0-moss*0.6)); SPECULAR=mix(0.3,0.5,wet);
	float fine=smoothstep(0.35,0.08,length(fwidth(p))); // 斜めに見て、1画素に何十cmも入る所では凹凸を付けない。付けると点線になる
	NORMAL=bump(NORMAL,VERTEX,((f*0.5+bed*1.1)*mid-(split*0.3+joint*0.4)*smoothstep(110.0,30.0,dist)+ff*mix(0.09,0.13,moss)*near)*fine);
}
