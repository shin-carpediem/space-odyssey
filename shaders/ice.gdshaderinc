// 氷の欠けた面と、中を通る割れ目。氷河の外 (ice.gdshader) と、奥の通路 (grotto.gdshader) が使う
uniform sampler2D ground:repeat_enable,filter_linear_mipmap_anisotropic; // 割れて面の立った岩の絵 (ground.png の b)
float crack(vec3 q,vec3 w,vec3 dx,vec3 dy){ float h=0.0; if(w.x>0.05) h+=textureGrad(ground,q.yz,dx.yz,dy.yz).b*w.x; if(w.y>0.05) h+=textureGrad(ground,q.zx,dx.zx,dy.zx).b*w.y; if(w.z>0.05) h+=textureGrad(ground,q.xy,dx.xy,dy.xy).b*w.z; return h; }
// 割れの高さと、画面の右と上へ一画素進んだ差。絵を少しずらして読み直して解くので、近くでも画素の四角が出ない
vec3 chip(vec3 q,vec3 w,vec3 dx,vec3 dy){ float h=crack(q,w,dx,dy), k=max(1.0,0.003/max(max(length(dx),length(dy)),1e-7)); return vec3(h,(crack(q+dx*k,w,dx,dy)-h)/k,(crack(q+dy*k,w,dx,dy)-h)/k); }
// 絵の一画素が画面で何画素にも広がる近さでは、ぼかして読む。細い線が数珠や階段に見えない。u: 絵の上で画面の一画素が進む長さ
float blur(vec3 dx,vec3 dy){ float u=max(max(length(dx),length(dy)),1e-6)*512.0; return max(1.0,3.0*smoothstep(1.4,0.3,u)/u); }
// 氷の中を通る割れ目の面。場所だけで決まるので、氷の面の境でも線がつながる。角で折れ、ところどころで細って消える。px: 画面の一画素の幅 (m)、v: 消える所を決めるむら
float sheet(vec3 q,vec3 a,vec3 b,float gap,float px,float v){
	float t=dot(q,b), s=dot(q,a)/gap+abs(fract(t*0.37)-0.5)*0.36+abs(fract(t*1.31+0.3)-0.5)*0.12+abs(fract(t*4.7)-0.5)*0.022, id=floor(s); float r=fract(sin(id*127.1+gap*31.7)*43758.5453);
	float d=abs(s-id-0.3-0.4*r)/(fwidth(s)+1e-5), w=0.006*smoothstep(0.40,0.66,r<0.5?v:1.0-v)/px; return clamp((w+0.6-d)/1.2,0.0,1.0)*min(w,1.0)+0.22*exp(-d*px*22.0)*min(w,1.0); // d と w は画素で数える。面が割れ目に沿って傾いていても、帯に広がらない
}
