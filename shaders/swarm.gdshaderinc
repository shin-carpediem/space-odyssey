// 戻る街へ集まる、かけらと塵の道すじ (world/rebirth.gd)。動きはすべてここで決め、CPU は並べるだけ
// 並べる側が渡す行列: 位置 = 行き着く所、x 列 = そこから浮き上がる瓦礫の足もとまで、y 列 = 上向き、z 列の長さ = 大きさ。色ではなく INSTANCE_CUSTOM = (着く時刻, 種, 光り方, 0 集まる 1 余って落ちる)
global uniform float rebirth; global uniform float game_time;
const float GATHER=2.0; // Rebirth.GATHER と同じ
vec4 path(mat4 m,vec4 c){ // xyz: 世界の中の位置 / w: 大きさの割合
	vec3 to=m[3].xyz, up=normalize(m[1].xyz), off=m[0].xyz; float s=c.y, t=rebirth;
	vec3 sway=(vec3(sin(t*0.7+s*40.0),0.0,cos(t*0.6+s*70.0))); sway-=up*dot(sway,up);
	if(c.w>0.5){ float q=clamp((t-c.x)/3.2,0.0,1.0); return vec4(to+off*q*q*(0.6+0.4*q)+sway*q*1.2,step(c.x,t)*smoothstep(1.0,0.55,q)*smoothstep(0.0,0.08,q)); } // 残った塵は、光りながら降って消える
	float rise0=0.2+s*1.6, rise=smoothstep(rise0,rise0+2.6,t), g=smoothstep(max(GATHER+s,c.x-3.4),c.x,t); g=g*g*(1.6-0.6*g);
	vec3 h=off*(1.0-g); float a=(1.0-g)*g*(5.0+3.0*s)+rise*0.4; h=h*cos(a)+cross(up,h)*sin(a)+up*dot(up,h)*(1.0-cos(a)); // 渦を巻いて寄っていく
	return vec4(to+h+up*(rise*(1.5+7.0*s)*(1.0-g))+sway*rise*(1.0-g),smoothstep(rise0,rise0+0.5,t)*(1.0-smoothstep(c.x-0.12,c.x,t)));
}
