shader_type spatial;
render_mode unshaded,blend_premul_alpha,depth_draw_never,cull_back,skip_vertex_transform,fog_disabled,shadows_disabled;
#include "haven.gdshaderinc"
#include "screen.gdshaderinc"
// 光の矢の大群 (magic/volley.gd)。一本の道すじを時計 age から出し、まとめて一回で描く。両端のとがった、ふくらみのある楕円で、尾も羽根も無い。線で縁取らず、重なれば明るくなる。敵の体に当たったものは、えぐれてひびの入った傷になって冷める
// 行列: x 列 = 当たる所まで、y 列の長さ = 画面の幅に対する、長さの上限、z 列の向き = 当たる面の外向き、長さ = 矢の長さ、位置 = 生まれる所。INSTANCE_CUSTOM = (生まれる時刻, 飛ぶ秒, 生まれた時の長さの割合, 体に傷が残る秒。地面なら 0)
uniform float age=0.0; uniform float lit=1.0; // lit: 光の強さの設定
uniform vec3 shift=vec3(0.0); uniform mat4 pose=mat4(1.0); // 放った人が動いた分 (鳥の背から) / 的が動いた分
uniform float rush=2.0; // 飛ぶほど速くなる割合
varying float heat; varying float alive; varying float scar; varying vec2 loc; varying float seed; varying float far; varying float drag;
void vertex(){
	vec4 c=INSTANCE_CUSTOM; float t=age-c.x, q=clamp(t/c.y,0.0,1.0), k=(exp(rush*q)-1.0)/(exp(rush)-1.0), size=length(MODEL_MATRIX[2].xyz), e=max(t-c.y,0.0);
	vec3 o=MODEL_MATRIX[3].xyz, to=c.w>0.0?(pose*vec4(o+MODEL_MATRIX[0].xyz,1.0)).xyz-o:MODEL_MATRIX[0].xyz, n=normalize(mat3(pose)*MODEL_MATRIX[2].xyz), at=o+shift*(1.0-k)+to*k, way=normalize(to-shift); far=smoothstep(0.0,0.45,k);
	scar=step(1e-5,e)*step(0.001,c.w); heat=mix(1.0,exp(-e*3.5),scar); alive=step(0.0,t)*mix(step(e,0.0),smoothstep(c.w,c.w*0.6,e),scar); loc=vec2(VERTEX.x/0.167,VERTEX.y*2.0); seed=fract(c.x*37.7+c.y*91.3);
	vec3 see=normalize(at-CAMERA_POSITION_WORLD); float deep=dot(way,see), least=mix(0.78,0.62,k*k); vec3 over=way-see*deep; float lean=length(over); // 奥へ飛ぶ矢は真後ろから見えて、ただの粒になる。画面の上で進む方へ傾けて、いつも細長く見せる
	if(lean<least&&scar<0.5) way=see*sign(deep)*sqrt(1.0-least*least)+over/max(lean,1e-4)*least;
	vec3 y=way, x=normalize(cross(see,y)), z=vec3(0.0), wide; drag=0.45*(1.0-far); wide=vec3(1.45,1.05*(1.25+drag),1.0); // いつもこちらを向く、平たい一枚に描く。まわりのにじみの分だけ大きい。手前の速い間は、後ろに短いにじみを引く
	if(scar>0.5){ y=normalize(way-n*dot(way,n)+x*0.01); z=n; x=cross(y,z); wide=vec3(4.4,1.6,0.12)*(length(MODEL_MATRIX[1].xyz)>0.2?0.5:1.0); } // 体に沿って平たい。締めの大きな矢の傷は、控えめに
	float s=size*mix(c.z,1.0,k); if(scar<0.5) s=min(s,length(MODEL_MATRIX[1].xyz)*2.0*length(at-CAMERA_POSITION_WORLD)/PROJECTION_MATRIX[0][0]); s*=alive; // 目のすぐ前を通る矢が、画面をふさがない
	 vec3 v=VERTEX*wide;
	VERTEX=(VIEW_MATRIX*vec4(at+(x*v.x+y*v.y+z*v.z)*s,1.0)).xyz;
}
void fragment(){
	if(alive<=0.0||sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; // 守りの円の中には描かない
	float a, veil_=1.0; vec3 c;
	if(scar>0.5){
		float g=length(loc), w=atan(loc.x,loc.y), r=0.44+0.07*sin(w+seed*40.0)+0.05*sin(w*3.0+seed*90.0+sin(w*2.0+seed*23.0))+0.05*sin(w*7.0+seed*17.0+2.0*sin(w+seed*51.0)), px=fwidth(g)+0.03; // 輪郭は不ぞろいに欠ける
		float pit=smoothstep(r+px,r-px,g), rim=smoothstep(r-0.20,r-0.04,g)*pit, crack=0.0;
		for(int i=0;i<3;i++){ float h=fract(seed*7.3+float(i)*0.381), b=(float(i)+0.25+h*0.5)*2.094+seed*6.28; vec2 d=vec2(sin(b),cos(b)); float l=dot(loc,d), off=loc.x*d.y-loc.y*d.x+0.05*sin(l*17.0+h*30.0)+0.03*sin(l*39.0+h*70.0); // 三本のひびが、折れながら外へ走る
			crack=max(crack,smoothstep(1.0,0.5,abs(off)/max(0.06*(0.6+0.45*h-l*0.9)+0.001,fwidth(off)*0.7))*step(r*0.7,l)*step(l,0.6+0.4*h)); }
		c=mix(vec3(0.022,0.019,0.016)*(1.0+1.6*g),vec3(0.25,0.5,1.0),max(rim*0.4,crack*0.2)*heat); a=alive*max(pit*mix(0.72,0.9,rim),crack*0.85); // 暗くえぐれた傷。縁とひびだけが、少しの間光る
	}else{ // ふくらんだ光の弾。厚みのぶんだけ明るく、中心の細い芯から、淡い青、深い青へ落ちて、端は透けて消える
		float y=loc.y*(1.25+drag)-drag, u=abs(loc.x)*1.45, w=pow(max(1.0-y*y,0.0),0.6), q=u/max(w,1e-3), thick=w*sqrt(max(1.0-q*q,0.0)), all=pow(max(1.0-loc.y*loc.y,0.0),0.6), rim=all*sqrt(max(1.0-loc.x*loc.x/max(all*all,1e-4),0.0));
		float run=sin(y*5.0+age*26.0+seed*40.0+1.5*sin(loc.x*2.6+age*9.0+seed*20.0))*sin(y*2.3+age*15.0+seed*70.0); // 手前の大きな矢の中を、淡い濃淡が後ろへ流れる
		thick*=(1.0+0.16*run*(1.0-far))*mix(1.12,0.86,0.5+0.5*y); // こちらに近い、後ろの側が少し明るい
		float core=exp(-pow(u/(mix(0.19,0.34,far)*max(w,1e-3)),2.0))*smoothstep(0.25,1.0,w);
		c=mix(vec3(0.010,0.10,0.85),vec3(0.12,0.42,1.0),smoothstep(0.42,1.08,thick)); c=mix(c,vec3(1.0),core*0.95); // 外のにじみと端は深い青
		float glow=smoothstep(0.0,0.95,thick); a=max(glow,rim*rim*0.26)*smoothstep(0.3,0.9,-VERTEX.z); veil_=mix(0.30,0.78,smoothstep(0.30,1.05,thick)); // 重なると光が足されて明るくなり、白い塊になる手前で止まる。目の前を横切るものは薄い
	}
	c*=mix(0.45,1.0,lit); a*=mix(0.75,1.0,lit);
	ALBEDO=enc(c)*a; ALPHA=a*veil_;
}
