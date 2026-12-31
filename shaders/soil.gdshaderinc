// 足もとの大地と同じ土と岩。地面と同じ絵 (world/ground.png: g 土と小石、b 岩肌) と、その土地の色で描く。鉱脈蛇・泥甲獣の体と、割れた地面が使う
uniform sampler2D ground: repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec4 soil:source_color=vec4(0.45,0.36,0.26,1.0); uniform vec4 stone:source_color=vec4(0.42,0.38,0.34,1.0); // その土地の土と岩 (beasts.gd)
// 体の大きなむら。fbm (noise.gdshaderinc) の細かい二段を省き、明るさをそろえたもの。細かな粒は、地面の絵 (earthen) が受け持つ
float soft(vec3 p){ return (0.5*vnoise(p)+0.25*vnoise(p*2.03+17.1)+0.125*vnoise((p*2.03+17.1)*2.03+17.1))*1.107; }
vec4 earthen(vec3 m, vec3 n){ // m: 実寸 (m) の位置
	vec3 w=pow(abs(n)+0.01,vec3(6.0)); w/=w.x+w.y+w.z; vec4 a=texture(ground,m.yz*0.52)*w.x+texture(ground,m.zx*0.52)*w.y+texture(ground,m.xy*0.52)*w.z;
	return mix(a,texture(ground,m.yz*0.075)*w.x+texture(ground,m.zx*0.075)*w.y+texture(ground,m.xy*0.075)*w.z,0.5); } // 近くの粒と、離れて見える大きなむらを重ねる

// 濡れた泥。砂粒、小石、草の切れ端が混じり、所々は乾きかけてひびが走る。つやは wetness (0〜1) の高い筋と先だけに残る
vec3 sludge(vec3 m, vec4 g, float wetness, out float ro, out float h){
	vec3 dry=dec(soil.rgb); vec3 grey=mix(dry,vec3(dot(dry,vec3(0.33)))*vec3(1.04,1.0,0.95),0.45); float blot=vnoise(m*0.55+4.0), grain=vnoise(m*7.0);
	vec3 c=grey*(0.17+0.15*blot+0.22*g.g); c*=0.75+0.5*grain; ro=mix(0.72,0.13,wetness*(1.0-0.5*g.g)); h=g.g*0.16+grain*0.03;
	float crust=smoothstep(0.52,0.70,vnoise(m*0.42+9.0)+0.25*(g.g-0.5))*(1.0-wetness)*0.8; float w=abs(vnoise(m*1.15+vnoise(m*2.6)*0.7)-0.5)*2.0; float split=smoothstep(0.10,0.02,w)*crust; c=mix(c,grey*(0.42+0.5*g.g),crust*0.8); c*=1.0-0.7*split; ro=mix(ro,0.95,crust); h-=split*0.15;
	float bare=1.0-0.85*wetness; float peb=bare*smoothstep(0.76,0.82,vnoise(m*4.2+21.0)); c=mix(c,mix(c,dec(stone.rgb)*(0.20+0.4*g.b),0.6),peb); ro=mix(ro,0.7,peb); h+=peb*0.12;
	float straw=bare*smoothstep(0.82,0.88,vnoise(vec3(m.x*11.0+m.y*3.0,m.y*1.4,m.z*11.0-m.y*2.5)))*step(0.5,vnoise(m*0.8+31.0)); c=mix(c,vec3(0.22,0.19,0.08)*(0.6+0.8*grain),straw*0.8); ro=mix(ro,0.8,straw); h+=straw*0.04;
	return c; }
