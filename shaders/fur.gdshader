shader_type spatial;
// 生き物の肌。色は体色と差し色の2つだけ受け取り、毛並み・模様・鱗・しわはここで描く。
// 骨で曲げても模様がずれないよう、彫ったときの位置を UV(x,y) と UV2(z) に持たせてある。頂点の色は R=差し色の所 G=黒い所(ひづめ・鼻・くちばし) B=奥まって陰になる所(Blender で焼いた体だけ) A=1から欠けた分だけ、割れ目の奥の光がにじむ
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "screen.gdshaderinc"
uniform vec4 skin:source_color; uniform vec4 accent:source_color; uniform float glow=0.0; uniform float seed=0.0;
uniform vec4 vein:source_color; uniform float veins=0.0; global uniform float game_time; // 巨体の肌を走る、脈打つ光のひび
uniform float wear=0.0; // 傷み。整数の部分が砕けた段 0〜3、小数が次の段までの傷み
#ifdef VAST
global uniform vec3 haze_col; global uniform float haze_density;
#endif
uniform int coat=0; // 0短い毛 1網目模様 2鱗 3羊毛 4厚い皮・甲羅 5なめらか 6羽 7氷 8樹皮と葉 9石 10鋼板 12山 13垂れて重なる岩の層(黒い所の代わりに、奥からもれる光) 14樹皮の割れ目と苔のむら 15白亜の層とひび (この二つは、差し色の所にも同じ割れ目が通る)
uniform float grow=1.0; // 体を大きくした倍率。細かい肌理は、このぶん細かく刻んで、近くでも粗く見せない
uniform float size=1.0; // 体の大きさ(m)。巨体ほど模様を細かく刻み、遠くからも肌理が見えるようにする。でないと小さな像を引き伸ばしたように見える
varying vec3 p; varying float up;
void vertex(){ p=vec3(UV,UV2.x); up=NORMAL.y; }
// いちばん近い殻のひと欠けの [境までの近さ, 固有の数]。画面をふさぐ巨体でも軽いように、まわりの8か所だけを調べる (種は升の中ほどに寄せてあるので、取りこぼしはほとんど出ない)
vec2 plate(vec3 x){
	x+=0.22*sin(x.yzx*2.3+1.7); vec3 i=floor(x-0.5); float f1=9.0,f2=9.0,id=0.0;
	for(int k=0;k<8;k++){ vec3 g=i+vec3(float(k&1),float((k>>1)&1),float(k>>2)); vec3 h=fract(g*vec3(0.1031,0.1030,0.0973)); h+=dot(h,h.yxz+33.33); h=fract((h.xxy+h.yxx)*h.zyx);
		vec3 d=g+0.18+0.64*h-x; float l=dot(d,d); if(l<f1){ f2=f1; f1=l; id=h.x; } else if(l<f2) f2=l; }
	return vec2(sqrt(f2)-sqrt(f1),fract(id*7.3));
}
vec2 rows(vec2 e){ e.x+=0.5*mod(floor(e.y),2.0); return fract(e)-0.5; }
void fragment(){
	vec3 sk=dec(skin.rgb), ac=dec(accent.rgb);
	float k=clamp(size/2.5,1.0,5.0)*grow; float near=smoothstep(45.0*k,5.0*k,length(VERTEX)); float me=0.0;
	float big=fbm(p*3.0+seed);
	float hole=0.0; // 透ける体では、抜けた殻の所を描かない (monsters.gd)
	vec3 c=sk; float tex=1.0, h=0.0, ro=0.9, fuzz=0.0, spec=0.3;
	if(coat==0||coat==1){
		float s=vnoise(p*vec3(170.0,170.0,48.0)); float cl=fbm(p*vec3(34.0,34.0,10.0)); tex=(0.8+0.4*s)*(0.84+0.32*cl); h=s*0.003+cl*0.004; fuzz=0.5; // 毛の流れと、房ごとの濃淡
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
		float w=abs(fbm(p*vec3(5.0,2.5,5.0)*k)-0.5)*2.0; float cr=smoothstep(0.07,0.0,w);
		tex=0.9+0.2*vnoise(p*9.0)+0.6*cr; h=cr*0.004; ro=0.1; spec=1.0; fuzz=1.6;
	}else if(coat==9){ // 石: 横に走る地層、欠けた角、細いひび
		float st=fbm(vec3(p.x*2.0,p.y*14.0*k+fbm(p*3.0)*2.0,p.z*2.0)); float chip=fbm(p*22.0*k); float cr=smoothstep(0.06,0.0,abs(fbm(p*5.0*k+3.0)-0.5));
		tex=(0.7+0.55*st)*(0.82+0.36*chip)*(1.0-0.5*cr); h=(chip*0.012+st*0.006-cr*0.012)/k; ro=0.95; spec=0.15;
	}else if(coat==12){ // 山: 遠くからも見える太い地層と深い裂け目、上を向いた面の森。近くでは岩の肌理も
		float st=fbm(vec3(p.x*1.5,p.y*9.0+fbm(p*2.0)*1.5,p.z*1.5)); float cr=smoothstep(0.05,0.0,abs(fbm(p*2.2+3.0)-0.5)); float chip=fbm(p*60.0*grow); float far=length(VERTEX); float fine=far<300.0?fbm(p*420.0*grow):0.5; // 遠くでは重みが 0 になるので、計算しない
		c*=(0.55+0.8*st)*(1.0-0.55*cr)*(0.82+0.36*chip)*mix(1.0,0.75+0.5*fine,smoothstep(300.0,30.0,far));
		c=mix(c,c*vec3(1.3,1.05,0.8),smoothstep(0.5,0.7,fbm(p*1.3+seed))); // 赤みのある層
		float wood=smoothstep(0.3,0.75,up)*smoothstep(0.3,0.55,fbm(p*5.0+seed))*(1.0-COLOR.r);
		if(wood>0.0) c=mix(c,vec3(0.045,0.085,0.03)*(0.6+0.8*fbm(p*90.0)),wood*0.9);
		h=(st*0.016+chip*0.006-cr*0.03)*size; ro=0.95; spec=0.15; near=1.0;
	}else if(coat==13){ // 垂れた岩の層: うねる地層の縞と白い脈、庇から垂れた水の跡、欠けた肌。縞は遠くからも見える
		float wob=fbm(p*1.7+seed); float y=p.y+wob*0.5; float st=vnoise(vec3(y*7.0,wob*2.0,seed)); float thin=vnoise(vec3(y*46.0*grow,wob*5.0,seed+4.0));
		float run=fbm(vec3(p.x*7.0,p.y*0.7,p.z*7.0)+seed); float chip=fbm(p*30.0*grow); float quartz=smoothstep(0.035,0.0,abs(st-0.62))*smoothstep(0.35,0.6,run);
		c=mix(c,ac,COLOR.r); c*=(0.5+0.75*st)*mix(0.45,1.1,smoothstep(0.3,0.62,run)); c=mix(c,c*vec3(1.35,1.0,0.72),smoothstep(0.5,0.7,wob)); c=mix(c,vec3(0.3,0.28,0.26),quartz*0.55);
		tex=(0.72+0.5*thin)*(0.72+0.56*chip); h=(thin*0.05+chip*0.12+st*0.1)*size/13.0; ro=0.93; spec=0.2;
	}else if(coat==10){ // 鋼板: 継ぎ目で区切られた板、擦り傷、継ぎ目から垂れる錆
		vec3 q=p*3.0*k; vec3 f=abs(fract(q)-0.5); float seam=smoothstep(0.465,0.495,max(f.x,max(f.y,f.z)));
		float scr=vnoise(vec3(p.x*9.0*k,p.y*150.0*k,p.z*9.0*k)); float rust=smoothstep(0.5,0.8,fbm(vec3(p.x*6.0,p.y*1.5,p.z*6.0)*k+seed))*smoothstep(0.2,0.5,max(f.x,max(f.y,f.z)));
		tex=(0.78+0.4*hash13(floor(q)+seed))*(1.0-0.55*seam)*(0.9+0.2*scr); c=mix(c,vec3(0.2,0.085,0.035),rust*0.6);
		h=(-seam*0.012+scr*0.001)/k; ro=mix(0.32,0.85,rust); spec=0.8; me=0.35*(1.0-rust);
	}else if(coat==8){ // 樹皮の縦溝。差し色の所は葉むら
		float w=abs(fbm(p*vec3(13.0,2.5,13.0))-0.5)*2.0; float cr=smoothstep(0.2,0.0,w); float lf=fbm(p*30.0);
		tex=mix(1.0-0.45*cr,0.5+1.0*lf,COLOR.r); h=mix(-cr*0.012,lf*0.03,COLOR.r); ro=0.88; fuzz=0.8*COLOR.r;
	}else if(coat==14){ // 樹皮: 縦に裂けた厚い皮。裂け目は深く暗く、皮の面には苔がまだらに広がる
		vec3 q=vec3(p.x*7.0,p.y*1.9,p.z*7.0); float w=abs(fbm(q+fbm(p*4.0)*1.3+seed)-0.5)*2.0; float cr=smoothstep(0.20,0.03,w); float cut=smoothstep(0.05,0.0,abs(fbm(p*vec3(3.0,11.0,3.0)+seed+5.0)-0.5)); float chip=fbm(p*34.0*grow); float slab=vnoise(q*1.1+7.0);
		c=mix(c,ac,COLOR.r*0.8); c*=(0.9+1.5*slab)*(0.45+1.1*chip); float moss=smoothstep(0.46,0.62,fbm(p*3.1+seed+2.0)+0.16*up+0.10*(chip-0.5)); c=mix(c,vec3(0.050,0.085,0.022)*(0.45+1.3*vnoise(p*80.0*grow)),moss*0.92); c*=1.0-0.92*cr*(1.0-0.30*moss); c*=1.0-0.45*cut*(1.0-moss);
		h=(0.030*slab+0.022*chip-0.075*cr-0.030*cut+0.020*moss)*size*0.45; ro=0.97; spec=0.12; fuzz=moss; near=smoothstep(420.0,60.0,length(VERTEX));
	}else if(coat==15){ // 白亜: うねって重なる薄い層。硬い層は張り出し、軟らかい層はくぼんで暗い。縦のひびと、欠けた跡
		float wob=fbm(p*1.6+seed); float y=p.y+wob*0.35; float st=vnoise(vec3(p.x*0.8,y*30.0,p.z*0.8)); float thin=vnoise(vec3(p.x*2.0,y*115.0,p.z*2.0)); float cr=max(smoothstep(0.016,0.004,abs(fbm(p*vec3(4.6,2.2,4.6)+seed+3.0)-0.5)),0.7*smoothstep(0.020,0.0,abs(fbm(p*vec3(13.0,7.0,13.0)+seed+8.0)-0.5))); float chip=fbm(p*30.0*grow); float bite=smoothstep(0.60,0.72,fbm(p*6.0+seed));
		c=mix(c,ac,COLOR.r*0.85); c*=mix(0.66,1.05,smoothstep(0.30,0.58,st))*(0.80+0.30*thin)*(0.72+0.5*chip); c=mix(c,c*vec3(0.80,0.74,0.62),smoothstep(0.55,0.75,wob+0.2*(st-0.5))); c*=1.0-0.35*bite; c*=1.0-0.80*cr;
		h=(0.050*smoothstep(0.25,0.62,st)+0.012*thin+0.018*chip-0.055*cr-0.030*bite)*size*0.45; ro=0.93; spec=0.2; near=smoothstep(420.0,60.0,length(VERTEX));
	}else{ // 重なった羽の列
		vec2 f=rows(vec2((p.x+p.y*0.7)*26.0,p.z*14.0)); float e=smoothstep(0.1,0.5,f.y);
		tex=1.0-0.12*e+0.08*vnoise(p*vec3(220.0,220.0,30.0)); h=-e*0.003; ro=0.65; fuzz=0.3;
	}
	c*=mix(0.82,1.15,big);
	c=mix(c,c*1.3+0.03,smoothstep(-0.25,-0.9,up)*0.5); c*=1.0-0.2*smoothstep(0.3,0.95,up); // 腹は明るく背は暗い
	if(coat==0||coat==1||coat==3||coat==4) c*=mix(0.7,1.0,smoothstep(0.02,0.42,p.y)); // 地面に近い脚は、土ぼこりで暗い
	if(coat<13) c=mix(c,ac*mix(0.85,1.12,big),COLOR.r);
	c=mix(c,coat>13?c*0.45:vec3(0.025,0.02,0.018),COLOR.g); ro=mix(ro,0.35,COLOR.g); fuzz*=1.0-COLOR.g;
	if(coat<14) c*=mix(1.0,tex,near*(1.0-0.6*COLOR.g));
	if(coat==9||coat==7){ // 上を向いた面に、石なら苔と土ぼこり、氷なら霜が積もる
		float lay=smoothstep(0.45,0.9,up)*smoothstep(0.35,0.65,fbm(p*8.0*k+seed))*(1.0-COLOR.r)*(1.0-COLOR.g);
		c=mix(c,coat==9?vec3(0.07,0.1,0.035):vec3(0.85,0.92,1.0),lay*(coat==9?0.75:0.5)); if(coat==9) fuzz=lay;
	}
	c*=1.0-0.8*COLOR.b; // くぼみ・脇・重なりの陰
	float fr=pow(1.0-max(dot(NORMAL,VIEW),0.0),3.0);
	c=mix(c,c*1.35+0.02,fr*fuzz*0.6); // 毛先が光を拾う
	vec3 em=c*glow*(1.0+2.5*COLOR.r);
	em+=dec(vein.rgb)*pow(1.0-COLOR.a,3.0)*0.35;
	if(coat==13){ // 層の奥の光。奥ほど白く、脈打ちながら縁へ薄れる
		float l=COLOR.g*(0.7+0.6*vnoise(p*vec3(6.0,2.0,6.0)+vec3(0.0,-game_time*0.35,seed))); em+=dec(vein.rgb)*(l*l*0.9+pow(l,4.0)*5.0)*(0.35+tex*0.9)*(0.85+0.15*sin(game_time*1.3-p.y*1.5))+vec3(0.35)*pow(l,8.0); } // 岩肌の凹凸を残して照らす
	if(veins>0.0){ float w=abs(fbm(p*vec3(4.0,3.0,4.0)+seed*1.3)-0.5)*2.0; float cr=smoothstep(0.045,0.0,w)*(1.0-COLOR.g);
		em+=dec(vein.rgb)*cr*veins*(2.2+1.6*sin(game_time*2.2-p.y*5.0)); c*=1.0-0.5*cr; }
	if(wear>0.0){ // 傷ついた体: 細いひびから光がもれ、段が進むごとに殻がまとまって抜ける。中は暗い岩で、弱るほど奥の光が満ちる
		float n=floor(wear), s=fract(wear); vec2 q=plate(p*3.4+seed); vec3 hot=dec(vein.rgb); float beat=0.88+0.12*sin(game_time*(1.4+n*2.0)-p.y*3.0);
		float key=q.y*0.4+0.3+(big-0.5)*1.3-0.10*smoothstep(0.1,-0.3,p.z); float lost=n<0.5?0.0:0.22+0.12*n; float gone=step(key,lost); hole=gone; // 抜けた殻は、こちらを向く胸の側から、かたまって広がる
		float w=0.018+0.008*n; float cr=smoothstep(w,w*0.3,q.x)*smoothstep(lost+0.17+0.12*s,lost+0.05,key)*(1.0-gone); // ひびは、次に抜ける所のまわりへ伸びていく
		float raw=0.55*vnoise(p*9.0+seed)+0.45*vnoise(p*21.0+seed); float seam=exp(-abs(raw-0.5)*26.0); float lip=smoothstep(0.10,0.02,q.x);
		c=mix(c,vec3(0.02,0.018,0.018)*(0.6+raw),gone); c*=1.0-0.6*cr; h-=gone*0.05*size/k*(1.0-lip);
		em=mix(em,vec3(0.0),gone); em+=hot*beat*(cr*(0.5+0.35*n)+gone*(1.0-lip)*(seam*(0.3+0.5*n)+smoothstep(0.02,0.4,q.x)*(0.4+raw)*(0.42*n-0.02))); ro=mix(ro,0.8,gone);
	}
	float top=max(c.r,max(c.g,c.b)); c*=1.0/(1.0+0.4*top*top); // 白い毛も、日なたで陰影が残る明るさに収める
	ALBEDO=enc(c); EMISSION=enc(em); ROUGHNESS=ro; SPECULAR=spec; METALLIC=me;
	NORMAL=bump(NORMAL,VERTEX,h*near);
#ifdef VAST
	FOG=vec4(enc(haze_col),0.4*(1.0-exp(-length(VERTEX)*haze_density))); // 規格外の巨体。まわりと同じだけ霞むと白い作り物に見え、まったく霞まないと切り貼りに見える。その間で、山なみより濃く残す。0.4 で、画面では半分ほどの効きになる
#endif
}
