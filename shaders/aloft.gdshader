shader_type spatial;
render_mode unshaded,fog_disabled,shadows_disabled;
#include "aloft_sky.gdshaderinc"
// 浮いた街の別世界の、透けない物。kind: 0 石 / 1 街の白い殻 / 2 昇る穴と裂け目の中 / 3 空 / 4 群れ / 5 昇る石
uniform int kind=0; uniform float top=96.0; uniform sampler2D ground:repeat_enable,filter_linear_mipmap;
uniform bool many=false; // 束ねて描く。INSTANCE_CUSTOM: 石は [揺れの初め, 揺れの幅, 速さ, 大きさ]、群れは [回る輪の半径, 速さ, 初め, 大きさ]
uniform vec4 band; uniform vec4 ring; // 怪物の攻めが届く床 (life/lacquer.gd)。輪: ring=[内, 外, 満ちた割合, 濃さ] / 光の帯がなでる所: band=[向き x, z, 半幅, 長さ], ring=[帯の位置, 進む側 ±1, 満ちた割合 (1 を超えた分は光の濃さ), 濃さ]
uniform float high=96.0; // 昇る石の、いまの高さ
varying vec3 p; varying vec3 n; varying vec4 col; varying vec2 uv; varying vec3 w; varying vec3 eye;
void vertex(){
	eye=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.0)).xyz;
	p=VERTEX; col=COLOR; uv=UV; vec3 nn=NORMAL;
	if(many&&kind==0){ VERTEX.y+=sin(TIME*INSTANCE_CUSTOM.z+INSTANCE_CUSTOM.x)*INSTANCE_CUSTOM.y; p*=INSTANCE_CUSTOM.w; }
	if(many&&kind==4){ float a=INSTANCE_CUSTOM.z+TIME*INSTANCE_CUSTOM.y, s=sign(INSTANCE_CUSTOM.y); float beat=sin(TIME*2.2+INSTANCE_CUSTOM.z*9.0-VERTEX.z*1.4); vec3 f=vec3(-sin(a),0.0,cos(a))*s, x=vec3(f.z,0.0,-f.x); vec3 q=VERTEX*INSTANCE_CUSTOM.w; q.y+=beat*abs(q.x)*0.55; q.x*=1.0-0.18*abs(beat);
		VERTEX=vec3(cos(a),0.0,sin(a))*INSTANCE_CUSTOM.x+vec3(0.0,sin(a*3.0+INSTANCE_CUSTOM.z)*min(INSTANCE_CUSTOM.x*0.05,2.5),0.0)+x*q.x+vec3(0.0,q.y,0.0)+f*q.z; nn=x*NORMAL.x+vec3(0.0,NORMAL.y,0.0)+f*NORMAL.z; p=q; NORMAL=nn; }
	n=turn*mat3(MODEL_MATRIX)*nn; w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
