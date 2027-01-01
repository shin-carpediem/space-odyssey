// パムッカレの丘の中 (world/pamukkale.gd) の明かり。外の光も霞も届かず、頼りはここに並べた灯りと、入口からの空の明るさだけ。座標は遺産の節で、x が東、y が上
// 岩の面には、影ごと焼き付けてある (world/pamukkale.py が、この並びをそのまま読む)。歯車、管、建物は、同じ並びを描く時に足す
global uniform mat4 works_to; // 世界から節へ (works.gd)。外では 0 で、中の面を畳む
const int LAMPS=12;
const vec4 LAMP[12]={vec4(34.0,3.6,-30.0,16.0),vec4(-4.0,3.6,-26.4,9.0),vec4(-33.0,2.6,-1.0,14.0),vec4(-3.0,15.0,4.0,150.0),vec4(34.0,0.5,7.0,46.0),vec4(34.5,0.5,20.5,36.0),vec4(25.0,-6.0,14.3,190.0),vec4(8.0,-16.5,38.0,60.0),vec4(12.0,-16.5,-9.0,55.0),vec4(-8.0,-16.5,-45.0,60.0),vec4(4.0,-5.0,-40.0,24.0),vec4(8.0,-16.6,-21.0,8.0)}; // 場所と強さ
const vec3 GLOW[12]={vec3(0.75,0.85,0.88),vec3(1.0,0.62,0.30),vec3(1.0,0.60,0.28),vec3(0.70,0.84,1.0),vec3(1.0,0.60,0.27),vec3(1.0,0.64,0.32),vec3(1.0,0.72,0.42),vec3(1.0,0.46,0.17),vec3(1.0,0.46,0.17),vec3(1.0,0.50,0.20),vec3(0.72,0.86,1.0),vec3(1.0,0.60,0.30)}; // 色
const int SUN=6; // 大歯車の後ろの灯り。歯車の影が壁を回るので、これだけは分けて焼き付ける
const vec3 WHEEL=vec3(14.0,-1.0,14.0); // 大歯車の中心。軸は x
float lamp_at(vec3 q,vec3 n,int i){ vec3 l=LAMP[i].xyz-q; float d2=dot(l,l); return LAMP[i].w/(d2+6.0)*(max(dot(n,l)/sqrt(d2+0.01),0.0)*0.85+0.15); }
vec3 works_light(vec3 q,vec3 n){ vec3 e=vec3(0.030,0.026,0.024); for(int i=0;i<LAMPS;i++) e+=GLOW[i]*lamp_at(q,n,i); return e; }
// 街の道ばたの灯り (works.gd の LANES と同じ場所)。道の石畳と、家の壁を照らす
const vec3 LANE[6]={vec3(25.7,-11.3,7.6),vec3(25.8,-11.3,14.4),vec3(35.6,-5.3,-0.4),vec3(35.7,-5.3,6.8),vec3(35.8,-5.3,14.0),vec3(35.8,-5.3,20.6)};
vec3 works_street(vec3 q,vec3 n){ float e=0.0; for(int i=0;i<6;i++){ vec3 l=LANE[i]-q; float d2=dot(l,l); e+=7.5/(d2+1.2)*smoothstep(80.0,20.0,d2)*(max(dot(n,l)/sqrt(d2+0.01),0.0)*0.85+0.15); } return vec3(1.0,0.60,0.27)*e; }
// 磨いた金物に映る、まわりの明るさ。灯りのある向きほど明るい
vec3 works_mirror(vec3 q,vec3 r,float blur){ vec3 e=mix(vec3(0.05,0.035,0.025),vec3(0.16,0.17,0.18),smoothstep(-0.3,0.9,r.y)); for(int i=0;i<LAMPS;i++){ vec3 l=LAMP[i].xyz-q; float d2=dot(l,l), s=dot(r,l)/sqrt(d2+0.01); if(s>0.5) e+=GLOW[i]*LAMP[i].w/(d2+30.0)*(pow(s,mix(90.0,7.0,blur))*mix(9.0,1.6,blur)); } return e; }
// 上の二つを、一度に数える。sharp: 磨かれ方の、照り返しの鋭さ
void works_shine(vec3 q,vec3 n,vec3 r,float blur,out vec3 light,out vec3 mirror){ float sharp=mix(90.0,7.0,blur), top=mix(9.0,1.6,blur); light=vec3(0.030,0.026,0.024); mirror=mix(vec3(0.05,0.035,0.025),vec3(0.16,0.17,0.18),smoothstep(-0.3,0.9,r.y));
	for(int i=0;i<LAMPS;i++){ vec3 l=LAMP[i].xyz-q; float d2=dot(l,l), k=inversesqrt(d2+0.01), s=dot(r,l)*k; vec3 c=GLOW[i]*LAMP[i].w; light+=c*((max(dot(n,l)*k,0.0)*0.85+0.15)/(d2+6.0)); if(s>0.5) mirror+=c*(pow(s,sharp)*top/(d2+30.0)); } }
