shader_type spatial;
render_mode unshaded, cull_back;
#include "grotto.gdshaderinc"
// 別世界の中の水晶。COLOR: r 面ごとの乱数 / g 根もと 0 から先 1 / b 縁で 0、面のまん中で 1 (Gem.shard)
// 一つずつの [入口からの道のり, 石の色, 焼いた明るさ, 乱数] は、群れでは INSTANCE_CUSTOM、大きな柱では UV と UV2 が持つ
uniform bool many=false; uniform mat4 home; // home: 世界の座標から、氷河の座標へ (群れだけが使う)
varying vec3 p; varying vec3 n; varying vec3 eye; varying vec4 own; varying float ring;
void vertex(){
	mat4 to=many?home:inverse(MODEL_MATRIX), way=many?home*MODEL_MATRIX:mat4(1.0); own=many?INSTANCE_CUSTOM:fresh_cut?vec4(gate+30.0,1.2,0.5,0.3):vec4(UV,UV2); p=(way*vec4(VERTEX,1.0)).xyz; n=normalize(mat3(way)*NORMAL); ring=wave(many?(way*vec4(0.0,0.0,0.0,1.0)).xyz:p,own.x); eye=(to*vec4(CAMERA_POSITION_WORLD,1.0)).xyz;
}
void fragment(){
	float dist=length(p-eye), id=COLOR.r, lit=gain*(1.0+2.2*ring), lum=(many?own.z*1.7+0.16:own.z)*lit; vec3 v=(p-eye)/max(dist,0.001), N=normalize(n), tint=stone(own.y);
	vec3 q=p+refract(v,N,0.67)*1.1; float i1=texture(facets,vec2(q.x+q.y*0.31,q.y*0.55+q.z*0.42)*0.066+own.w).a, i2=texture(facets,vec2(q.z-q.x*0.37,q.x+q.y*0.31)*0.15+own.w*7.0).a, in_=i1*0.6+i2*0.4;
	vec3 L=mix(vec3(0.45,0.85,1.0),tint*2.5+0.2,0.6)*lum*(0.55+0.45*N.y*sign(0.5-step(p.y,-4.0)))+day_in(own.x)*0.25; float nv=clamp(dot(N,-v),0.0,1.0), env=hash13(floor(reflect(v,N)*vec3(3.1,2.3,2.7)+7.0+own.w*9.0)); vec3 hue=tint*(0.7+0.6*id);
	vec3 o=hue*(0.18+id*id)*(0.10+2.2*in_*in_)*(L*4.2+0.03)+(L*0.55+vec3(0.02,0.05,0.07))*(0.05+0.85*pow(1.0-nv,4.0))*(0.2+1.6*env);
	o+=(tint*1.5+0.03)*pow(max(1.0-COLOR.g,0.0),1.8)*(0.05+2.1*in_*in_)*(0.25+0.75*nv*nv)*(many?3.4:1.5)*lit*(0.9+0.1*sin(game_time*0.5+own.w*40.0)); // 根もとの奥にともる光
	o+=tint*(0.02+0.10*in_)*lit+(tint+0.15)*step(0.86,i2)*env*env*env*0.55*lit;
	o+=smoothstep(0.022+fwidth(COLOR.b),0.0,COLOR.b)*(tint*1.2+0.10)*(0.05+1.2*lum)*(0.3+1.1*env)*smoothstep(90.0,20.0,dist); // 光を返す角
	if(many) o*=mix(0.28,1.0,smoothstep(0.24,0.46,COLOR.g)); // 根もとは壁の陰に沈む
	ALBEDO=deepen(many?o*1.9:o,dist);
}