// 裂け目の底にたまった霧。底に近い所を見通す長さだけ濃くなる。q, e: 見ている所と目 (穴の座標)
vec3 mist(vec3 c,vec3 q,vec3 e){
	vec3 d=e-q; float far=length(d), a=dot(d.xz,d.xz), b=dot(q.xz,d.xz), k=clamp((-b+sqrt(max(b*b-a*(dot(q.xz,q.xz)-170.0),0.0)))/max(a,1e-4),0.0,1.0); // 石柱の外には、たまらない
	float y=max(q.y,0.0)/2.3, z=max(q.y+d.y*k,0.0)/2.3, dy=z-y, thick=abs(dy)<0.01?exp(-y):(exp(-y)-exp(-z))/dy, curl=texture(tile,q.xz*0.03+vec2(TIME*0.006,0.0)).b+texture(tile,vec2(q.x+q.z,q.y*2.0)*0.05-vec2(TIME*0.009,0.0)).b;
	return mix(c,vec3(0.24,0.265,0.28),1.0-exp(-thick*far*k*0.12*curl));
}
void fragment(){
	float dist=length(VERTEX), px=max(length(fwidth(p))*0.6,0.0008); vec3 v=turn*normalize(w-CAMERA_POSITION_WORLD), flat_=turn*normalize(cross(dFdx(w),dFdy(w))); if(dot(flat_,v)>0.0) flat_=-flat_; vec3 N=normalize(n); if(dot(N,v)>0.0) N=-N; vec3 c;
	if(kind==3) c=heaven(v,1.0);
	else if(kind==0||kind==5){
		N=normalize(mix(N,flat_,0.45));
		if(abs(N.y)>0.8&&n.y>0.0){ // 上の面
			c=slab(p.xz,px); float f=0.04+0.5*pow(1.0-max(dot(N,-v),0.0),4.0); vec2 rough=texture(tile,p.xz*0.05).ba-0.5; c=mix(c,heaven(reflect(v,normalize(N+vec3(rough.x,0.0,rough.y)*0.12)),0.6),f*0.75);
			if(kind==5){ float r=length(p.xz); c=mix(c,vec3(0.94,0.95,0.97),line(abs(r-4.55),0.10,px)); c*=1.0-0.55*line(abs(r-5.15),0.08,px); c=mix(c,c*0.72,line(abs(r-3.1),0.05,px)); } // 乗る場所の、彫られた輪
			if(ring.w>0.0){
				if(band.w>0.0){
					float al=dot(p.xz,band.xy), q=dot(p.xz,vec2(band.y,-band.x))*ring.y, e=max(abs(q)-band.z,max(al-band.w,3.0-al)), in_=smoothstep(0.1,-0.1,e), ahead=max(smoothstep(-0.1,0.1,q-ring.x),step(ring.z,1.0)), lit=clamp(ring.z-1.0,0.0,1.0);
					c=mix(c,c*vec3(0.62,0.22,0.16),in_*ahead*(0.45+0.35*min(ring.z,1.0))*ring.w); c=mix(c,vec3(1.0,0.20,0.05),line(abs(e),0.16,px)*max(ahead,0.25)*ring.w);
					float off=abs(mod(al,7.0)-3.5), tip=q+0.9*off-TIME*2.4; c=mix(c,vec3(1.0,0.34,0.12),in_*ahead*line(abs(fract(tip/5.3)-0.5)*5.3,0.24,px)*smoothstep(2.3,2.2,off)*0.85*ring.w); // 進む側を向いて流れる、山形の印
					float near_=abs(q-ring.x), on=smoothstep(0.1,-0.1,max(al-band.w,3.0-al)); c=mix(c,vec3(1.0,0.24,0.07),on*line(near_,0.45,px)*(0.55+0.45*sin(TIME*7.0))*(1.0-lit)*ring.w); // 始まりの縁。動きだす前は、ここが明滅する
					c=mix(c,vec3(1.0,0.22,0.05),on*lit*smoothstep(3.2,1.2,near_)*0.55); c=mix(c,vec3(1.35,0.46,0.22),on*lit*smoothstep(1.5,1.1,near_));
				}else{ float r=length(p.xz), e=max(r-ring.y,ring.x-r), full=smoothstep(0.0,-0.3,r-mix(ring.x,ring.y,min(ring.z,1.0)));
					c=mix(c,c*vec3(0.62,0.22,0.16),smoothstep(0.1,-0.1,e)*(0.45+0.45*full)*ring.w); c=mix(c,vec3(1.0,0.20,0.05),line(abs(e),0.16,px)*ring.w); }
			}
		} else { // 割れた横の面: 水平の層と縦の割れ目
			float k=smoothstep(0.35,0.65,abs(n.x)/(abs(n.x)+abs(n.z)+0.001)), lay=p.y*0.13+0.03*texture(tile,p.xz*0.006).b; // 向きの変わり目で、模様をつなぐ
			vec4 b=mix(texture(tile,vec2(p.x*0.004+0.4,lay)),texture(tile,vec2(p.z*0.004+0.4,lay)),k); float g=mix(texture(ground,p.xy*0.11).b,texture(ground,p.zy*0.11).b,k), h=mix(texture(ground,p.xy*0.031).b,texture(ground,p.zy*0.031).b,k);
			c=mix(vec3(0.50,0.50,0.53),vec3(0.82,0.80,0.77),0.25+0.5*b.b)*(0.62+0.42*g+0.28*h); c*=1.0-0.18*smoothstep(0.50,0.64,b.a)*smoothstep(0.4,0.05,px);
			c*=glowing(N)*(0.55+0.45*col.g); }
		if(kind==5&&high<top){ vec3 up=vec3(0.0,high,0.0); c*=mix(0.34,1.0,high/top); c=mist(c,p+up,eye+up); } // 穴の中では、石も暗い
		else c=haze(c,v,dist);
	}else if(kind==1){ // 継ぎ目の見える白い殻。大きな面に、空が淡く映る。ところどころに、光の割れ目
		vec2 pl=vec2(uv.x,p.y/7.0); pl.x+=0.37*floor(pl.y); vec2 g=(0.5-abs(fract(pl)-0.5)); float tone=hash13(vec3(floor(pl),col.b*9.0)), seam=max(line(g.y*7.0,0.030,px)*step(abs(N.y),0.97),line(g.x*6.0,0.030,px)); // 寝た面は、高さが線に合うと、丸ごと線の中に入る
		c=vec3(0.84,0.85,0.87)*(0.92+0.10*tone)*glowing(N)*(1.0-0.42*seam); vec3 r=reflect(v,normalize(N+(vec3(tone,fract(tone*17.0),fract(tone*31.0))-0.5)*0.035)); c=mix(c,heaven(r,1.0),(0.16+0.70*pow(1.0-max(dot(N,-v),0.0),3.0))*(1.0-seam));
		float s=fract(uv.x*2.0)-0.5, row=p.y/17.0+hash13(vec3(floor(uv.x*2.0),col.b*7.0,2.0)), on=step(0.66,hash13(vec3(floor(uv.x*2.0),floor(row),col.b*5.0))); c=mix(c,vec3(0.45,0.90,1.10),step(abs(n.y),0.5)*on*line(abs(s)*3.0,0.09,px)*smoothstep(0.10,0.13,fract(row))*smoothstep(0.78,0.75,fract(row)));
		c*=mix(0.66,1.0,max(smoothstep(0.0,7.0,p.y),step(0.5,abs(n.y)))); c=haze(c,v,dist);
	}else if(kind==4){ c=mix(vec3(0.86,0.90,0.95)*glowing(N),heaven(reflect(v,N),0.0),0.35); c=mix(c,vec3(0.50,0.92,1.10),smoothstep(0.55,0.95,col.r)); c=haze(c,v,dist); }
	else{ // 昇る穴。下は茶色く暗い岩、昇るほど白くなめらか。上の口の光だけが照らす
		float u=clamp(p.y/top,0.0,1.0), white=smoothstep(0.22,0.80,u), r=length(p.xz); N=normalize(mix(N,flat_,0.6*(1.0-white)));
		float lay=p.y*0.05+0.02*texture(tile,uv*0.01).b; vec4 l=texture(tile,vec2(uv.x*0.003,lay)), s=texture(tile,vec2(uv.x*0.008+0.3,lay*3.1)), soft=texture(tile,uv*0.045); float rock=texture(ground,uv*vec2(0.33,0.41)).b, grain=0.70+0.36*rock+0.30*(soft.a-0.5), layer=l.b*0.6+s.b*0.4;
		vec3 brown=mix(vec3(0.24,0.165,0.11),vec3(0.46,0.34,0.235),layer)*grain, pale=mix(vec3(0.66,0.69,0.73),vec3(0.86,0.87,0.88),layer)*(0.96+0.10*soft.b); c=mix(brown,pale,white); c*=1.0-0.22*smoothstep(0.52,0.62,s.a)*(1.0-white*0.7); // 水平の層と、細い筋
		vec3 in_=vec3(-p.x,0.0,-p.z)/max(r,0.01); c*=mix(0.50,1.0,u)*(0.62+0.42*max(N.y,0.0)+0.22*dot(N,normalize(vec3(0.5,0.4,0.3))))*mix(vec3(0.80,0.92,1.12),vec3(1.0),u);
		c*=1.0+2.2*(1.0-white)*exp(-abs(p.y-eye.y)/7.0)*smoothstep(11.0,7.0,length(eye.xz)); // 目の慣れ。昇る人のまわりは、暗い所でも岩が見える
		if(r<6.4&&p.y<1.0) c*=1.5; // 床の真ん中には、上からの光が届く
		c*=1.0+0.9*smoothstep(8.0,14.0,r); // 裂け目の口では、外の明るさに合わせる
		c=mist(c,p,eye);
		if(p.y>top-0.05) c=vec3(0.80,0.88,0.97); c=mix(c,vec3(0.80,0.88,0.97),pow(u,7.0)*0.6);
	}
	ALBEDO=c;
}
