shader_type spatial;
render_mode unshaded,depth_draw_always,cull_disabled,fog_disabled,shadows_disabled;
#include "noise.gdshaderinc"
#include "screen.gdshaderinc"
#include "crypt.gdshaderinc"
// 閉じた場所だけで使える技 (magic/close.gd) の、石と氷。どれも束ねて描き、動きは now (唱えてからの秒) だけで決まるので、毎コマ並べ直さない
// kind 0 敷石: 値=(跳ねる時刻, 高さ, 二度目の時刻, 高さ) 色=(種, 進む向き, 二度目の向き, -)  1 かけら: 値=(速さ xyz, 飛ぶ時刻) 色=(種, 床までの高さ, 消えるまでの秒, 氷か)
//      5 砂: ひと続きの面の一区切り。値=(四隅の床の高さ)
//      2 氷の柱: 値=(伸びる時刻, 伸びきるまでの秒, 砕ける時刻, -) 色=(種, -, -, 氷か)  3 刃: 置いたまま  4 水の粒: 値=(手もとから見た始まりの所 xyz, 動きだす時刻)
uniform int kind=0; uniform float now=0.0; uniform vec3 ahead=vec3(0.0,0.0,1.0);
uniform vec3 base; uniform vec3 cut; uniform vec3 high; uniform vec3 low; uniform vec3 key; uniform float glint=0.0; uniform bool hall=false; uniform float spring=0.42; uniform bool loose=false; uniform vec3 line=vec3(0.0); uniform float borrow=0.0; uniform bool square=true; // stuff.gd
uniform sampler2D view:hint_screen_texture,filter_linear,repeat_disable; // 技の物を描く前の画面。持ち上がった床に、元あった所の床の見た目をそのまま貼る
uniform vec3 home=vec3(0.0); uniform vec2 tile=vec2(2.0,1.6); // 刃のはがれた所 / 敷石の大きさ
uniform vec2 from=vec2(0.0); uniform vec2 focus=vec2(0.0); uniform vec4 run=vec4(0.0); uniform float wall[48]; // 砂: 打った所、重なる所、[打った時刻, 重なる時刻, 立ち上がる高さ, 速さ]
const float G=26.0;
uniform mat4 into; // 世界から、上が +y の座標へ (石室なら、石室の座標)
varying vec3 w; varying vec3 mid; varying vec3 o; varying vec4 tag; varying float part; varying vec2 lay; varying vec3 rest; varying float rim; // lay: 敷石がいま浮いているか、跳ねてからの秒。 part: 敷石の 0 表 1 割れ口 2 下の暗がり
vec3 spin(vec3 v,vec3 a,float r){ float c=cos(r),s=sin(r); return v*c+cross(a,v)*s+a*dot(a,v)*(1.0-c); }
// 跳ねて落ち、小さくもう一度はずむ。戻り値 [高さ, 傾き]
vec2 hop(float t,float a){ if(a<=0.0||t<=0.0) return vec2(0.0); float d=sqrt(8.0*a/G); if(t<d){ float x=t/d; return vec2(a*4.0*x*(1.0-x),sin(x*3.14159)); } t-=d; float b=a*spring*spring*0.8, e=sqrt(8.0*b/G); if(t<e){ float x=t/e; return vec2(b*4.0*x*(1.0-x),-0.25*sin(x*3.14159)); } return vec2(0.0); }
// 砂の高さ。輪になって進む一本の畝 (前は急で、後ろは長い)、壁から返って縮む畝、重なって一つに立ち上がる砂、通った後の風紋。どこも床の座標だけで決まるので、継ぎ目がない
float dune(vec2 p){
	float way=fract(atan(p.x-from.x,p.y-from.y)/6.28318)*48.0; int i0=int(way)%48; float edge=smoothstep(0.4,3.4,mix(wall[i0],wall[(i0+1)%48],fract(way))-length(p-from)); // 壁ぎわへ、なだらかに消える
	float d=length(p-from), e=length(p-focus), t1=run.x+d/run.w, t2=run.y-e/run.w; float wob=(vnoise(vec3(p*0.22,3.0))-0.5)*2.2+(vnoise(vec3(p*0.8,5.0))-0.5)*0.5;
	float f=(now-run.x)*run.w-d+wob, g=(now-t2)*run.w+wob; float a=0.95*smoothstep(1.2,4.5,d)*clamp(1.15-d/46.0,0.45,1.0)*(0.7+0.6*vnoise(vec3(p*0.17,8.0)));
	float h=a*smoothstep(0.0,1.3,f)*exp(-max(f-1.3,0.0)*0.42); h=max(h,(0.55+0.5*exp(-e/6.0))*smoothstep(0.10,0.35,t2-t1)*smoothstep(0.0,1.3,g)*exp(-max(g-1.3,0.0)*0.42));
	float u=clamp((now-run.y+0.14)/1.25,0.0,1.0); vec2 c=(p-focus)/max(e,0.01); float heap=1.0/(1.0+pow(e/(1.75+0.5*vnoise(vec3(c*1.5,2.0))),2.7)); float up=pow(sin(3.14159*pow(u,0.50)),0.9); // 頂は丸く太く、裾は広い
	h=h*(1.0-heap*up)+run.z*heap*up*(1.0+0.16*(vnoise(vec3(c*4.0,e*0.5))-0.5)*smoothstep(0.3,1.6,e));
	float mark=pow(0.5+0.5*sin(d*6.6+wob*5.0+vnoise(vec3(p*1.3,9.0))*3.0),2.0)*0.13*smoothstep(0.30,0.62,vnoise(vec3(p*0.35,12.0))+0.12)*smoothstep(15.0,8.0,d)*smoothstep(3.0,6.5,f)*(1.0-smoothstep(2.2,4.8,now-t1+wob*0.4))*smoothstep(1.5,4.0,d); return (h+mark)*edge; }
