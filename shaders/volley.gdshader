shader_type spatial;
render_mode unshaded,blend_premul_alpha,depth_draw_always,cull_back,skip_vertex_transform,fog_disabled,shadows_disabled;
#include "haven.gdshaderinc"
#include "screen.gdshaderinc"
// 光の矢の大群 (magic/volley.gd)。一本の道すじを時計 age から出し、まとめて一回で描く。両端のとがった、ふくらみのある楕円で、尾も羽根も無い。陰は付けず、まぶしい芯を濃い青で縁取る。敵の体に当たったものは、えぐれてひびの入った傷になって冷める
// 奥行きを書くのは、後ろの草の陰 (SSAO) が矢の上に粒になって出るのを防ぐため。先に出た遠い矢から順に描かれるので、手前の矢に隠される側が抜けることはない
// 行列: x 列 = 当たる所まで、z 列の向き = 当たる面の外向き、長さ = 矢の長さ、位置 = 生まれる所。INSTANCE_CUSTOM = (生まれる時刻, 飛ぶ秒, 生まれた時の長さの割合, 体に傷が残る秒。地面なら 0)
uniform float age=0.0; uniform float lit=1.0; // lit: 光の強さの設定
uniform vec3 shift=vec3(0.0); uniform mat4 pose=mat4(1.0); // 放った人が動いた分 (鳥の背から) / 的が動いた分
uniform float rush=2.0; // 飛ぶほど速くなる割合
varying float heat; varying float alive; varying float scar; varying vec2 loc; varying float seed;
void vertex(){
	vec4 c=INSTANCE_CUSTOM; float t=age-c.x, q=clamp(t/c.y,0.0,1.0), k=(exp(rush*q)-1.0)/(exp(rush)-1.0), size=length(MODEL_MATRIX[2].xyz), e=max(t-c.y,0.0);
	vec3 o=MODEL_MATRIX[3].xyz, to=c.w>0.0?(pose*vec4(o+MODEL_MATRIX[0].xyz,1.0)).xyz-o:MODEL_MATRIX[0].xyz, n=normalize(mat3(pose)*MODEL_MATRIX[2].xyz), at=o+shift*(1.0-k)+to*k, way=normalize(to);
	scar=step(1e-5,e)*step(0.001,c.w); heat=mix(1.0,exp(-e*3.5),scar); alive=step(0.0,t)*mix(step(e,0.0),smoothstep(c.w,c.w*0.6,e),scar); loc=vec2(VERTEX.x/0.167,VERTEX.y*2.0); seed=fract(c.x*37.7+c.y*91.3);
	vec3 see=normalize(at-CAMERA_POSITION_WORLD); float deep=dot(way,see), least=mix(0.78,0.55,k*k); vec3 over=way-see*deep; float lean=length(over); // 奥へ飛ぶ矢は真後ろから見えて、ただの粒になる。画面の上で進む方へ傾けて、いつも細長く見せる
	if(lean<least&&scar<0.5) way=see*sign(deep)*sqrt(1.0-least*least)+over/max(lean,1e-4)*least;
	vec3 y=way, x=normalize(cross(see,y)), z=vec3(0.0), wide=vec3(1.3,1.12*mix(1.67,1.0,smoothstep(0.02,0.3,k)),1.3); // いつもこちらを向く、平たい一枚に描く。まわりのにじみの分だけ太い。手前の速い間は、進む向きに伸びる
	if(scar>0.5){ y=normalize(way-n*dot(way,n)+x*0.01); z=n; x=cross(y,z); wide=vec3(3.2,1.15,0.12); } // 体に沿って平たい
	float s=size*mix(c.z,1.0,k)*alive; vec3 v=VERTEX*wide;
	VERTEX=(VIEW_MATRIX*vec4(at+(x*v.x+y*v.y+z*v.z)*s,1.0)).xyz;
}
void fragment(){
	if(alive<=0.0||sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; // 守りの円の中には描かない
	float a; vec3 c;
	if(scar>0.5){
		float g=length(loc), w=atan(loc.x,loc.y), r=0.44+0.13*sin(w*2.0+seed*40.0)+0.08*sin(w*5.0+seed*90.0)+0.04*sin(w*11.0+seed*17.0), px=fwidth(g)+0.03; // 輪郭は不ぞろいに欠ける
		float pit=smoothstep(r+px,r-px,g), rim=smoothstep(r-0.20,r-0.04,g)*pit, crack=0.0;
		for(int i=0;i<3;i++){ float h=fract(seed*7.3+float(i)*0.381), b=(float(i)+0.25+h*0.5)*2.094+seed*6.28; vec2 d=vec2(sin(b),cos(b)); float l=dot(loc,d), off=loc.x*d.y-loc.y*d.x+0.05*sin(l*17.0+h*30.0)+0.03*sin(l*39.0+h*70.0); // 三本のひびが、折れながら外へ走る
			crack=max(crack,smoothstep(1.0,0.5,abs(off)/max(0.06*(0.6+0.45*h-l*0.9)+0.001,fwidth(off)*0.7))*step(r*0.7,l)*step(l,0.6+0.4*h)); }
		c=mix(vec3(0.022,0.019,0.016)*(1.0+1.6*g),vec3(0.25,0.5,1.0),max(rim*0.7,crack*0.3)*heat*0.9); a=alive*max(pit*mix(0.72,0.9,rim),crack*0.85); // 暗くえぐれた傷。縁とひびだけが、少しの間光る
	}else{
		float y=min(abs(loc.y)*1.12,1.0), u=abs(loc.x), w=0.76*pow(max(1.0-y*y,0.0),0.8), all=pow(max(1.0-loc.y*loc.y,0.0),0.8), q=u/max(w,1e-3), px=fwidth(u-w)*0.7, solid=smoothstep(px,-px,u-w);
		c=mix(vec3(1.0),vec3(0.20,0.52,1.0),smoothstep(0.18,0.74,q)); c=mix(c,vec3(0.010,0.10,0.80),smoothstep(0.62,0.90,q)); // まぶしい芯から淡い青へ、いちばん外は濃い青がくっきり縁取る
		float halo=clamp(1.0-(u-w)/max(all-w,1e-3),0.0,1.0); c=mix(vec3(0.05,0.26,1.0),c,solid); a=mix(halo*halo*0.55,1.0,solid)*smoothstep(0.3,0.9,-VERTEX.z); // ごく狭い青いにじみ。目の前を横切るものは薄い
	}
	c*=mix(0.45,1.0,lit); a*=mix(0.75,1.0,lit);
	ALBEDO=enc(c)*a; ALPHA=a;
}
