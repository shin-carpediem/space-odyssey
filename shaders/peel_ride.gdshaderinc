#include "peel.gdshaderinc"
// 捲土 (life/peel.gd) の面に乗って運ばれる木と岩。元の木の材質に、この文を足した写しで描く。MODEL_MATRIX は元の所に立つ姿のままなので、色も風も変わらない
// c: [横 s, 前 z, 1 なら岩]。面が届く前と、過ぎた後は、元の所に立つ姿とぴったり重なる。だから、本物との入れかわりは、いつでも見えない
mat4 ride(mat4 m,vec4 c){
	if(dot(m[0].xyz,m[0].xyz)<1e-6) return m; // 空いている番号
	float s=c.x, z=c.y, r=rad(s), ld=lead(s), a=(ld+r-z)/r-HALF_PI, k=1.0, e=calm(), y=0.0; vec2 u=vec2(0.0,1.0), q=vec2(z,0.0);
	if(r>2.0&&a>-HALF_PI){
		if(a<1.25){ q=prof(s,r,ld,a,0.6); vec2 d=prof(s,r,ld,a+0.05,0.6)-q; u=normalize(mix(normalize(vec2(d.y,-d.x)),u,0.3)); q.y+=4.0*e; k=smoothstep(1.25,1.0,a);
			if((abs(s-tears[0].x)<tears[0].z+3.0&&a>-0.9)||(c.z>0.5&&a>-1.3)) k=0.0; } // 裂け目の上には立てない。立った面に付いた岩は、白い貼り紙に見える
		else { float w=(ld+fore(s,r)-z)/tail(s,r); if(w<1.0){ q.y=max(back(s,r,ld,w).y+2.0*e-0.4,0.0); k=smoothstep(0.16,0.22,w); } }
		k=max(k,e); u=normalize(mix(u,vec2(0.0,1.0),e)); y=q.y*(1.0-man.z*smoothstep(60.0,16.0,distance(vec2(s,q.x),man.xy)));
	}
	vec3 from=normalize(vec3(s,lay.w,z))*(lay.w+ground_at(vec2(s,z))), to=normalize(vec3(s,lay.w,q.x))*(lay.w+ground_at(vec2(s,q.x))+y);
	mat3 b=frame*mat3(vec3(1.0,0.0,0.0),vec3(0.0,u.y,u.x),vec3(0.0,-u.x,u.y))*transpose(frame)*mat3(m)*max(k,1e-5);
	return mat4(vec4(b[0],0.0),vec4(b[1],0.0),vec4(b[2],0.0),vec4(m[3].xyz+frame*(to-from),1.0));
}
