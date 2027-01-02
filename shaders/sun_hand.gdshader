shader_type spatial;
render_mode shadows_disabled; // 影の届く距離の境目が、長い腕の途中に線になって出るため。地面へは影を落とす
// 手。指を、節ごとに手のひらの側へ曲げる。INSTANCE_CUSTOM: 曲げ 0 開ききる〜1 握る / 腕ごとの違い / 手の長さ (m)
#include "sun_digits.gdshaderinc"
#include "sun_skin.gdshaderinc"
vec3 swing(vec3 v,vec3 k,float a){ return v*cos(a)+cross(k,v)*sin(a)+k*dot(k,v)*(1.0-cos(a)); }
void vertex(){
	int d=int(UV.x+0.5); float curl=INSTANCE_CUSTOM.x; grain=INSTANCE_CUSTOM.y; rise=COLOR.r; m=VERTEX*INSTANCE_CUSTOM.z; vec3 v=VERTEX, n=NORMAL;
	for(int j=KNOTS-1;j>=0;j--){ float at=KNOT[d*KNOTS+j]; if(at>8.0) continue; float k=smoothstep(at-0.03,at+0.03,UV.y); if(k<=0.0) continue;
		float own=0.75+0.5*fract(sin(float(d)*12.9+float(j)*4.1+grain*78.2)*43758.5), a=(mix(-0.34,1.15,curl)*(j==0?0.8:1.0)+(own-1.0)*0.55)*own*k; // 指ごと、節ごとに、曲がりがそろわない
		vec3 o=ROOT[d]+WAY[d]*at; v=o+swing(v-o,HINGE[d],a); n=swing(n,HINGE[d],a); }
	VERTEX=v; NORMAL=n; w=sun+vec3(sun_r*9.0); // 手は、いつも付け根から遠い
 }
void fragment(){ vec3 c,em,n; vec4 air; float ro; skin(VERTEX,normalize(NORMAL),c,em,ro,n,air); ALBEDO=enc(c); EMISSION=enc(em); ROUGHNESS=ro; SPECULAR=0.3; NORMAL=n; FOG=air; }
