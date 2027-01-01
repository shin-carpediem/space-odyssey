// 折り板 (life/sheet.gd) の形。姿 (sheet.gdshader) と床の影 (sheet_shade.gdshader) が、同じ折り方をする
global uniform float game_time;
uniform mat4 root; uniform vec2 size=vec2(4.0,9.0); uniform vec3 folds[5]; // 縁の置き方、幅と長さ、折り目 (縁からの距離、傾き、角)
uniform float worn=0.0; uniform float jolt=0.0; // 傷の段、技が当たった震え
varying vec2 s; varying vec3 q;
vec3 turn(vec3 v,vec3 a,float r){ return v*cos(r)+cross(a,v)*sin(r)+a*dot(a,v)*(1.0-cos(r)); }
vec3 fold(vec3 v,vec2 at,float point){ for(int i=4;i>=0;i--){ vec3 f=folds[i]; if(at.y>f.x+f.y*at.x){ vec3 o=vec3(0.0,f.x,0.0)*point; v=o+turn(v-o,normalize(vec3(1.0,f.y,0.0)),f.z); } } return v; }
// 傷のしわ: 角ばった、浅いでこぼこ
float dent(vec2 u){ float a=0.0; for(int i=0;i<6;i++){ float k=float(i); vec2 d=vec2(cos(k*2.1+0.4),sin(k*2.1+0.4)); float on=step(k+0.5,worn*2.0+jolt); a+=on*abs(fract(dot(u,d)*(0.16+0.05*k)+0.37*k)-0.5); } return a*0.34; }
void vertex(){ s=vec2(VERTEX.x*size.x,(VERTEX.y+0.5)*size.y); q=(root*vec4(fold(vec3(s,dent(s)*min(size.y*0.15,1.0)+jolt*0.06*sin(s.y*5.0+game_time*60.0)),s,1.0),1.0)).xyz; VERTEX=q;
#ifdef SHADE
	VERTEX=vec3(q.x+(q.y+20.0)*0.12,-19.97,q.z+(q.y+20.0)*0.08);
#endif
}
