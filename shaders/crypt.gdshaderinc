// 石室の中の明かり。外の光と霞は届かず、頼りは入口からの空の明るさ、壁の光の筋、奥の石柱の筋、番人の芯だけ。床も壁も番人も、同じ明かりで照らす
// 位置と向きは、すべて石室の座標 (中心が原点、+Z が入口)
global uniform vec3 air_sun; global uniform vec3 sky_up; global uniform float wetness; global uniform vec3 sky_col; global uniform float earthly;
global uniform mat4 crypt_to; global uniform vec4 crypt_core; global uniform vec3 crypt_col; global uniform float crypt_lines; // いちばん近い石室の座標へ / 番人の芯の位置と明るさ / その色 / 光の筋の明るさ (Crypt.tell)
const vec3 COLD=vec3(0.20,0.42,0.62); const float APO=35.8; const float FLOOR=1.53;
// 石室の中か。外の物も同じシェーダーで描く、土くれや岩のため
bool in_crypt(vec3 q){ return length(q.xz)<36.2&&q.y>-1.0&&q.y<27.0; }
// 外から見ると、暗がりに慣れない目には何も見えない。入口をくぐるころ、慣れてくる
float used_to(vec3 cam){ return (1.0-smoothstep(37.0,50.0,length(cam.xz)))*step(cam.y,30.0); }
// 入口から差す空の明るさ。地球のほかでは、その星の空の色と、日の当たる地面の照り返し (空気のない星では、これだけが頼り)
vec3 sky_in(){ float e=dot(air_sun,sky_up); if(earthly<0.5) return pow(sky_col,vec3(2.2))*1.3+vec3(0.20,0.19,0.18)*smoothstep(-0.05,0.35,e); return mix(vec3(0.022,0.033,0.056),mix(vec3(0.50,0.33,0.22),vec3(0.33,0.42,0.52),smoothstep(0.0,0.35,e)),smoothstep(-0.14,0.25,e))*(1.0-0.55*wetness); }
// いちばん近い光の筋の、足もとの位置 (36度おき。入口にはない)
vec2 slit_at(vec2 q){ float i=floor(atan(q.x,q.y)/0.6283185+0.5); if(abs(i)<0.5) i=q.x<0.0?-1.0:1.0; return vec2(sin(i*0.6283185),cos(i*0.6283185))*APO; }
float glow_from(vec3 q,vec3 nn,vec2 s,float lo,float hi){
	float r=length(s-q.xz); vec3 l=vec3(s.x-q.x,clamp(q.y+r*0.7*nn.y,lo,hi)-q.y,s.y-q.z); float d=length(l);
	return (max(dot(nn,l/max(d,0.01)),0.0)*0.85+0.15)/(d+0.35); }
vec3 crypt_light(vec3 q,vec3 nn){
	vec3 e=vec3(0.0065,0.0085,0.012); // 筋の光が回り込んだ、底の暗さ
	e+=COLD*crypt_lines*(glow_from(q,nn,slit_at(q.xz),0.0,12.0)*0.95+glow_from(q,nn,vec2(0.0,-23.2),3.0,19.0)*1.1);
	vec3 g=vec3(clamp(q.x,-4.5,4.5),clamp(q.y+2.0,3.0,12.0),36.6)-q; float d2=dot(g,g); vec3 l=g/sqrt(d2);
	e+=sky_in()*60.0*max(dot(nn,l)*0.9+0.1,0.0)*max(l.z,0.0)/(3.14*d2+60.0);
	vec3 c=crypt_core.xyz-q; float cd=dot(c,c); e+=crypt_col*crypt_core.w*(max(dot(nn,c/sqrt(cd+0.01)),0.0)*0.85+0.15)*14.0/(cd+14.0);
	return e; }
