// 息をする岩肌の、動かない模様。画素ごとに計算すると重いので、始めに一度だけ breath_skin.gdshader が絵に描いておく。先に noise を読むこと
const vec2 SHEET=vec2(23.0,15.0); // 絵が覆う広さ (m)。まん中は岩肌のまん中
// 岩の皮は、板に分かれている。[継ぎ目までの隔たり (m), その板の番号 0〜1]
vec2 plate(vec2 q){ q+=(vec2(vnoise(vec3(q*0.9,1.0)),vnoise(vec3(q*0.9,8.0)))-0.5)*1.5+(vec2(vnoise(vec3(q*3.7,4.0)),vnoise(vec3(q*3.7,6.0)))-0.5)*0.35; q*=vec2(0.38,0.55); vec2 b=floor(q), to=vec2(0.0), best=vec2(0.0); float one=9.0;
	for(int i=0;i<9;i++){ vec2 c=b+vec2(float(i%3)-1.0,float(i/3)-1.0), d=c+0.15+0.7*vec2(hash13(vec3(c,3.0)),hash13(vec3(c,9.0)))-q; float l=dot(d,d); if(l<one){ one=l; to=d; best=c; } }
	float gap=9.0; for(int i=0;i<9;i++){ vec2 c=b+vec2(float(i%3)-1.0,float(i/3)-1.0); if(c==best) continue; vec2 d=c+0.15+0.7*vec2(hash13(vec3(c,3.0)),hash13(vec3(c,9.0)))-q; gap=min(gap,dot((to+d)*0.5,normalize(d-to))); }
	return vec2(gap*2.1,hash13(vec3(best,17.0))); }
