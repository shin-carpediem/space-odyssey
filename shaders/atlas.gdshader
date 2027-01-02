shader_type canvas_item;
// 世界地図 (ui/atlas.gd) の絵。地面の記録 (高さ、寒さと湿り、巨体の跡) だけから、開くたびに一枚描く。暗い岩の板に、大陸が浮き彫りになる
uniform sampler2D tall: filter_linear; // 海面からの高さ (m)。裏側の一点までを入れた、丸い絵
uniform sampler2D trod: repeat_enable,filter_linear; uniform sampler2D ground: repeat_enable,filter_linear_mipmap; // 地面 (terrain.gdshader) と同じ表
uniform float size; // 高さの絵の一辺の画素
uniform float far=1.0; // そのうち、地図に出す所
uniform vec2 res; uniform vec2 mid; uniform vec2 half_; // 画面の大きさと、地図のまん中、半分の幅
uniform vec3 hub; uniform vec3 nord; uniform vec3 east; // 渦の中心、そこから見た北と東
const float R=2500.0; // Whorl と同じ数 (ui/atlas.gd が north, pitch, turns を渡す)
uniform float north; uniform float pitch; uniform float turns;
float n2(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f); vec4 a=fract(sin(vec4(dot(i,vec2(127.1,311.7)),dot(i+vec2(1.0,0.0),vec2(127.1,311.7)),dot(i+vec2(0.0,1.0),vec2(127.1,311.7)),dot(i+vec2(1.0,1.0),vec2(127.1,311.7))))*43758.5453); return mix(mix(a.x,a.y,f.x),mix(a.z,a.w,f.x),f.y); }
float fbm(vec2 p){ float s=0.0,a=0.5; for(int i=0;i<5;i++){ s+=a*n2(p); p=mat2(vec2(1.6,1.2),vec2(-1.2,1.6))*p+7.3; a*=0.5; } return s; }
float at4(vec2 p){ return texture(tall,p/size).r; }
float bs(vec2 uv){ vec2 p=uv*size-0.5, i=floor(p), f=p-i, a=f*f, b=a*f, w0=(1.0-3.0*f+3.0*a-b)/6.0, w1=(4.0-6.0*a+3.0*b)/6.0, w3=b/6.0, w2=1.0-w0-w1-w3, l=w0+w1, r=w2+w3, lo=i-0.5+w1/l, hi=i+1.5+w3/r;
	return l.y*(l.x*at4(lo)+r.x*at4(vec2(hi.x,lo.y)))+r.y*(l.x*at4(vec2(lo.x,hi.y))+r.x*at4(hi)); }
float high(vec2 m){ return dot(m,m)>0.99?-26.0:bs(m*0.5+0.5); }
vec2 hash2(vec2 p){ return fract(sin(vec2(dot(p,vec2(127.1,311.7)),dot(p,vec2(269.5,183.3))))*43758.5453); }
// ひび: 割れ目までの隔たり と 石の番号
vec2 cells(vec2 p){ vec2 i=floor(p), f=fract(p), mr=vec2(0.0), mg=vec2(0.0); float md=9.0; 
	for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){ vec2 g=vec2(float(x),float(y)), r=g+hash2(i+g)-f; float d=dot(r,r); if(d<md){ md=d; mr=r; mg=g; } }
	float e=9.0; for(int y=-2;y<=2;y++) for(int x=-2;x<=2;x++){ vec2 g=mg+vec2(float(x),float(y)), r=g+hash2(i+g)-f; if(dot(mr-r,mr-r)>1e-4) e=min(e,dot(0.5*(mr+r),normalize(r-mr))); }
	return vec2(e,hash2(i+mg).x); }
// 内海か。いちばん外の腕より中
float inner(vec2 m){ float r=length(m)*PI*R, a=fract(atan(m.x,-m.y)/(2.0*PI)+north), t=a+2.0; if(t>turns) t-=1.0; return smoothstep(pitch*t+300.0,pitch*t-500.0,r); }
vec3 up(vec2 m){ float r=length(m), th=r*PI; vec2 w=r>0.0?m/r:vec2(0.0); return hub*cos(th)+(nord*(-w.y)+east*w.x)*sin(th); }
vec2 ll(vec3 d){ return vec2(atan(-d.z,d.x)/(2.0*PI)+0.5,0.5-asin(clamp(d.y,-1.0,1.0))/PI); }
// 北の口: いちばん外の内海は、腕の先へ向けて、彫りも光も細く消える
float ebb(vec2 m){ float r=length(m)*PI*R, t=fract(atan(m.x,-m.y)/(2.0*PI)+north)+2.0; if(t>turns) return 1.0; return mix(1.0,smoothstep(0.0,0.11,turns-t),smoothstep(pitch*(t-1.0)-300.0,pitch*(t-1.0)+200.0,r)); }
// 巨体の跡。中心の黒い所は、輪の形が見えないように、別に沈める
float step_(vec2 m){ return texture(trod,ll(up(m))).r*smoothstep(1000.0,2000.0,length(m)*PI*R); }
// 石の面の高さ。h は地面の高さ、in_ は内海の中か
float face(vec2 m,float h,float in_){ float land=smoothstep(-5.0,4.0,h);
	return land*(0.016+pow(max(h,0.0)/393.0,0.8)*0.135-0.020*smoothstep(0.2,0.75,step_(m)))-smoothstep(-4.0,-22.0,h)*in_*0.024; }
