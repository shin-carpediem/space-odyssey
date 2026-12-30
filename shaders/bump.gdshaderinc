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
// まっすぐな線が角で折れ、途中で枝分かれし、両端が細って消えるひび。画像は読まない。q: 面に沿った場所 (m)。1×1.3 m のますごとに一本。戻り値は、ひびの真ん中で 1
float fissure(vec2 q){
	q*=1.3; vec2 cell=vec2(1.3,1.7), g=q/cell, id=floor(g), u=(g-id-0.5)*cell; float h=fract(sin(dot(id,vec2(127.1,311.7)))*43758.5453), a=(h-0.5)*2.2, c=cos(a), s=sin(a);
	vec2 v=vec2(u.x*c+u.y*s,u.y*c-u.x*s); float d=v.x+0.1-abs(fract(v.y*1.7+h*7.0)-0.5)*0.36-abs(fract(v.y*4.3+h*13.0)-0.5)*0.11; // 折り返す直線を二つ重ねて、角のある折れ線にする
	float k=v.y-0.3*(h-0.5), w=0.013*smoothstep(0.62,0.05,abs(v.y)), w2=0.009*smoothstep(0.42,0.1,k)*step(0.0,k);
	return max(clamp((w-abs(d))/(w*0.65+1e-5),0.0,1.0),clamp((w2-abs(d-k*0.85))/(w2*0.65+1e-5),0.0,1.0));
}
