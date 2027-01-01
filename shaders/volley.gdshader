shader_type spatial;
render_mode unshaded,blend_premul_alpha,depth_draw_never,cull_back,skip_vertex_transform,fog_disabled,shadows_disabled;
#include "haven.gdshaderinc"
#include "screen.gdshaderinc"
// 光の矢の大群 (magic/volley.gd)。一本の道すじを時計 age から出し、まとめて一回で描く。両端のとがった、ふくらみのある楕円で、尾も羽根も無い。敵の体に当たったものは、体に沿った浅い跡になって冷める
// 行列: x 列 = 当たる所まで、y 列 = 道のふくらみ、z 列の向き = 当たる面の外向き、長さ = 矢の長さ、位置 = 生まれる所。INSTANCE_CUSTOM = (生まれる時刻, 飛ぶ秒, 生まれた時の長さの割合, 体に跡が残る秒。地面なら 0)
uniform float age=0.0; uniform float lit=1.0; // lit: 光の強さの設定
uniform vec3 shift=vec3(0.0); uniform mat4 pose=mat4(1.0); // 放った人が動いた分 (鳥の背から) / 的が動いた分
varying float heat; varying float alive; varying float scar;
void vertex(){
	vec4 c=INSTANCE_CUSTOM; float t=age-c.x, q=clamp(t/c.y,0.0,1.0), k=q*(0.25+0.75*q), size=length(MODEL_MATRIX[2].xyz), e=max(t-c.y,0.0);
	vec3 o=MODEL_MATRIX[3].xyz, to=c.w>0.0?(pose*vec4(o+MODEL_MATRIX[0].xyz,1.0)).xyz-o:MODEL_MATRIX[0].xyz, arc=MODEL_MATRIX[1].xyz, n=normalize(mat3(pose)*MODEL_MATRIX[2].xyz), at=o+shift*(1.0-k)+to*k+arc*4.0*k*(1.0-k), way=normalize(to+arc*4.0*(1.0-2.0*k));
	scar=step(1e-5,e)*step(0.001,c.w); heat=mix(1.0,exp(-e*2.6),scar); alive=step(0.0,t)*mix(step(e,0.0),smoothstep(c.w,c.w*0.6,e),scar);
	vec3 y=way, x=normalize(cross(y,abs(y.y)<0.9?vec3(0.0,1.0,0.0):vec3(1.0,0.0,0.0))), z=cross(x,y), wide=vec3(1.0);
	if(scar>0.5){ y=normalize(way-n*dot(way,n)+x*0.01); z=n; x=cross(y,z); wide=vec3(1.5,0.8,0.16); } // 体に沿って平たい
	float s=size*mix(c.z,1.0,k)*smoothstep(0.0,0.22,q)*alive; vec3 v=VERTEX*wide;
	VERTEX=(VIEW_MATRIX*vec4(at+(x*v.x+y*v.y+z*v.z)*s,1.0)).xyz; vec3 m=NORMAL/wide; NORMAL=normalize((VIEW_MATRIX*vec4(x*m.x+y*m.y+z*m.z,0.0)).xyz);
}
void fragment(){
	if(alive<=0.0||sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; // 守りの円の中には描かない
	float f=clamp(dot(NORMAL,normalize(-VERTEX)),0.0,1.0);
	vec3 c=mix(vec3(0.10,0.24,0.62),vec3(0.42,0.63,0.95),smoothstep(0.0,0.5,f)); c=mix(c,vec3(0.90,0.95,1.0),smoothstep(0.4,0.92,f)); // 縁は淡い青、まん中は月の銀白。縁が締まるので、明るい空の前でも形が見える
	float a=mix(0.5,0.96,smoothstep(0.0,0.4,f))*smoothstep(1.0,4.5,-VERTEX.z); // 目の前を横切るものは薄い
	c=mix(vec3(0.035,0.045,0.07),c,heat)*mix(0.45,1.0,lit); a*=mix(0.75,1.0,lit)*mix(1.0,alive,scar);
	ALBEDO=enc(c)*a; ALPHA=a;
}
