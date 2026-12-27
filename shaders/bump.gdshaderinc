// 高さ(m)の画面微分から法線を傾ける。UVも接線も要らない。
vec3 bump(vec3 n, vec3 vpos, float h){
	vec3 px=dFdx(vpos), py=dFdy(vpos);
	vec3 r1=cross(py,n), r2=cross(n,px); float det=dot(px,r1);
	vec3 g=sign(det)*(dFdx(h)*r1+dFdy(h)*r2);
	return normalize(max(abs(det),1e-9)*n-clamp(g,vec3(-abs(det)*0.9),vec3(abs(det)*0.9)));
}
