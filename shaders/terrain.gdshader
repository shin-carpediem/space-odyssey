shader_type spatial;
#include "fog.gdshaderinc"
#include "gash.gdshaderinc"
#include "bump.gdshaderinc"
#include "noise.gdshaderinc"
#ifdef ELSE // 地球でない星だけの、地表の理屈 (alien.gdshaderinc)。地球の絵には入らない
#include "alien.gdshaderinc"
#include "gem.gdshaderinc"
#include "gem_ground.gdshaderinc"
#endif
#include "layers.gdshaderinc"
uniform vec3 c_low; uniform vec3 c_mid; uniform vec3 c_high; uniform vec3 c_rock;
uniform float R; uniform float amp; uniform float sea=-1e9;
uniform float earth=0.0; uniform sampler2D chill: repeat_enable,filter_linear; /* 地球の寒さと、尾根と谷の表 (planet.gd の chill と lie)。緯度経度で並ぶ */ uniform sampler2D trod: repeat_enable,filter_linear; uniform vec4 heart; /* 巨体に踏み固められた所の表と、渦の中心のくぼ地 [向き, 半径] */ uniform float dunes=0.0; uniform vec3 oasis; // oasis: しぶきで湿る、滝の向き (falls.gd の lush と同じ範囲)
uniform int city_n=0; uniform vec3 city_c[24]; uniform vec3 city_t[24]; uniform float city_r[24]; uniform float city_k[24]; uniform float city_m[24]; uniform float city_s[24]; uniform float tile_px=256.0; uniform sampler2D streets: filter_linear,repeat_disable; uniform sampler2D fringe: filter_linear,repeat_disable; uniform float city_w[24]; // fringe: 街らしさと畑の絵 (world/fringe.py)。街ごとに 128 画素角を横に並べた一枚で、広さは道の地図と同じ。 city_r: 道と畑が伸びる所まで。 city_w: 家のある所まで
uniform float lanes=0.0; uniform vec3 road=vec3(0.3); uniform vec3 road_line=vec3(0.0); uniform float road_glow=0.0;
#include "dent.gdshaderinc"
uniform int wreck_n=0; uniform vec3 wreck_c[16]; uniform float wreck_r[16]; uniform int wreck_k[16]; uniform int wreck_m[16]; // wreck_m: 浅い跡の種類 (gash.gdshaderinc)。 wreck_k: 守られていて、汚れなかった街 (city_c の番号の桁)
global uniform float game_time; global uniform float wetness;
uniform sampler2D tex: repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D ground: repeat_enable,filter_linear_mipmap_anisotropic; // 質感の型 (world/ground.py)
#ifdef ELSE
uniform int style=0;
#else
const int style=0;
#endif
varying float cold; varying float lie; varying vec3 lp; varying vec3 ln; varying vec3 eco; varying vec2 gully; // gully: 谷 (尾根で0) に雪が吹きだまる度合いと、空が狭くほの暗い度合い。地球だけ / eco: 湿り気(0.5が境) / 低さ / 滝の後ろで地面を上げた高さ (amp が1。雪は、上げる前の高さで積もる。色のない網は白=値なし)
void vertex(){ eco=COLOR.rgb; gully=earth*smoothstep(vec2(0.1,0.15),vec2(0.7,0.8),vec2(1.0-COLOR.a))*vec2(1.0,0.3);
	if(dent_n>0||trench_near(VERTEX,R)){ // えぐれた分だけ上げ下げし、面の向きと、低い土地の湿り気も合わせる
		vec3 d=normalize(VERTEX); vec3 face=NORMAL/max(dot(NORMAL,d),0.05); vec4 o=dented(d,length(VERTEX)-R,d-face); float low=-o.w/max(amp*0.55-sea,1.0);
		VERTEX+=d*o.w; NORMAL=normalize(face-(o.xyz-d*dot(o.xyz,d))); eco.rg=clamp(eco.rg+vec2(0.125,1.0)*low,0.0,1.0);
	}
	lp=VERTEX; ln=NORMAL; cold=0.0; lie=0.0; if(earth>0.5){ vec3 d=normalize(VERTEX); vec2 k=textureLod(chill,vec2(atan(-d.z,d.x)/6.2831853+0.5,0.5-asin(clamp(d.y,-1.0,1.0))/3.1415927),0.0).rg; cold=k.r; lie=k.g*2.008-1.008; }
	// 宇宙から見る星は丸い。離れるほど起伏を海面(なければ基準の半径)へ寄せ、山は陰影としてだけ残す
	float far=smoothstep(R*1.25,R*3.0,length(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz));
	float base=R+(sea>-1e8?sea:0.0); float l=length(VERTEX); VERTEX*=(base+(l-base)*mix(1.0,0.3,far))/l;
}
vec3 lin(vec3 c){ return pow(c,vec3(1.75)); } // 画面で見える色 → 計算用の色
vec3 tri(vec3 p){ return vec3(texture(tex,p.yz).r,texture(tex,p.zx).r,texture(tex,p.xy).r); }
vec4 tri4(vec3 p,vec3 w,float soft){ return texture(ground,p.yz,soft)*w.x+texture(ground,p.zx,soft)*w.y+texture(ground,p.xy,soft)*w.z; }
void fragment(){
	vec3 up=normalize(lp); vec3 n=normalize(ln);
	vec3 w=pow(abs(n),vec3(4.0)); w/=w.x+w.y+w.z;
	float dist=length(VERTEX);
	vec3 b=tri(lp*0.017), c=tri(lp*0.0013);
	float fine=0.5, grain=0.5; // 細かな模様は、効かなくなる遠さでは読まない
	if(dist<250.0) fine=mix(dot(tri(lp*0.21),w),0.5,smoothstep(40.0,250.0,dist));
	if(dist<40.0) grain=mix(dot(tri(lp*1.7),w),0.5,smoothstep(6.0,40.0,dist));
	float mid=dot(b,w), big=dot(c,w);
	float h=length(lp)-R; float t=h/amp+(mid-0.5)*0.12+(big-0.5)*0.35;
	float slope=1.0-dot(n,up);
	vec3 ws=pow(abs(n),vec3(10.0)); ws/=ws.x+ws.y+ws.z;
	float blur=style>0?1.6*smoothstep(3.0,40.0,dist):0.0; // 地球でない星の岩肌は明暗が強く、動くと離れた所で細かな粒が明滅する。離れるほど模様をぼかす
	vec4 g1=tri4(lp*0.52,ws,blur), g2=tri4(lp.yzx*0.117+0.3,ws.yzx,blur), g3=tri4(lp*0.019,ws,blur); // 1.9m・8.5m・53m ごとに並ぶ質感。大きさの違う型を重ねて、繰り返しを隠す
	float wv=(eco.r-0.5)*2.0; float known=1.0-step(0.9,eco.b); // 湿り気
	float patch_n=dot(tri(lp*0.055),w); float snow=0.0, woods=0.0;
	vec3 col=mix(lin(c_low),lin(c_mid),max(smoothstep(0.02,0.14,t),earth*known*smoothstep(-0.42,-0.12,wv+(mid-0.5)*0.2)*0.9)); // 地球の平野は砂の色ではない。乾いた所にだけ土がのぞく
	float high=mix(t,cold-0.2+(big-0.5)*0.25,step(0.5,earth)); // 地球では、土地の高さではなく、その場所の寒さで雪が決まる
	float peaky=smoothstep(0.55,0.8,high+gully.x*0.22-eco.b*known); // 谷には雪が吹きだまり、尾根より低い所まで残る
	col=mix(col,lin(c_high),peaky);
	snow=peaky*step(0.8,min(c_high.r,min(c_high.g,c_high.b))); float icy=peaky, sandy=0.0; // 高みの色が白い星では、そこは雪。むらも凹凸も淡くする
	float rocky=smoothstep(0.1,0.32,slope+(mid-0.5)*0.2+(g2.b-0.5)*0.16+(g3.b-0.5)*0.22); // 境目は広くぼかす。細かな模様で切ると、斜面に岩の色がごま塩に散る
	float ridge=earth*known*lie; rocky=max(rocky,smoothstep(0.3,0.95,ridge+(patch_n-0.5)*0.9+(g3.b-0.5)*0.6)*0.9); // 尾根は、草の間に岩が出る
	float strata=mix(texture(tex,vec2(h*0.045+(mid-0.5)*0.14,0.3)).r,fine,0.35); // 地層の帯。うねらせすぎると木目に見える
	snow*=smoothstep(0.42,0.2,slope+earth*0.03-0.13*gully.x+(g3.b-0.5)*0.35+(g2.b-0.5)*0.2); // 雪は棚に積もり、切り立った面からは落ちる
	col=mix(col,lin(c_rock)*mix(1.0,0.45+1.1*strata,0.45)*(0.35+0.75*g3.b+0.65*g2.b),rocky);
	col=mix(col,col*mix(vec3(0.62,0.66,0.74),vec3(1.25,1.1,0.9),smoothstep(0.3,0.7,big+(patch_n-0.5)*0.6)),rocky*0.75); // 岩肌の色むら: 冷たい陰の色から、日に焼けた色まで
	col=mix(col,col*(sea>-1e8?vec3(0.62,0.72,0.5):vec3(0.72)),smoothstep(0.42,0.78,patch_n)*(1.0-rocky)*(sea>-1e8?0.7:0.45)); // 植生や湿りのむら
	if(sea>-1e8){ // 草地の色むら: 枯れ色の帯と、濃い緑の茂み
		float veg=(1.0-rocky)*smoothstep(0.75,0.5,high);
		col=mix(col,col*vec3(1.14,1.02,0.6),veg*smoothstep(0.52,0.72,dot(tri(lp*0.0061),w))*0.6);
		col=mix(col,col*vec3(0.55,0.72,0.5),veg*smoothstep(0.5,0.3,mid)*0.6);
	}
	col=mix(col,vec3(0.19,0.185,0.18)*(0.45+0.6*g3.b+0.45*g2.b),smoothstep(0.72,0.98,ridge)*(1.0-snow)); // くぼ地の縁へ近づくと、灰色の岩だけになる
	float lush=smoothstep(420.0,220.0,distance(up,oasis)*R); float bed=0.0, wall=known*rocky*(1.0-snow)*smoothstep(3.0,14.0,eco.b*amp); // wall: 滝の両脇へ上げた山肌。崖の地層が続く
	if(earth>0.5&&wall>0.0){ vec4 k=layers(tex,lp,h,g2.b*0.5+fine*0.5,dist,bed); col=mix(col,k.rgb*(1.0-0.5*k.a)*(0.8+0.4*g3.b),wall*0.92); }
	if(earth>0.5){ // 雪原は岩肌も覆う。岩の凹凸を残すと、低い日でまだらに光る
		float cap=smoothstep(0.82,0.95,cold+(big-0.5)*0.25); icy=max(icy,cap); snow=max(snow,cap); col=mix(col,vec3(0.62,0.68,0.78),snow); rocky*=1.0-cap;
	}
	if(sea>-1e8){ // エコトープ (world/planet.gd の ecotope と同じ境目): 森の床は暗く、湿地は濡れた深い色、乾いた地は枯れ色
		wv+=(patch_n-0.5)*0.05; float soft=(1.0-rocky)*(1.0-snow)*known*smoothstep(0.0,0.15,eco.g);
		woods=soft*smoothstep(-0.08,0.06,wv); col=mix(col,col*vec3(0.4,0.52,0.34),woods*0.85);
		col=mix(col,col*vec3(0.5,0.62,0.6),soft*smoothstep(0.24,0.32,wv)*smoothstep(0.74,0.84,eco.g)*0.8);
		col=mix(col,vec3(0.33,0.255,0.14)*(0.6+0.8*patch_n),soft*smoothstep(-0.26,-0.50,wv+(g3.g-0.35)*0.25)*0.7);
		float dust=earth*soft*smoothstep(-0.62,-0.92,wv+(patch_n-0.5)*0.5+(g3.g-0.35)*0.2); col=mix(col,vec3(0.40,0.27,0.13)*(0.85+0.3*mid),dust); sandy=max(sandy,dust); // 砂丘に近い、草の絶えた地は砂
	}
	float beach=0.0;
	if(sea>-1e8&&earth>0.5){ beach=smoothstep(sea+9.0,sea+3.0,h+(mid-0.5)*5.0+(patch_n-0.5)*5.0)*(1.0-rocky)*(1.0-smoothstep(0.7,1.0,lush)); col=mix(col,vec3(0.34,0.28,0.18),beach); sandy=max(sandy,beach); } // 波打ち際の砂浜
	float turf=0.0, litter=0.0, relief=0.0; float ro=0.95, metal=0.0; vec3 glow=vec3(0.0);
	bool plain=style==0||style==3;
	if(plain){ // 遠くからは一帯の色 (森は樹冠の緑) に戻す。土の上に、芝と落ち葉と小石。高さを比べて混ぜるので、葉のすき間から土がのぞき、石は芝から頭を出す
		float bare=(1.0-rocky)*(1.0-snow)*(1.0-beach); float green=sea>-1e8?smoothstep(-0.5,-0.1,wv*known+(patch_n-0.5)*0.9):0.0;
		litter=bare*known*step(-1e8,sea)*smoothstep(0.02,0.16,wv+(patch_n-0.5)*0.5)*smoothstep(0.35,0.75,g1.a+(g2.a-0.5)*0.5+0.25);
		turf=bare*smoothstep(0.0,0.22,g1.r-g1.g*0.75-(1.0-green)*0.95+0.12)*(1.0-litter*0.75);
		vec3 dirt=mix(col,vec3(dot(col,vec3(0.4,0.4,0.2)))*mix(vec3(1.0),vec3(1.35,1.0,0.68),step(-1e8,sea)),0.75)*(0.55+0.85*g1.g+0.35*g2.g); dirt=mix(dirt,vec3(0.21,0.2,0.185)*(0.55+0.9*g1.g),smoothstep(0.42,0.6,g1.g)*0.7); // 石は灰色
		vec3 blade=mix(col,vec3(dot(col,vec3(0.3,0.6,0.1)))*vec3(0.92,1.06,0.52),0.35)*0.8*mix(vec3(0.36,0.42,0.40),vec3(1.62,1.46,1.12),smoothstep(0.1,0.95,g1.r))*(0.78+0.44*g2.r);
		vec3 leaves=mix(vec3(0.016,0.012,0.008),mix(vec3(0.082,0.047,0.025),vec3(0.108,0.078,0.040),g2.a),smoothstep(0.1,0.9,g1.a)); // 朽ちかけて湿った茶
		dirt*=1.0-0.6*woods; blade*=1.0-0.35*woods; // 森の土は湿った腐葉土
		vec3 cover=mix(mix(dirt,blade,turf),leaves,litter*0.85);
		col=mix(col,cover,bare*mix(1.0,smoothstep(1500.0,250.0,dist),step(-1e8,sea))); relief=(mix(g1.g*0.045,0.03+g1.r*0.035,turf)*(1.0-litter)+g1.a*0.03*litter+g2.g*0.05)*bare;
	}
	float tread=0.0, split=0.0, ash=0.0, pool=0.0;
	if(earth>0.5){ // 巨大なものに踏み固められた、黒くなめらかな地面。くぼ地では、中心から外へひびが走る
		float off=distance(up,heart.xyz)*R; vec2 mark=texture(trod,vec2(atan(-up.z,up.x)/6.2831853+0.5,0.5-asin(clamp(up.y,-1.0,1.0))/3.1415927)).rg; pool=smoothstep(0.66,0.72,mark.g+(mid-0.5)*0.12); tread=max(smoothstep(0.3,0.6,mark.r+(patch_n-0.5)*0.25),smoothstep(heart.w+12.0,heart.w-4.0,off+(patch_n-0.5)*60.0));
		if(tread>0.0){
			if(off<heart.w+60.0){ vec3 gx=normalize(cross(heart.xyz,vec3(0.31,0.8,0.52))); float a=atan(dot(up,cross(heart.xyz,gx)),dot(up,gx))/6.2831853, px=dist*0.0016;
				for(int i=0;i<2;i++){ float many=i==0?26.0:71.0, cell=6.2831853*off/many, k=a*many+(big-0.5)*1.6+(mid-0.5)*12.0/max(cell,12.0)*(1.0+float(i)), wide=(i==0?2.4:1.0)*(0.5+fine); float on=i==0?1.0:smoothstep(0.35,0.6,fract(sin(floor(k)*17.3)*43.7))*smoothstep(180.0,320.0,off);
					float gap=abs(fract(k)-0.5)*cell, thin=on*min(1.0,wide/max(px,0.001)); split=max(split,smoothstep(wide+px,wide*0.35,gap)*thin); ash=max(ash,smoothstep(wide*5.0+px,wide,gap)*thin); } } // ash: ひびの縁に浮いた、白っぽい粉
			vec3 tar=mix(vec3(0.030,0.029,0.032),vec3(0.062,0.058,0.058),smoothstep(0.3,0.7,mid*0.6+patch_n*0.4))*(0.75+0.35*g3.b+0.2*fine); col=mix(col,(tar+vec3(0.085,0.08,0.076)*ash*(0.4+0.8*patch_n))*(1.0-0.93*split),tread);
			snow*=1.0-tread; icy*=1.0-tread; rocky*=1.0-0.7*tread; relief*=1.0-tread; ro=mix(ro,0.58,tread);
			col=mix(col*(1.0-0.45*smoothstep(0.5,0.68,mark.g)),vec3(0.014,0.022,0.024),pool); // 跡にたまった水と、濡れた岸
		}
	}
	col*=mix(plain?0.62+0.4*mid+0.25*(big-0.5)+0.1*fine:(0.35+0.75*fine+0.55*mid+0.25*(big-0.5))*(0.55+0.9*grain),0.5+0.16*fine+0.22*mid+0.12*grain,smoothstep(0.0,0.3,snow)*(1.0-0.6*rocky)); // 雪はむらが淡い
	if(sea>-1e8) col*=mix(0.5,1.0,smoothstep(sea-3.0,sea+1.5,h));
	col*=1.0-gully.y*(1.0-0.6*snow); // 谷の底は空が狭く、ほの暗い
	if(sea>-1e8) col*=mix(0.72,1.06,smoothstep(0.42,0.6,texture(tex,(lp.xz+lp.y*0.37)*0.00045+game_time*0.0012).r)); // 流れる雲の影
	float top=max(col.r,max(col.g,col.b)); col*=1.0/(1.0+mix(1.2,2.2,snow)*top*top); // 明るい土や枯れ草も、日なたで白く飛ばない明るさに収める
	float ab=0.0;
#ifdef ELSE
	if(style>0&&style!=7) alien(style,up,VIEW,R,h,dist,rocky,big,mid,patch_n,g1,g2,g3,game_time,col,ab,ro,metal,glow);
#endif
	if(style>0) col*=0.62/(1.0+0.9*dot(col,vec3(0.3,0.6,0.1))); // 日なたで飛ばず、色が残る明るさに
	if(style>0) ro=mix(ro,max(ro,0.52),smoothstep(8.0,120.0,dist)); // 凹凸をぼかした分だけ荒らす。面がそろって日を返し、白く飛ぶのを防ぐ
	ro=mix(ro,0.92,smoothstep(150.0,1200.0,dist)); // 磨かれた地面も、離れれば荒れた面。宇宙から見て日の照り返しが点々と飛ぶのを防ぐ
	ro=mix(ro,0.06,pool); // たまった水は、空を映す
	vec3 face=n;
#ifdef ELSE
	if(style==7) gem_ground(up,n,normalize((INV_VIEW_MATRIX*vec4(VIEW,0.0)).xyz),R,h-sea,eco.r,dist,rocky,game_time,col,ro,glow,face); // 水晶の星: 土も草もない
#endif
	ALBEDO=col; METALLIC=metal; ROUGHNESS=mix(ro,0.35,beach*smoothstep(sea+1.2,sea+0.2,h)); SPECULAR=mix(0.2,0.5,step(ro,0.7)); // 濡れた砂は光る
	float bh=(fine*mix(0.02,0.05,rocky)+relief+g1.b*0.07*rocky+grain*0.004)*smoothstep(70.0,8.0,dist)+mid*mix(0.35,1.1,rocky)*smoothstep(700.0,100.0,dist)*smoothstep(15.0,100.0,dist)+rocky*(g2.b*0.55*smoothstep(260.0,30.0,dist)+(g3.b*(1.0-0.75*wall)+bed*0.6*wall)*3.2*smoothstep(1500.0,250.0,dist)*smoothstep(12.0,60.0,dist)); // 大きな起伏は近くで消す。模様の画素が引き伸ばされて、斜めの日で黒い角ばった斑点になる
	bh*=1.0-pool; bh-=0.5*split*tread*smoothstep(300.0,60.0,dist);
	bh+=ab; if(style>0) bh*=1.0-0.6*smoothstep(8.0,120.0,dist);
	bh*=1.0-0.9*smoothstep(0.0,0.25,snow)*(1.0-0.6*rocky); // 雪面はなめらか。細かな凹凸を付けると斜めの日でざらつく
	if(dunes>0.5){ // 砂漠: 風紋と、砂丘の明暗
		float rp=sin(dot(lp,vec3(0.9,0.3,0.5))*3.2+mid*9.0+big*30.0); float flat_k=(1.0-rocky)*smoothstep(160.0,12.0,dist);
		bh+=rp*0.13*flat_k; ALBEDO*=1.0+0.13*rp*flat_k; ALBEDO*=mix(0.82,1.12,smoothstep(0.35,0.65,dot(tri(lp*0.004),w)));
	}
	vec3 sv=normalize((VIEW_MATRIX*vec4(mat3(MODEL_MATRIX)*air_sun,0.0)).xyz);
	if(style==7){ // 日がかすめるだけの丘の面では、劈開面も日を拾わない。拾うと、影の網目が点々に出る
		NORMAL=normalize((VIEW_MATRIX*vec4(mat3(MODEL_MATRIX)*face,0.0)).xyz); NORMAL=normalize(NORMAL-sv*max(dot(NORMAL,sv)-max(dot(n,air_sun),0.0)*4.0,0.0)*step(-0.12,dot(up,air_sun)));
	} else { vec3 bare=NORMAL; NORMAL=bump(NORMAL,VERTEX,bh); if(earthly>0.0) NORMAL=graze(bare,NORMAL,sv); } // 地球だけ。ほかの星では、低い日が拾う割れ目が岩肌の見どころ
	EMISSION=glow;
	vec3 wild=ALBEDO; float field=earth*(1.0-0.3*rocky)*(1.0-max(icy,sandy)); float orbit=smoothstep(1100.0,2600.0,dist); // 宇宙から見る街は、真円の色面ではなく、縁のほつれた淡い染み
	for(int i=0;i<city_n;i++){
		float cd=distance(up,city_c[i])*R;
		float cr=city_r[i]+12.0;
		if(cd<cr){ // 街区グリッドの道路(CELL=34m)
			vec3 bt=cross(city_t[i],city_c[i]); float k=R/dot(up,city_c[i]);
			vec2 g=vec2(dot(up,city_t[i]),dot(up,bt))*k;
			vec2 e=abs(fract(g/34.0)-0.5)*34.0; float m=min(e.x,e.y);
			float aa=max(0.15,dist*0.0015); float in_c=smoothstep(cr,cr-16.0-120.0*orbit*(1.0-earth),cd+(big-0.5)*260.0*orbit*(1.0-earth));
			float own=0.0, wild_k=step(300.0,tile_px)*smoothstep(0.42,0.66,cd/cr+(big-0.5)*0.12), track=0.0; // wild_k: 街の外れ。敷石は道ばただけになり、あいだに元の地面が残る / track: 舗装も切れて、草の生えた土の道になる
			if(earth>0.5){ // 地球の街の縁は、円でも線でもなく、まだらに野へほどける。own: 街らしさ。1 街なか 〜 0 野
				vec2 fs=vec2(textureSize(fringe,0)), fuv=clamp(g/city_s[i]+0.5,0.004,0.996); fuv.x=(city_m[i]+fuv.x)*fs.y/fs.x; vec3 fm=textureLod(fringe,fuv,0.0).rgb; own=fm.r;
				float plot=(fm.g-0.5)*16.0+(patch_n-0.5)*2.6+(mid-0.5)*1.6; if(plot>-1.0){ // 畑と空き地: 0 青い作物 / 1 実った麦 / 2 すいた土 / 3 踏み固めた空き地
					float code=floor(texelFetch(fringe,ivec2(fuv*fs),0).b*255.0+0.5), kind=floor(code/64.0), a1=(mod(code,64.0)+0.5)/64.0*3.14159265; float row=abs(fract(dot(g,vec2(-sin(a1),cos(a1)))/1.3+(fine-0.5)*0.12)-0.5)*2.0;
					vec3 soil=vec3(0.105,0.068,0.040)*(0.6+0.5*fine+0.4*grain), leaf=kind<0.5?vec3(0.060,0.115,0.026):vec3(0.270,0.195,0.075); float thick=(kind<1.5?smoothstep(0.75,0.35,row+(grain-0.5)*0.5):0.0)*smoothstep(0.25,0.5,g1.r*0.5+patch_n*0.6);
					vec3 till=kind>2.5?vec3(0.185,0.155,0.112)*(0.55+0.5*fine+0.4*grain):mix(soil*(1.0-0.3*row),leaf*(0.6+0.45*fine+0.4*grain),mix(kind<1.5?0.62:0.0,thick,smoothstep(160.0,40.0,dist)));
					float k2=smoothstep(-0.6,0.9,plot+(fine-0.5)*1.4)*smoothstep(sea+2.0,sea+4.0,h)*(1.0-smoothstep(0.3,0.6,rocky))*(1.0-snow)*(kind>2.5?0.8:0.92); ALBEDO=mix(ALBEDO,till,k2); wild=mix(wild,till,k2); field*=1.0-k2;
				}
				float loose=own+((patch_n-0.5)*0.9+(mid-0.5)*0.6+(fine-0.5)*0.2)*smoothstep(0.02,0.35,own); wild_k=smoothstep(0.86,0.42,loose); track=smoothstep(0.42,0.12,loose);
			}
			in_c*=mix(1.0,smoothstep(sea+1.0,sea+2.0,h)*(1.0-smoothstep(0.35,0.7,rocky)),step(300.0,tile_px));
			float seen=smoothstep(2500.0,800.0,dist); float marks=smoothstep(500.0,150.0,dist); // 遠くでは道の網目が点々に化けるので、ならした色にする
			// 道の作りは街ごと・通りごとに違う: 大通り(中央に帯) / ふつうの通り / 路地(細い)。街によって、版を継いだ道・石畳・土の道
			float st=city_k[i]; vec2 cls=fract(sin(vec2(floor(g.x/34.0),floor(g.y/34.0)+57.0)*12.9898+st*311.7)*43758.5453);
			float plain=(1.0-lanes)*step(road_glow,0.01); float dirt=plain*step(0.67,st); float cob=plain*step(0.34,st)*step(st,0.67); float slab=lanes*step(0.5,st);
			vec2 ev=e-mix(vec2(3.6),vec2(3.0),step(0.72,cls)); bool xs=ev.x<ev.y; float c1=xs?cls.x:cls.y; float along=xs?g.y:g.x; float cross_d=max(e.x,e.y);
			dirt=max(dirt,track); marks*=1.0-smoothstep(0.1,0.4,track); float d=min(ev.x,ev.y)+dirt*((patch_n-0.5)*3.0+(fine-0.5)*0.8); float wd=m-5.0; // wd: 歩道の外の縁までの距離
			if(city_m[i]>-0.5){ // 実在の街の道の形 (world/streets.png): 中心線へのずれ、交差点までの距離、道の向きと幅
				vec2 ts=vec2(textureSize(streets,0))/tile_px; vec2 gm=g; // 地図は tile_px の升を並べた一枚。一辺が city_s m
				vec2 tuv=(vec2(mod(city_m[i],ts.x),floor(city_m[i]/ts.x))+clamp(gm/city_s[i]+0.5,0.002,0.998))/ts;
				vec3 sm=textureLod(streets,tuv,0.0).rgb; vec2 off=(sm.rg-0.5)*32.0; float code=floor(texelFetch(streets,ivec2(tuv*ts*tile_px),0).a*255.0+0.5); // ずれと交差点までの距離はなめらかに、向きと幅は補間せずに読む
				float kind=floor(code/64.0); float hw=kind<0.5?2.8:(kind<1.5?3.6:5.0); m=length(off); d=m-hw*(1.0-0.3*track)+dirt*((patch_n-0.5)*2.0+(fine-0.5)*0.8); wd=d-1.4; c1=kind>1.5?0.1:(kind<0.5?0.9:0.5);
				float a2=(mod(code,64.0)+0.5)/64.0*3.14159265; along=dot(gm,vec2(cos(a2),sin(a2))); cross_d=sm.b*32.0-1.4; // 交差点の手前に横断歩道
			}
			float worn=track*max(smoothstep(0.45,0.75,g1.r*0.6+patch_n*0.5)*0.75,smoothstep(0.75,0.35,m)*0.65); // 土の道には草が入り込み、わだちの間に筋が残る
			float rd=mix(0.3*(1.0-wild_k),smoothstep(aa,-aa,d)*(1.0-worn),seen)*in_c; float paved=mix(1.0,smoothstep(9.0,3.0,wd+(patch_n-0.5)*6.0)*0.8*(1.0-track),wild_k*seen)*(1.0-wild_k*(1.0-seen));
			vec3 rl=lin(road); rl*=1.0/(1.0+1.6*dot(rl,rl)); vec3 rc=rl*(0.55+0.45*fine+0.6*grain); // 白い道も、日なたで飛ばない明るさに収める
			float near_k=smoothstep(60.0,10.0,dist);
			rc=mix(rc,rc*1.9+0.03,slab); rc*=1.0-0.45*slab*near_k*smoothstep(0.485,0.5,abs(fract(along/5.0)-0.5));
			vec2 cq=vec2(along,m)/0.55; cq.x+=0.5*floor(cq.y); vec2 cf=abs(fract(cq)-0.5);
			rc*=mix(1.0,(0.78+0.44*fract(sin(dot(floor(cq),vec2(12.9,78.2)))*43758.5))*(1.0-0.5*smoothstep(0.36,0.48,max(cf.x,cf.y))),cob*near_k);
			rc=mix(rc,mix(rl*vec3(0.85,0.72,0.55),vec3(0.16,0.115,0.07),track)*(0.5+0.5*fine+0.5*grain)*(1.0-0.35*smoothstep(0.45,0.15,abs(m-1.6))),dirt);
			rc=mix(rc,vec3(0.62),marks*lanes*step(abs(m),0.09)*step(0.45,fract(along*0.22))*step(6.0,cross_d)*step(0.22,c1));
			float ave=step(c1,0.22)*marks*step(9.0,cross_d)*(1.0-dirt); // 大通り: 中央に植え込み(古い文明では色の違う敷石)の帯
			rc=mix(rc,mix(rl*0.5,vec3(0.07,0.11,0.05)*(0.6+0.8*grain),lanes*earth),ave*smoothstep(0.6,0.5,m)); rc=mix(rc,vec3(0.62),ave*lanes*step(abs(m-0.85),0.06));
			rc=mix(rc,vec3(0.3,0.13,0.1)*(0.7+0.5*grain),marks*lanes*step(0.22,c1)*step(c1,0.45)*step(8.0,cross_d)*smoothstep(2.5,2.6,m)*step(m,3.45)); // 自転車の通る帯
			float zb=marks*lanes*step(4.6,cross_d)*step(cross_d,7.4)*step(d,-0.6); rc=mix(rc,vec3(0.6),zb*step(0.5,fract(m*0.95)));
			ALBEDO=mix(ALBEDO,rc,rd); NORMAL=normalize(mix(NORMAL,normalize((VIEW_MATRIX*vec4(mat3(MODEL_MATRIX)*n,0.0)).xyz),max(rd*0.7,in_c*0.85*paved))); // 街の中は平らな敷石。下の芝や小石の凹凸を出さない
			vec2 pv=abs(fract(g/0.6)-0.5); float pj=smoothstep(0.44,0.48,max(pv.x,pv.y))*smoothstep(50.0,10.0,dist);
			ALBEDO=mix(ALBEDO,(rl*0.9+0.08)*(0.7+0.5*grain)*(1.0-0.45*pj)*(1.0-0.5*smoothstep(0.25,0.05,abs(d-0.15))),smoothstep(aa,-aa,wd)*(1.0-rd)*(1.0-dirt)*in_c*seen);
			float yard=paved*in_c*(1.0-rd)*mix(0.7,max(smoothstep(-aa,aa,wd),dirt),seen); // 街区の中は敷石の広場。芝を残すと、枯れ草の帯ではペンキをこぼしたように見える
			vec2 sl=abs(fract(g/1.2)-0.5); float sj=smoothstep(0.45,0.49,max(sl.x,sl.y))*smoothstep(70.0,12.0,dist);
			ALBEDO=mix(ALBEDO,min(lin(road)*0.5+0.14,vec3(0.27))*(0.72+0.3*grain+0.25*fine)*(1.0-0.35*sj)*(1.0-0.22*smoothstep(0.55,0.8,patch_n)),yard); field*=1.0-max(rd,yard); // 明るい道の文明でも、敷石は白飛びさせない
			EMISSION+=road_line*road_glow*smoothstep(0.35+aa,0.35,abs(d+0.2))*in_c*seen;
			ALBEDO=mix(ALBEDO,wild,orbit*0.86);
		}
	}
	if(wreck_n>0){ // 壊した跡: 道も地面も砕けて粉をかぶり、かすれる。模様はどの跡でも同じなので、一度だけ読む
		float worn=smoothstep(0.35,0.65,dot(tri(lp*0.11),w)), crack=smoothstep(mix(0.03,0.012,field),0.0,abs(dot(tri(lp*0.33),w)-0.5))*smoothstep(90.0,10.0,dist)*(1.0-0.9*max(icy*earth,sandy))*(1.0-0.55*field); int last=-1;
		vec3 dust=mix(mix(mix(vec3(0.118,0.102,0.084),vec3(0.07,0.046,0.024),field),vec3(0.27,0.185,0.095),sandy),vec3(0.28,0.305,0.35),icy*earth); // 地球の砂と雪は、砕けてもその色のまま。草地 (field) は、焦げた草と土の茶色で、ひびは細く薄い
		for(int i=0;i<wreck_n;i++){
			float s=smoothstep(1.1,0.5,distance(up,wreck_c[i])*R/wreck_r[i]+(mid-0.5)*0.5); if(s<=0.0) continue;
			bool safe=false; if(wreck_k[i]!=0) for(int j=0;j<city_n;j++) if((wreck_k[i]&(1<<j))!=0&&distance(up,city_c[j])*R<city_w[j]) safe=true;
			if(safe) continue;
			ALBEDO=mix(ALBEDO,dust*(0.55+0.5*fine+0.45*grain),s*(0.3+0.6*worn)*(1.0-0.3*field)); ALBEDO*=1.0-0.65*crack*s; EMISSION*=1.0-s*0.9;
			if(wreck_m[i]>0) last=i;
		}
		if(last>=0){ // 浅い跡が重なる所では、新しいものだけを刻む。跡の数だけ計算すると重い
			vec3 at=wreck_c[last], gx=normalize(cross(at,vec3(0.31,0.8,0.52))), gy=cross(at,gx); vec3 soil=ALBEDO; vec2 tip=gash(wreck_m[last],vec2(dot(up,gx),dot(up,gy))*R,wreck_r[last],mid,fine,grain,dist,soil);
			ALBEDO=soil; NORMAL=normalize(NORMAL-(VIEW_MATRIX*vec4(mat3(MODEL_MATRIX)*(gx*tip.x+gy*tip.y),0.0)).xyz);
		}
	}
	float burnt=0.0; for(int i=0;i<dent_n;i++){ // 焼け跡
		if(dent_k[i]!=0&&spared(dent_k[i],up)) continue;
		float q=distance(up,dent[i].xyz)*R/dent[i].w+(mid-0.5)*0.5;
		float s=max(smoothstep(1.7,0.75,q),rocky*smoothstep(1.45,1.15,q))*smoothstep(0.0,0.05,dent_d[i]/dent[i].w); // 穴ができる間に焦げ、埋まりきる間に消える
		ALBEDO=mix(ALBEDO,vec3(0.034,0.029,0.026)*(0.6+fine*0.5+grain*0.3)*mix(1.0,0.45+0.8*g2.b,rocky),s*0.97); SPECULAR*=1.0-s; burnt=max(burnt,s); EMISSION*=1.0-s;
	}
	if(trench_near(up,R)){ // 一直線の溝: 底は焼け、壁は割れたての土と岩がむき出しになる
		vec2 cut; float hot, s=trench_burn(up,R,(mid-0.5)*0.5,hot,cut); if(s>0.0){ // 帯の端の、焼けていない所では、色を混ぜる計算をしない
			vec3 raw=mix(vec3(0.034,0.029,0.026)*(0.6+fine*0.5+grain*0.3),mix(c_rock,vec3(0.16,0.12,0.09),0.5)*(0.35+0.5*fine+0.3*grain),clamp(rocky*0.8,0.0,0.8));
			if(earth>0.5){ // 地球: 草の地面は、上が湿った茶色の土、下へ行くほど石まじり。砂と雪 (sandy、icy) は、奥までその色のまま
				sandy=max(sandy,smoothstep(sea+3.6,sea+1.4,h+cut.y*max(1.0-cut.x*cut.x,0.0)));
				float q=cut.x+(mid-0.5)*0.5+(patch_n-0.5)*0.45+(g2.b-0.5)*0.3+(fine-0.5)*0.12, low=clamp(1.0-q*q,0.0,1.0); // 層の境も縁も、大小の模様を重ねて崩す
				vec3 crust=mix(mix(vec3(0.036,0.021,0.011),vec3(0.27,0.185,0.095),sandy),vec3(0.33,0.38,0.46),icy), under=mix(mix(vec3(0.105,0.074,0.046),vec3(0.19,0.128,0.066),sandy),vec3(0.21,0.26,0.34),icy);
				float gravel=smoothstep(0.62,0.72,g1.g*0.55+g2.b*0.25+min(low,0.8)*0.4)*(1.0-0.8*max(icy,sandy));
				vec3 soil=mix(mix(crust,under,smoothstep(0.25,0.6,low)),vec3(0.2,0.185,0.16),gravel)*(0.45+0.55*fine+0.45*grain)*mix(1.0,0.5,smoothstep(0.75,1.0,low)*(1.0-0.6*icy));
				float turfy=smoothstep(0.86,0.96,q)*smoothstep(1.2,1.05,q)*smoothstep(0.52,0.62,patch_n)*(1.0-max(icy,sandy)); // 縁から垂れる、草のついた土の塊
				raw=mix(soil,vec3(0.045,0.055,0.018)*(0.35+1.1*g1.r),turfy); float clod=icy*smoothstep(0.5,0.58,g2.b*0.5+patch_n*0.5-(cut.x-1.25)*0.35); s=max(s*smoothstep(1.35,1.0,q),clod*smoothstep(0.0,0.3,s)); // 外へは、こぼれた土だけ。草は残る。雪は、掘り出された塊が縁に散る
				NORMAL=normalize(mix(NORMAL,normalize((VIEW_MATRIX*vec4(mat3(MODEL_MATRIX)*n,0.0)).xyz),0.75*s)); // 土は岩よりなめらか。岩の凹凸のままだと、日がかすめる壁が黒い点々になる
			}
			ALBEDO=mix(ALBEDO,raw,s*0.97); SPECULAR*=1.0-s; burnt=max(burnt,s); EMISSION*=1.0-s;
			EMISSION+=mix(vec3(0.16,0.008,0.001),vec3(0.55,0.09,0.012),hot)*hot*(0.08+1.5*fine*fine)*0.08*step(R+sea,length(lp)); // 放たれた熱が、暗い赤へ冷めていく。水の中では残らない
		}
	}
	ALBEDO*=1.0-0.3*wetness; ROUGHNESS=mix(ROUGHNESS,0.3,wetness*0.8); // 雨に濡れた地面は暗く、光る
	FOG=haze_to(dist,normalize((INV_VIEW_MATRIX*vec4(-VIEW,0.0)).xyz));
	ALBEDO=enc(ALBEDO); EMISSION=enc(EMISSION);
}
