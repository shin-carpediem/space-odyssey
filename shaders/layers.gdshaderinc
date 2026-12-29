// 滝の崖 (cliff) と、その両脇へ上げた山肌 (terrain) に同じ地層を通す。星の座標だけで決まるので、二つの網の境でも縞がずれない。
// l: 星の中心から見た位置、h: 基準の半径からの高さ、f: 1〜数 m の細かなむら。返り値は 色 / 割れ目の暗さ
vec4 layers(sampler2D tx,vec3 l,float h,float f,float dist,out float bed){
	float s=dot(l,vec3(0.62,0.31,0.72)); float g=textureLod(tx,vec2(dot(l,vec3(0.7,0.2,-0.68)),h+s*0.3)*0.011,3.0).r;
	float y=h+(g-0.5)*4.0; float lay=texture(tx,vec2(s*0.0016+0.7,y*0.07)).r;
	bed=texture(tx,vec2(s*0.0006,y*0.019)).r*0.6+lay*0.4; // 層ごとの濃さ
	float split=smoothstep(0.03+dist*0.0003,0.0,abs(texture(tx,vec2(s*0.0012+0.5,y*0.026)).r-0.5)); // 層の境目の、暗い筋
	vec3 c=mix(vec3(0.05,0.046,0.043),vec3(0.185,0.16,0.135),smoothstep(0.38,0.62,bed))*mix(0.55,1.4,f);
	return vec4(mix(c,vec3(0.26,0.16,0.1)*mix(0.6,1.3,f),0.35*smoothstep(0.55,0.72,g)),split); // 鉄錆の染み
}