// 敷石の角のずれ。角は隣どうしで分け合うので、どこも隙間なく合う、不ぞろいの六角形になる
vec2 nick(vec2 k){ float s=mod(k.x+k.y,2.0)<0.5?0.15:-0.15; return vec2(hash13(vec3(k,1.0))-0.5,hash13(vec3(k,2.0))-0.5)*vec2(0.36,0.50)+vec2(0.0,s); }
void vertex(){
	vec4 q=INSTANCE_CUSTOM; tag=COLOR; float seed=tag.x*97.0; part=0.0; rim=0.0; o=VERTEX; vec3 v=VERTEX; rest=vec3(0.0);
	if(kind==5){ vec2 k=VERTEX.xz+0.5; float y=mix(mix(q.x,q.y,k.x),mix(q.z,q.w,k.x),k.y); vec3 c=(into*vec4(MODEL_MATRIX[3].xyz,1.0)).xyz; lay=c.xz+VERTEX.xz*tile; rest=(MODEL_MATRIX*vec4(VERTEX.x,y,VERTEX.z,1.0)).xyz; float h=dune(lay); v.y=y+(h>0.012?h-0.02:-0.3); }
	if(kind==0&&!square){ // 枠は [x: -0.5 0 0.5, z: ±0.5] の六つの角。まん中の点は z=0
		if(VERTEX.z!=0.0){ float s=abs(VERTEX.z)*2.0; vec2 c=vec2(abs(VERTEX.x)>0.1?sign(VERTEX.x)*0.5:0.0,sign(VERTEX.z)*0.5); float n=floor(tag.w+0.5), col=floor(n/41.0)-20.0, row=mod(n,41.0)-20.0; vec2 id=vec2(2.0*col+1.0-mod(row,2.0)+2.0*c.x,row+0.5+c.y); c=(c+nick(floor(id+0.5)))*s*0.975; v.xz=c; rim=1.0; } o=v; }
	if(kind==0){
		vec2 h1=hop(now-q.x,q.y), h2=hop(now-q.z,q.w); float up=max(h1.x,h2.x); float old=now-q.x; bool plate=VERTEX.y>0.5; rest=(MODEL_MATRIX*vec4(v.x,0.0,v.z,1.0)).xyz; lay=vec2(up>0.03?1.0:0.0,old); float a=(h2.x>h1.x?tag.z:tag.y)*6.28318; vec3 ax=vec3(cos(a),0.0,-sin(a)); float lean=(h2.x>h1.x?h2.y:h1.y)*(0.20+0.16*tag.x);
		if(plate){ part=2.0; v.y=0.05; if(q.y<=0.0||old<0.0||old>5.0) v=vec3(0.0); }
		else if(up<=0.002) v=vec3(0.0);
		else{ part=VERTEX.y>-0.02?0.0:1.0; if(square) v.xz*=0.965+0.03*hash13(VERTEX*7.0+seed); v.y*=0.75+0.5*hash13(vec3(seed)); vec3 m=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz)); v=spin(v*m,ax,lean)/m; v.y+=up/m.y; }
	}else if(kind==1){
		rest=MODEL_MATRIX[3].xyz; float t=now-q.w; float life=tag.z; vec3 h=vec3(hash13(vec3(seed,1.0,2.0)),hash13(vec3(seed,5.0,3.0)),hash13(vec3(seed,8.0,1.0)))*2.0-1.0;
		v*=0.72+0.56*hash13(VERTEX*5.0+seed); v*=tag.w>0.5?vec3(0.55,1.5,0.5):vec3(1.0+0.35*h.x,0.72+0.25*h.y,1.0+0.3*h.z); // 一つずつ違う、厚みのある割れ石
		if(t<0.0||t>life) v=vec3(0.0);
		else{
			float drop=tag.y, vy=q.y, left=t, far=0.0, slow=1.0, y=0.0, turn=0.0; float air=(vy+sqrt(max(vy*vy+2.0*G*drop,0.0)))/G; float hit=sqrt(max(vy*vy+2.0*G*drop,0.0)); y=-drop;
			for(int i=0;i<4;i++){ if(left<air){ y=(i==0?0.0:-drop)+vy*left-0.5*G*left*left; far+=left*slow; turn+=left*slow; break; } left-=air; far+=air*slow; turn+=air*slow; slow*=0.5; hit*=spring; vy=hit; air=2.0*hit/G; }
			v=spin(v,normalize(h+0.01),turn*(6.0+10.0*tag.x)+seed)*(1.0-smoothstep(life-0.5,life,t)); 
			vec3 go=vec3(q.x*far,y,q.z*far); float s=length(MODEL_MATRIX[0].xyz); v+=go/s; }
	}else if(kind==2){
		float k=clamp((now-q.x)/max(q.y,0.01),0.0,1.0); k=1.0-pow(1.0-k,3.0); v.xz*=0.75+0.5*hash13(VERTEX*3.0+seed); v.x+=(hash13(vec3(seed,3.0,1.0))-0.5)*0.5*v.y*v.y; v*=vec3(0.4+0.6*k,k,0.4+0.6*k); if(now<q.x||now>q.z) v=vec3(0.0);
	}else if(kind==4){
		float k=clamp((now-q.w)/0.5,0.0,1.0); float e=k*k*(3.0-2.0*k); v*=smoothstep(0.0,0.25,k)*(k>=1.0?0.0:1.0); float s=length(MODEL_MATRIX[0].xyz); v+=spin(q.xyz,ahead,0.9*log(1.0/(1.03-e)))*(1.0-e)/s; // 対数螺旋で吸い込まれる
	}
	if(kind==4) mid=(MODEL_MATRIX*vec4(v-VERTEX*(length(v)>0.0?1.0:0.0),1.0)).xyz;
	VERTEX=v; w=(MODEL_MATRIX*vec4(v,1.0)).xyz;
}
vec3 lamp(vec3 q,vec3 m){ return hall?crypt_light(q,m)*3.2+vec3(0.014,0.018,0.022):mix(low,high,0.5+0.5*m.y)+key*max(dot(m,normalize(vec3(0.42,0.80,0.43))),0.0); }
// 世界の点 p が写っている所の、いまの画面の色。画面の外なら、縁のすぐ内側で折り返した所の色
vec3 seen(mat4 m,vec3 p,vec2 here){ vec4 c=m*vec4(p,1.0); vec2 u=c.w>0.05?c.xy/c.w*0.5+0.5:here, in_=clamp(u,0.005,0.995), over=abs(u-in_); return texture(view,in_+sign(in_-u)*(0.15-abs(mod(over,0.3)-0.15))).rgb; }
// 砕石の面 [明るさ, 縁の暗がり]
vec2 rubble(vec2 x){ vec2 g=floor(x); float f1=9.0,f2=9.0,s=0.0; for(int i=0;i<9;i++){ vec2 k=g+vec2(float(i%3)-1.0,float(i/3)-1.0); float d=distance(x,k+vec2(hash13(vec3(k,3.0)),hash13(vec3(k,7.0)))); if(d<f1){ f2=f1; f1=d; s=hash13(vec3(k,11.0)); } else if(d<f2) f2=d; } return vec2(0.45+0.75*s,smoothstep(0.0,0.45,f2-f1)); }
void fragment(){
	vec3 N=normalize(cross(dFdx(w),dFdy(w))), v=normalize(w-CAMERA_POSITION_WORLD); if(dot(N,v)>0.0) N=-N; mat3 to=mat3(into); vec3 q=(into*vec4(w,1.0)).xyz, m=normalize(to*N), vv=normalize(to*v); if(kind==4){ N=normalize(w-mid); if(dot(N,v)>0.0) N=-N; m=normalize(to*N); } if(kind==5){ float h=dune(q.xz), e=0.05; if(h<0.03+0.03*vnoise(vec3(q.xz*6.0,1.0))) discard; m=normalize(vec3(h-dune(q.xz+vec2(e,0.0)),e,h-dune(q.xz+vec2(0.0,e)))+vec3(vnoise(q*31.0)-0.5,0.0,vnoise(q*31.0+9.0)-0.5)*0.012); } vec3 L=lamp(q,m), r=reflect(vv,m); float f=pow(1.0-clamp(dot(-vv,m),0.0,1.0),4.0); float seed=tag.x*97.0; vec3 c; mat4 eye=PROJECTION_MATRIX*VIEW_MATRIX; vec3 floor_=borrow>0.0?seen(eye,kind==3?home:rest,SCREEN_UV):vec3(0.0); float keep=0.0; vec3 shown=vec3(0.0); // shown: 画面の色のまま出す分と、その割合 keep
	float fine=vnoise(q*19.0+seed), grit=vnoise(q*57.0), coarse=0.0; vec3 R=vec3(0.0); bool icy=kind==2||(kind==1&&tag.w>0.5); // 重い計算 (細かなむら、映り込み、氷) は、使う物だけで行う
	if(!icy&&kind!=4&&!(kind==0&&part>1.5)) coarse=fbm(o*3.0+seed);
	if(icy||kind>=3) R=lamp(q+r*4.0,r);
	if(icy){ vec3 cool=hall?L:mix(L,vec3(dot(L,vec3(0.34))),0.75), ice=mix(vec3(0.14,0.36,0.50),vec3(0.70,0.90,0.98),smoothstep(0.42,0.72,fbm(o*4.0+vv*0.7+seed)))*(cool*(hall?1.15:0.95)+0.04)+(hall?R:cool)*f*(hall?1.5:0.7)+vec3(0.7,0.85,0.9)*pow(smoothstep(0.55,0.95,vnoise(r*5.0+floor(o*6.0)+seed)),3.0)*(L+0.1)*1.6;
		c=ice*1.3; if(line.r>0.0) c+=vec3(0.20,0.46,0.56)*(0.35+1.3*pow(1.0-clamp(dot(-vv,m),0.0,1.0),2.0)); else if(glint>0.0){ float e=pow(1.0-clamp(dot(-vv,m),0.0,1.0),2.0); vec2 bend=(VIEW_MATRIX*vec4(N,0.0)).xy*0.045; float crack=smoothstep(0.50,0.66,fbm(o*5.0+vv+seed)); // 結晶の部屋の氷は、後ろが曲がって透け、縁が明るい
			shown=texture(view,clamp(SCREEN_UV+bend,0.01,0.99)).rgb*vec3(0.84,1.02,1.06)+vec3(0.05,0.09,0.11)+vec3(0.62,0.86,0.95)*(0.75*e+0.35*crack+0.9*pow(max(dot(m,normalize(vec3(-0.3,0.85,0.4))),0.0),10.0)); keep=glint; } }
	else if(kind==5){ float side=dot(m,normalize(vec3(0.75,0.35,0.55))); float slide=vnoise(vec3(dot(q.xz,normalize(vec2(-(q.z-from.y),q.x-from.x)+0.001))*7.0,length(q.xz-from)*0.8,now*3.0)); c=base*(0.75+0.35*coarse+0.35*grit)*L*(0.60+0.95*smoothstep(-0.25,0.60,side))*(1.0-0.18*slide*smoothstep(0.95,0.7,m.y)); shown=(floor_*0.76+0.012)*(0.62+0.95*smoothstep(-0.25,0.60,side))*(1.0-0.22*slide*smoothstep(0.95,0.7,m.y))*(0.92+0.16*grit); shown=mix(texture(view,SCREEN_UV).rgb,shown,smoothstep(0.03,0.20,dune(q.xz))); keep=borrow; } // 砂の色も、足もとの床から。低い裾は、後ろの床へ溶ける
	else if(kind==4){ c=vec3(0.16,0.27,0.31)*(L+0.05)+R*(0.10+1.5*f)*vec3(0.75,0.95,1.0)+vec3(0.9,1.0,1.0)*smoothstep(0.80,0.93,dot(m,normalize(vec3(-0.3,0.85,0.4))))*(L+0.25); }
	else if(kind==0&&part>1.5){ vec2 e=(0.5-abs(o.xz))*2.5; float near=square?min(e.x,e.y):(1.0-rim)*1.3; float gap=near+(fine-0.5)*0.05; if(lay.x<0.5&&gap>0.07*(1.0-smoothstep(1.5,4.5,lay.y))) discard;
		vec2 at=(hall?q.xz:(into*vec4(w,1.0)).xz)+vv.xz/max(-vv.y,0.25)*0.14; vec2 a=rubble(at*3.1), b=rubble(at*8.3+4.0); float stone=mix(b.x*(0.55+0.45*b.y)*0.75,a.x*(0.45+0.55*a.y),smoothstep(0.66,0.74,a.x)*smoothstep(0.06,0.14,a.y)); float shade=(0.30+0.70*smoothstep(0.0,0.30,near))*(0.80+0.20*fine); // 浅い所に、土と砕石の面がある。縁は、切り口の影で暗い
		c=mix(base*vec3(1.05,0.86,0.62),cut,0.25+0.45*stone)*(0.40+0.75*stone)*shade*L*0.85; shown=texture(view,SCREEN_UV).rgb*(0.40+0.52*stone)*(0.45+0.55*shade); keep=borrow; } // 落ちたあとは、継ぎ目だけが残る
	else{
		float raw=kind==0?smoothstep(0.35,0.65,part):kind==3?0.85:0.75; if(kind==0) raw=max(raw,square?smoothstep(0.46,0.49,max(abs(o.x),abs(o.z))+(fine-0.5)*0.03):smoothstep(0.955,0.985,rim+(fine-0.5)*0.05));
		c=mix(base*(0.55+0.5*coarse+0.5*grit),cut*(0.45+0.9*coarse)*(0.7+0.6*fine),raw)*L;
		if(glint>0.0){ float deep=fbm(o*2.2+vv*1.2+seed), e=pow(smoothstep(0.35,0.9,vnoise(r*3.0+floor(o*2.5)*1.7)),2.0); c=mix(c,cut*(0.25+1.6*deep*deep)*(L+0.12)+cut*f*1.1+(cut+0.3)*e*0.8,glint*raw); }
		if(borrow>0.0){ float e=pow(smoothstep(0.35,0.9,vnoise(r*3.0+floor(o*2.5)*1.7)),2.0); vec3 broke=floor_*(0.80+0.75*coarse+0.30*m.y)+vec3(0.05)+(floor_+0.35)*(0.55*e+0.45*f)*(0.25+glint); shown=mix(floor_*(0.94+0.12*m.y),broke,raw); keep=borrow; } // 表は元の床のまま。割れ口は、同じ色の明るい欠け
		if(line.r>0.0){ float e=kind==0?0.5-max(abs(o.x),abs(o.z)):kind==3?(1.0-length(o.xz/vec2(0.72,0.27)))*0.2:hash13(floor(o*2.0)+seed)*0.1; c+=line*(smoothstep(0.030,0.012,e)*(kind==0&&part>0.5?0.5:1.3)+0.03*coarse); } // 光の街: 黒い板の縁だけが光る
		if(kind==3){ c+=cut*(L+0.15)*smoothstep(0.02,0.0,abs(o.z))*0.9+R*f*0.8; float e=1.0-length(o.xz/vec2(0.72,0.265)), edge=smoothstep(0.24,0.06,e+(fine-0.5)*0.10), turn=0.35+0.65*pow(abs(dot(m,normalize(vec3(0.35,0.55,0.75)))),3.0); c+=(hall?vec3(0.50,0.62,0.78):cut+0.1)*edge*turn*(hall?0.62:0.25); shown+=(floor_+0.25)*edge*turn*0.8; } // 割れた縁が、向きを変えながら部屋の光を受けて光る
	}
	if(hall&&kind==1) c*=2.3; if(hall&&kind==3) c*=2.0; 
	c/=1.0+0.35*max(c.r,max(c.g,c.b)); ALBEDO=mix(enc(c),shown,keep);
}