vec3 stone(vec2 uv){ vec2 m=(uv-mid)/half_*far; float h=high(m), r=length(m)*PI*R; 
	float in_=inner(m)*ebb(m), px=far/half_.x; vec2 e=vec2(0.0035,0.0); vec4 hs=vec4(high(m+e.xy),high(m-e.xy),high(m+e.yx),high(m-e.yx));
	vec2 g=vec2(face(m+e.xy,hs.x,in_)-face(m-e.xy,hs.y,in_),face(m+e.yx,hs.z,in_)-face(m-e.yx,hs.w,in_))/(2.0*e.x);
	float coast=h/max(length(hs.xz-hs.yw)/(2.0*e.x)*px,0.01); // 岸からの隔たり (画面の点)。陸が正
	// 岩の肌
	vec2 q=m*2.3; q+=0.12*vec2(fbm(m*5.0),fbm(m*5.0+9.0)); 
	float t1=texture(ground,m*1.9).b, t2=texture(ground,m*6.1+0.3).b; 
	float s=0.0015, b0=fbm(m*9.0), bx=fbm((m+vec2(s,0.0))*9.0)-b0, by=fbm((m+vec2(0.0,s))*9.0)-b0;
	float tx=texture(ground,(m+vec2(s,0.0))*1.9).b-t1, ty=texture(ground,(m+vec2(0.0,s))*1.9).b-t1;
	vec2 bump=vec2(bx,by)/s*0.030+vec2(tx,ty)/s*0.006;
	vec3 n=normalize(vec3(-(g*1.0+bump)*1.25,1.0)), L=normalize(vec3(-0.72,-0.60,0.42));
	float lit=max(dot(n,L),0.0), flat_=L.z; float shade=lit/flat_;
	float land=smoothstep(-5.0,5.0,h), tread=step_(m)*land;
	vec3 stone=mix(vec3(0.060,0.066,0.085),vec3(0.108,0.088,0.073),land*0.72+0.28*smoothstep(0.45,0.7,fbm(m*3.0)));
	stone*=0.70+0.60*mix(t1,t2,0.4);
	vec3 c=stone*(vec3(0.30,0.36,0.50)*0.9+vec3(1.25,1.02,0.78)*pow(shade,1.8)*0.80);
	// 巨大なものの跡: 浅く沈んだ、暗いくぼみ
	c*=1.0-0.72*smoothstep(0.15,0.7,tread);
	// 内海: 深く彫られた溝。底に、かすかな光
	float deep=smoothstep(-3.0,-20.0,h)*in_; c*=1.0-0.86*deep;
	float core=smoothstep(-20.5,-24.5,h)*in_, wob=fbm(m*16.0), vein=smoothstep(0.30,0.72,wob+core*0.35-0.15);
	vec3 glow=mix(vec3(0.75,0.36,0.13),vec3(1.5,1.15,0.72),vein*core)*core*(0.12+1.1*vein*vein)*smoothstep(0.0,0.16,length(m))+vec3(0.60,0.34,0.15)*smoothstep(-8.0,-24.0,h)*in_*0.10;
	// 中心へ集まるひび
	float a=atan(m.y,m.x), near=smoothstep(3600.0,1100.0,r); vec2 cr=vec2(a*3.2+0.35*fbm(m*6.0),log(r+200.0)*1.5)+0.5*fbm(m*7.0);
	vec2 v=cells(cr*1.55); float w=0.030+0.05*near; float crack=(1.0-smoothstep(w*0.35,w,v.x))*near*land; c*=1.0-0.88*crack;
	vec2 v2=cells(q*1.35); c*=1.0-0.40*(1.0-smoothstep(0.0,0.016,v2.x))*(1.0-near)*smoothstep(0.42,0.6,fbm(m*2.2+4.0));
	// 中心: 黒く沈む
	float pit=smoothstep(1750.0,520.0,r+900.0*(fbm(m*9.0)-0.5)); c=mix(c,vec3(0.004,0.004,0.006),pit);
	vec2 sc=(uv-0.5*res)/res.y; c*=1.0-0.45*smoothstep(0.45,1.0,length(sc*vec2(0.8,1.0)));
	// 海は一段低く暗い。岸の縁だけ、細く光る
	c*=mix(0.20,0.62,land); c*=1.0-0.55*smoothstep(-26.0,0.0,coast)*(1.0-land)*(1.0-in_); c+=vec3(0.30,0.255,0.195)*smoothstep(-0.9,0.2,coast)*smoothstep(2.4,0.9,coast)*(1.0-0.6*in_)*(1.0-pit)+glow*0.42*(1.0-pit);
	c=c/(1.0+c*0.6); return pow(c,vec3(1.0/2.2)); }
void fragment(){ COLOR=vec4(stone(UV*res),1.0); }
