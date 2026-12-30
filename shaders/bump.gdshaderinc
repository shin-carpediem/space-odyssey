// 高さ(m)の画面微分から法線を傾ける。UVも接線も要らない。
vec3 tilt(vec3 n, vec3 vpos, vec2 dh){ // dh: 画面の右と上へ一画素進んだときの高さの差
	vec3 px=dFdx(vpos), py=dFdy(vpos);
	vec3 r1=cross(py,n), r2=cross(n,px); float det=dot(px,r1);
	vec3 g=sign(det)*(dh.x*r1+dh.y*r2);
	return normalize(max(abs(det),1e-9)*n-clamp(g,vec3(-abs(det)*0.9),vec3(abs(det)*0.9)));
}
vec3 bump(vec3 n, vec3 vpos, float h){ return tilt(n,vpos,vec2(dFdx(h),dFdy(h))); }
// 日がかすめる面で、細かな凹凸が日を拾ったり背いたりして、白と黒の点々になるのを抑える。凹凸 b のために明るさが、もとの面 n から外れてよい幅を、日が斜めなほど狭くする。日が高ければ何もしない。s: 日の向き
vec3 graze(vec3 n, vec3 b, vec3 s){ float f=max(dot(n,s),0.0), d=dot(b,s)-dot(n,s), w=mix(0.02+0.5*f,8.0,smoothstep(0.35,0.8,f)); return normalize(b-s*(d-d*w/(w+abs(d)))); } // 端で切らずに、なだらかに詰める。切ると、明るさが二つの値に分かれて、やはり粒に見える
