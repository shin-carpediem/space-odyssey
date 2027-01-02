shader_type spatial;
render_mode shadows_disabled; // 影の届く距離の境目が、長い腕の途中に線になって出るため。地面へは影を落とす
// 一本の網を、腕ごとの関節の点に沿って曲げる。点は life/basin_sun.gd が毎コマ決める
const int ARMS=9, JOINTS=12;
uniform vec4 joint[108]; uniform vec4 side[108]; // 点と太さ / 断面の向きと、付け根からの長さ
#include "sun_skin.gdshaderinc"
void vertex(){
	int a=int(INSTANCE_CUSTOM.x+0.5)*JOINTS; float t=clamp(VERTEX.y,0.0,1.0)*float(JOINTS-1); int i=min(int(t),JOINTS-2); float f=t-float(i);
	vec4 p0=joint[a+max(i-1,0)], p1=joint[a+i], p2=joint[a+i+1], p3=joint[a+min(i+2,JOINTS-1)];
	vec4 at=0.5*(2.0*p1+(p2-p0)*f+(2.0*p0-5.0*p1+4.0*p2-p3)*f*f+(3.0*p1-p0-3.0*p2+p3)*f*f*f); vec3 along=normalize(0.5*((p2-p0)+2.0*(2.0*p0-5.0*p1+4.0*p2-p3)*f+3.0*(3.0*p1-p0-3.0*p2+p3)*f*f).xyz);
	vec4 s=mix(side[a+i],side[a+i+1],f); vec3 x=normalize(s.xyz-along*dot(s.xyz,along)), z=cross(x,along); grain=INSTANCE_CUSTOM.y; rise=COLOR.r;
	float turn=grain*6.2832; mat2 spin=mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn))); vec2 o=spin*VERTEX.xz, no=spin*NORMAL.xz; // 腕ごとに、筋の並びを回しておく
	m=vec3(o.x*at.w,s.w,o.y*at.w); VERTEX=at.xyz+(x*o.x+z*o.y)*at.w; NORMAL=normalize(x*no.x+z*no.y+along*NORMAL.y); w=VERTEX;
}
void fragment(){ vec3 c,em,n; vec4 air; float ro; skin(VERTEX,normalize(NORMAL),c,em,ro,n,air); ALBEDO=enc(c); EMISSION=enc(em); ROUGHNESS=ro; SPECULAR=0.3; NORMAL=n; FOG=air; }
