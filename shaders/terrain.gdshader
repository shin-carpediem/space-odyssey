shader_type spatial;
#include "fog.gdshaderinc"
#include "bump.gdshaderinc"
#include "sigil.gdshaderinc"
uniform vec3 c_low; uniform vec3 c_mid; uniform vec3 c_high; uniform vec3 c_rock;
uniform float R; uniform float amp; uniform float sea=-1e9; uniform float lava=0.0;
uniform float earth=0.0; uniform vec3 sun_l; uniform float dunes=0.0; uniform float frost=0.0;
uniform int city_n=0; uniform vec3 city_c[24]; uniform vec3 city_t[24];
uniform float lanes=0.0; uniform vec3 road=vec3(0.3); uniform vec3 road_line=vec3(0.0); uniform float road_glow=0.0;
uniform int crater_n=0; uniform vec3 crater_c[16]; uniform float crater_r[16];
uniform int wreck_n=0; uniform vec3 wreck_c[16]; uniform float wreck_r[16];
global uniform float game_time; global uniform float wetness;
uniform vec3 sig_c; uniform vec4 sig=vec4(0.0); // 地面に描く魔法陣。中心(星の座標)と (半径, 描かれ具合, 濃さ, 模様の種)。半径 0 で出さない
uniform sampler2D tex: repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 lp; varying vec3 ln;
void vertex(){ lp=VERTEX; ln=NORMAL;
	// 宇宙から見る星は丸い。離れるほど起伏を海面(なければ基準の半径)へ寄せ、山は陰影としてだけ残す
	float far=smoothstep(R*1.25,R*3.0,length(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz));
	float base=R+(sea>-1e8?sea:0.0); float l=length(VERTEX); VERTEX*=(base+(l-base)*mix(1.0,0.3,far))/l;
}
vec3 lin(vec3 c){ return pow(c,vec3(1.75)); } // 画面で見える色 → 計算用の色
vec3 tri(vec3 p){ return vec3(texture(tex,p.yz).r,texture(tex,p.zx).r,texture(tex,p.xy).r); }
void fragment(){
	vec3 up=normalize(lp); vec3 n=normalize(ln);
	vec3 w=pow(abs(n),vec3(4.0)); w/=w.x+w.y+w.z;
	float dist=length(VERTEX);
	vec3 a=tri(lp*0.21), b=tri(lp*0.017), c=tri(lp*0.0013);
	float fine=mix(dot(a,w),0.5,smoothstep(40.0,250.0,dist));
	float mid=dot(b,w), big=dot(c,w);
	float h=length(lp)-R; float t=h/amp+(mid-0.5)*0.12+(big-0.5)*0.35;
	float slope=1.0-dot(n,up);
	float grain=mix(dot(tri(lp*1.7),w),0.5,smoothstep(6.0,40.0,dist));
	float patch_n=dot(tri(lp*0.055),w); float snow=0.0;
	vec3 col=mix(lin(c_low),lin(c_mid),smoothstep(0.02,0.14,t));
	col=mix(col,lin(c_high),smoothstep(0.55,0.8,t));
	snow=smoothstep(0.55,0.8,t)*step(0.8,min(c_high.r,min(c_high.g,c_high.b))); // 高みの色が白い星では、そこは雪。むらも凹凸も淡くする
	float rocky=smoothstep(0.1,0.32,slope+(mid-0.5)*0.2+(fine-0.5)*0.05); // 境目は広くぼかす。細かな模様で切ると、斜面に岩の色がごま塩に散る
	float strata=mix(texture(tex,vec2(h*0.045+(mid-0.5)*0.14,0.3)).r,fine,0.35); // 地層の帯。うねらせすぎると木目に見える
	col=mix(col,lin(c_rock)*mix(1.0,0.45+1.1*strata,0.8),rocky);
	col=mix(col,col*mix(vec3(0.62,0.66,0.74),vec3(1.25,1.1,0.9),smoothstep(0.3,0.7,big+(patch_n-0.5)*0.6)),rocky*0.75); // 岩肌の色むら: 冷たい陰の色から、日に焼けた色まで
	col=mix(col,col*(sea>-1e8?vec3(0.62,0.72,0.5):vec3(0.72)),smoothstep(0.42,0.78,patch_n)*(1.0-rocky)*(sea>-1e8?0.7:0.45)); // 植生や湿りのむら
	if(sea>-1e8&&lava<0.5){ // 草地の色むら: 枯れ色の帯と、濃い緑の茂み
		float veg=(1.0-rocky)*smoothstep(0.75,0.5,t);
		col=mix(col,col*vec3(1.14,1.02,0.6),veg*smoothstep(0.52,0.72,dot(tri(lp*0.0061),w))*0.6);
		col=mix(col,col*vec3(0.55,0.72,0.5),veg*smoothstep(0.5,0.3,mid)*0.6);
	}
	if(earth>0.5){ // 緯度による気候帯
		float lat=abs(up.y)+(big-0.5)*0.25;
		float dry=smoothstep(0.2,0.3,lat)*smoothstep(0.56,0.46,lat)*smoothstep(0.44,0.56,texture(tex,lp.xz*0.00021).r+(big-0.5)*0.3);
		col=mix(col,vec3(0.55,0.36,0.17),dry*smoothstep(0.7,0.4,t));
		float cap=smoothstep(0.86,0.93,lat); snow=max(snow,cap); col=mix(col,vec3(0.8,0.84,0.9),snow); rocky*=1.0-cap; // 極地の雪は岩肌も覆う。岩の凹凸を残すと、低い日でまだらに光る
	}
	float beach=0.0;
	if(sea>-1e8&&lava<0.5&&earth>0.5){ beach=smoothstep(sea+3.6,sea+1.4,h+(mid-0.5)*2.5)*(1.0-rocky); col=mix(col,vec3(0.34,0.28,0.18),beach); } // 波打ち際の砂浜
	col*=mix((0.35+0.75*fine+0.55*mid+0.25*(big-0.5))*(0.55+0.9*grain),0.5+0.16*fine+0.22*mid+0.12*grain,smoothstep(0.0,0.3,snow)*(1.0-0.6*rocky)); // 雪はむらが淡い
	if(sea>-1e8) col*=mix(0.5,1.0,smoothstep(sea-3.0,sea+1.5,h));
	if(sea>-1e8&&lava<0.5) col*=mix(0.72,1.06,smoothstep(0.42,0.6,texture(tex,(lp.xz+lp.y*0.37)*0.00045+game_time*0.0012).r)); // 流れる雲の影
	float top=max(col.r,max(col.g,col.b)); col*=1.0/(1.0+mix(1.2,2.2,snow)*top*top); // 明るい土や枯れ草も、日なたで白く飛ばない明るさに収める
	ALBEDO=col; ROUGHNESS=mix(0.95,0.35,beach*smoothstep(sea+1.2,sea+0.2,h)); SPECULAR=0.2; // 濡れた砂は光る
	float bh=(fine*mix(0.035,0.09,rocky)+grain*0.012)*smoothstep(70.0,8.0,dist)+mid*mix(0.35,1.1,rocky)*smoothstep(700.0,100.0,dist)*smoothstep(15.0,100.0,dist)+strata*rocky*0.4*smoothstep(400.0,50.0,dist)*smoothstep(8.0,50.0,dist); // 大きな起伏は近くで消す。模様の画素が引き伸ばされて、斜めの日で黒い角ばった斑点になる
	bh*=1.0-0.9*smoothstep(0.0,0.25,max(snow,frost))*(1.0-0.6*rocky); // 雪面はなめらか。細かな凹凸を付けると斜めの日でざらつく
	if(dunes>0.5){ // 砂漠: 風紋と、砂丘の明暗
		float rp=sin(dot(lp,vec3(0.9,0.3,0.5))*3.2+mid*9.0+big*30.0); float flat_k=(1.0-rocky)*smoothstep(160.0,12.0,dist);
		bh+=rp*0.13*flat_k; ALBEDO*=1.0+0.13*rp*flat_k; ALBEDO*=mix(0.82,1.12,smoothstep(0.35,0.65,dot(tri(lp*0.004),w)));
	}
	NORMAL=bump(NORMAL,VERTEX,bh);
	EMISSION=vec3(1.0,0.25,0.04)*lava*smoothstep(0.06,-0.02,t)*3.0*mid;
	vec3 wild=ALBEDO; float orbit=smoothstep(1500.0,6000.0,dist); // 宇宙から見る街は、真円の色面ではなく、縁のほつれた淡い染み
	for(int i=0;i<city_n;i++){
		float cd=distance(up,city_c[i])*R;
		if(cd<262.0){ // 街区グリッドの道路(CELL=34m)
			vec3 bt=cross(city_t[i],city_c[i]); float k=R/dot(up,city_c[i]);
			vec2 g=vec2(dot(up,city_t[i]),dot(up,bt))*k;
			vec2 e=abs(fract(g/34.0)-0.5)*34.0; float m=min(e.x,e.y);
			float aa=max(0.15,dist*0.0015); float in_c=smoothstep(262.0,246.0-120.0*orbit,cd+(big-0.5)*260.0*orbit);
			float seen=smoothstep(2500.0,800.0,dist); float marks=smoothstep(500.0,150.0,dist); // 遠くでは道の網目が点々に化けるので、ならした色にする
			float rd=mix(0.3,smoothstep(3.6+aa,3.6-aa,m),seen)*in_c;
			vec3 rl=lin(road); rl*=1.0/(1.0+1.6*dot(rl,rl)); vec3 rc=rl*(0.55+0.45*fine+0.6*grain); // 白い道も、日なたで飛ばない明るさに収める
			rc=mix(rc,vec3(0.62),marks*lanes*step(abs(m),0.09)*step(0.45,fract((e.x<e.y?g.y:g.x)*0.22))*step(6.0,max(e.x,e.y)));
			float zb=marks*lanes*step(4.6,max(e.x,e.y))*step(max(e.x,e.y),7.4)*step(m,3.0); rc=mix(rc,vec3(0.6),zb*step(0.5,fract(m*0.95)));
			ALBEDO=mix(ALBEDO,rc,rd); NORMAL=normalize(mix(NORMAL,normalize((VIEW_MATRIX*vec4(mat3(MODEL_MATRIX)*n,0.0)).xyz),rd*0.7));
			vec2 pv=abs(fract(g/0.6)-0.5); float pj=smoothstep(0.44,0.48,max(pv.x,pv.y))*smoothstep(50.0,10.0,dist);
			ALBEDO=mix(ALBEDO,(rl*0.9+0.08)*(0.7+0.5*grain)*(1.0-0.45*pj)*(1.0-0.5*smoothstep(0.25,0.05,abs(m-3.75))),smoothstep(5.0+aa,5.0-aa,m)*(1.0-rd)*in_c*seen);
			float yard=in_c*(1.0-rd)*mix(0.7,smoothstep(5.0-aa,5.0+aa,m),seen); // 街区の中は敷石の広場。芝を残すと、枯れ草の帯ではペンキをこぼしたように見える
			vec2 sl=abs(fract(g/1.2)-0.5); float sj=smoothstep(0.45,0.49,max(sl.x,sl.y))*smoothstep(70.0,12.0,dist);
			ALBEDO=mix(ALBEDO,min(lin(road)*0.5+0.14,vec3(0.27))*(0.72+0.3*grain+0.25*fine)*(1.0-0.35*sj)*(1.0-0.22*smoothstep(0.55,0.8,patch_n)),yard); // 明るい道の文明でも、敷石は白飛びさせない
			EMISSION+=road_line*road_glow*smoothstep(0.35+aa,0.35,abs(m-3.4))*in_c*seen;
			ALBEDO=mix(ALBEDO,wild,orbit*0.5);
		}
	}
	for(int i=0;i<wreck_n;i++){ // 壊した跡: 道も地面も砕けて粉をかぶり、かすれる
		float s=smoothstep(1.1,0.5,distance(up,wreck_c[i])*R/wreck_r[i]+(mid-0.5)*0.5);
		float worn=smoothstep(0.35,0.65,dot(tri(lp*0.11),w)), crack=smoothstep(0.03,0.0,abs(dot(tri(lp*0.33),w)-0.5))*smoothstep(90.0,10.0,dist);
		ALBEDO=mix(ALBEDO,vec3(0.2,0.185,0.17)*(0.55+0.5*fine+0.45*grain),s*(0.3+0.6*worn)); ALBEDO*=1.0-0.65*crack*s; EMISSION*=1.0-s*0.9;
	}
	for(int i=0;i<crater_n;i++){ // 焼け跡
		float q=distance(up,crater_c[i])*R/crater_r[i]+(mid-0.5)*0.5;
		float s=smoothstep(1.7,0.75,q);
		ALBEDO=mix(ALBEDO,vec3(0.055,0.045,0.04)*(0.6+fine*0.5+grain*0.3),s*0.94); EMISSION*=1.0-s;
	}
	if(frost>0.5){ // 雪面のきらめき: 歩くと粒がまたたく
		ALBEDO*=vec3(0.6,0.65,0.72); // 雪は白飛びしないよう抑え、陰に青みを残す
		vec3 cell=floor(lp*22.0); float gh=fract(sin(dot(cell,vec3(12.9898,78.233,37.719)))*43758.5453);
		float tw=pow(max(sin(gh*60.0+dot(VIEW,vec3(1.0,2.0,3.0))*22.0),0.0),40.0)*step(0.6,gh);
		EMISSION+=vec3(0.75,0.88,1.0)*tw*0.9*smoothstep(45.0,4.0,dist)*(1.0-rocky);
	}
	ALBEDO*=1.0-0.3*wetness; ROUGHNESS=mix(ROUGHNESS,0.3,wetness*0.8); // 雨に濡れた地面は暗く、光る
	FOG=haze(dist);
	if(sig.x>0.0){ // 再生の陣。板ではなく地面そのものに描くので、起伏に沿い、空を覆わない
		vec3 n0=normalize(sig_c),ax=normalize(cross(n0,vec3(0.3,1.0,0.2))),d=lp-sig_c; vec2 q=vec2(dot(d,ax),dot(d,cross(n0,ax)))/sig.x;
		vec2 g=sigil(q,8,sig.w,sig.y,TIME); EMISSION+=vec3(0.3,1.0,0.65)*(g.x*1.5+g.y*0.15)*sig.z*step(length(q),1.05);
	}
	EMISSION+=far_sun(ALBEDO,up,sun_l,dist);
	ALBEDO=enc(ALBEDO); EMISSION=enc(EMISSION);
}
