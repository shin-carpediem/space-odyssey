shader_type spatial;
// 生き物の肌。色は体色と差し色の2つだけ受け取り、毛並み・模様・鱗・しわはここで描く。
// 骨で曲げても模様がずれないよう、彫ったときの位置を UV(x,y) と UV2(z) に持たせてある。頂点の色は R=差し色の所 G=黒い所(ひづめ・鼻・くちばし) B=奥まって陰になる所(Blender で焼いた体だけ)
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "screen.gdshaderinc"
uniform vec4 skin:source_color; uniform vec4 accent:source_color; uniform float glow=0.0; uniform float seed=0.0;
uniform vec4 vein:source_color; uniform float veins=0.0; global uniform float game_time; // 巨体の肌を走る、脈打つ光のひび
uniform int coat=0; // 0短い毛 1網目模様 2鱗 3羊毛 4厚い皮・甲羅 5なめらか 6羽 7氷 8樹皮と葉
varying vec3 p; varying float up;
void vertex(){ p=vec3(UV,UV2.x); up=NORMAL.y; }
vec2 rows(vec2 e){ e.x+=0.5*mod(floor(e.y),2.0); return fract(e)-0.5; }
void fragment(){
	vec3 sk=dec(skin.rgb), ac=dec(accent.rgb);
	float near=smoothstep(45.0,5.0,length(VERTEX));
	float big=fbm(p*3.0+seed);
	vec3 c=sk; float tex=1.0, h=0.0, ro=0.9, fuzz=0.0, spec=0.3;
	if(coat==0||coat==1){
		float s=vnoise(p*vec3(170.0,170.0,48.0)); tex=0.8+0.4*s; h=s*0.003; fuzz=0.5;
		if(coat==1){ // 濃い斑を淡い筋が区切る
			vec3 q=p*5.5+seed; vec3 i=floor(q); float f1=9.0, f2=9.0;
			for(int x=-1;x<=1;x++) for(int y=-1;y<=1;y++) for(int z=-1;z<=1;z++){ vec3 g=i+vec3(float(x),float(y),float(z));
				float d=distance(q,g+vec3(hash13(g),hash13(g+7.0),hash13(g+13.0))); if(d<f1){ f2=f1; f1=d; } else if(d<f2) f2=d; }
			c=mix(sk*1.25+0.05,ac,smoothstep(0.07,0.14,f2-f1)*(1.0-COLOR.r));
		}
	}else if(coat==2){
		vec2 f=rows(vec2(p.z,p.y)*52.0); float e=smoothstep(0.3,0.5,length(f*vec2(1.0,1.25)));
		tex=1.0-0.28*e+0.2*smoothstep(0.3,0.0,length(f-vec2(-0.15,0.12))); h=-e*0.003; ro=0.3; spec=0.7;
	}else if(coat==3){
		float s=fbm(p*26.0); tex=0.72+0.5*s; h=s*0.03; fuzz=1.0;
	}else if(coat==4){ // 細かなしわと、ゆるい折り目
		float w=abs(fbm(p*vec3(9.0,22.0,9.0))-0.5)*2.0; float cr=smoothstep(0.1,0.0,w); float g=vnoise(p*70.0);
		tex=(1.0-0.16*cr)*(0.9+0.2*g); h=-cr*0.006+g*0.002; ro=0.78;
	}else if(coat==5){
		tex=0.92+0.16*vnoise(p*12.0); ro=0.2; spec=0.8;
	}else if(coat==7){ // 氷: 走るひびと、縁の透けるような明るさ
		float w=abs(fbm(p*vec3(5.0,2.5,5.0))-0.5)*2.0; float cr=smoothstep(0.07,0.0,w);
		tex=0.9+0.2*vnoise(p*9.0)+0.6*cr; h=cr*0.004; ro=0.1; spec=1.0; fuzz=1.6;
	}else if(coat==8){ // 樹皮の縦溝。差し色の所は葉むら
		float w=abs(fbm(p*vec3(13.0,2.5,13.0))-0.5)*2.0; float cr=smoothstep(0.2,0.0,w); float lf=fbm(p*30.0);
		tex=mix(1.0-0.45*cr,0.5+1.0*lf,COLOR.r); h=mix(-cr*0.012,lf*0.03,COLOR.r); ro=0.88; fuzz=0.8*COLOR.r;
	}else{ // 重なった羽の列
		vec2 f=rows(vec2((p.x+p.y*0.7)*26.0,p.z*14.0)); float e=smoothstep(0.1,0.5,f.y);
		tex=1.0-0.12*e+0.08*vnoise(p*vec3(220.0,220.0,30.0)); h=-e*0.003; ro=0.65; fuzz=0.3;
	}
	c*=mix(0.82,1.15,big);
	c=mix(c,c*1.3+0.03,smoothstep(-0.25,-0.9,up)*0.5); c*=1.0-0.2*smoothstep(0.3,0.95,up); // 腹は明るく背は暗い
	c=mix(c,ac*mix(0.85,1.12,big),COLOR.r);
	c=mix(c,vec3(0.025,0.02,0.018),COLOR.g); ro=mix(ro,0.35,COLOR.g); fuzz*=1.0-COLOR.g;
	c*=mix(1.0,tex,near*(1.0-0.6*COLOR.g));
	c*=1.0-0.8*COLOR.b; // くぼみ・脇・重なりの陰
	float fr=pow(1.0-max(dot(NORMAL,VIEW),0.0),3.0);
	c=mix(c,c*1.7+0.04,fr*fuzz*0.6); // 毛先が光を拾う
	vec3 em=c*glow*(1.0+2.5*COLOR.r);
	if(veins>0.0){ float w=abs(fbm(p*vec3(4.0,3.0,4.0)+seed*1.3)-0.5)*2.0; float cr=smoothstep(0.07,0.0,w)*(1.0-COLOR.g);
		em+=dec(vein.rgb)*cr*veins*(2.2+1.6*sin(game_time*2.2-p.y*5.0)); c*=1.0-0.5*cr; }
	float top=max(c.r,max(c.g,c.b)); c*=1.0/(1.0+0.4*top*top); // 白い毛も、日なたで陰影が残る明るさに収める
	ALBEDO=enc(c); EMISSION=enc(em); ROUGHNESS=ro; SPECULAR=spec;
	NORMAL=bump(NORMAL,VERTEX,h*near);
}
