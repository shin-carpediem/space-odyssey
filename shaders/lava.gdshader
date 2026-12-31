shader_type spatial;
render_mode cull_back;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "dent.gdshaderinc"
#include "cellar.gdshaderinc"
// 火山を流れる溶岩 (world/lava.gd)。冷えて黒く固まった皮が、割れながらゆっくり流される。割れ目と先端だけが赤く、灯りは足さずに、それ自体が光る
// 山ぜんたいをこれ一つで描く。UV.x 流れの縁から内へ何 m か (外は負) / UV.y 熱さ。湖は 2、古い流れの跡は 0 / UV2.x 赤い筋の中心から横へ何 m か、UV2.y 流れに沿って何 m か。頂点の色は岩。a は雪、緑みは苔
uniform sampler2D tex:repeat_enable,filter_linear_mipmap; uniform sampler2D ground:repeat_enable,filter_linear_mipmap_anisotropic; global uniform float earthly;
uniform bool vivid=true; uniform float fresh=0.0; // fresh: 割れ口なら 1
varying vec3 p; varying vec3 n; varying vec3 way;
void vertex(){ p=VERTEX; n=NORMAL; vec3 w=vec3(VERTEX.x,0.0,VERTEX.z)/max(length(VERTEX.xz),1.0)*smoothstep(1.9,1.3,UV.y); way=w-n*dot(w,n); if(dent_n>0) VERTEX+=dent_local(MODEL_MATRIX); }
// 皮の板 (x: 板の高さ、y: 割れ目までの近さ)。急な斜面でも引き伸びないよう、面の向く三方から貼る
vec2 plate(vec2 q){ float a=texture(tex,q*0.014).r, b=texture(tex,q*0.037+a*0.10).r; return vec2(a*0.4+b*0.6,min(abs(a-0.5)*1.6,abs(b-0.5)*0.9+0.010)); }
vec2 crust(vec3 q,vec3 w){ vec2 o=vec2(0.0); if(w.x>0.02) o+=plate(q.zy)*w.x; if(w.y>0.02) o+=plate(q.xz+vec2(31.0,7.0))*w.y; if(w.z>0.02) o+=plate(q.xy+vec2(11.0,53.0))*w.z; return o; }
float stone(vec3 q,vec3 w){ return texture(ground,q.zy).b*w.x+texture(ground,q.xz).b*w.y+texture(ground,q.xy).b*w.z; }
// 湖に浮く、大きな黒い皮の板。ゆっくり動いて、境目が開いたり閉じたりする (x: 境目までの近さ、y: 板ごとの値)
vec2 raft(vec2 q){
	vec2 g=floor(q), f=fract(q); float a=9.0, b=9.0, id=0.0;
	for(int i=-1;i<=1;i++) for(int j=-1;j<=1;j++){ vec2 o=vec2(float(i),float(j)); vec3 s=vec3(g+o,3.0); vec2 r=vec2(hash13(s),hash13(s+17.0)); float d=length(o+0.5+0.40*sin(game_time*0.045+6.2832*r)-f); if(d<a){ b=a; a=d; id=r.x; } else b=min(b,d); }
	return vec2(b-a,id);
}
void fragment(){
	vec2 uv=UV; vec4 skin=COLOR; if(fresh>0.0){ uv=vec2(-20.0,-inside(p)*0.01); skin=vec4(0.20,0.18,0.17,0.0); } // 技で欠けた所の中身は、冷えた黒い岩
	if(uv.y<-0.02){ // 山腹の洞窟の中 (-uv.y×100 が、入口から何 m 奥か)。なめらかな黒い岩を、自分の明かりだけで見せる
		float deep=-uv.y*100.0, dist=length(VERTEX), k=smoothstep(2.0,15.0,deep), close=smoothstep(16.0,4.0,dist); mat3 to=mat3(VIEW_MATRIX*MODEL_MATRIX); vec3 view=normalize(VIEW*to);
		float rope=1.0-abs(vnoise(vec3(p.x*0.30,p.y*0.95+vnoise(p*0.33)*2.4,p.z*0.30))*2.0-1.0); rope*=rope; float f=vnoise(p*1.7), ff=vnoise(p*7.0), fine=close>0.0?vnoise(p*31.0):0.5, flat_=smoothstep(0.75,0.92,n.y)*smoothstep(15.0,14.0,p.y); vec2 v=flat_>0.0?veins(p,f,ff):vec2(0.0,9.0);
		vec3 c=(1.0+0.9*fresh)*mix(vec3(0.040,0.034,0.030),vec3(0.18,0.155,0.15),smoothstep(6.0,24.0,deep))*mix(0.40+0.85*rope,0.75,smoothstep(0.75,0.92,n.y))*(0.25+0.65*f+0.85*ff)*(1.0-0.55*smoothstep(0.05,0.0,abs(vnoise(p*0.8+7.0)-0.5+(ff-0.5)*0.10))*(1.0-flat_))*mix(1.0,0.7+0.6*fine,close); float h=rope*0.42*(1.0-flat_)+f*0.16+ff*0.035+fine*0.008*close-smoothstep(0.5,0.0,v.y)*0.10*flat_;
		NORMAL=bump(NORMAL,VERTEX,h); vec3 N=normalize(NORMAL*to); vec3 e=c*cellar(p,N,view,deep)+sheen(p,normalize(n+0.42*(vec3(f,rope,1.0-f)-0.5)+0.10*(ff-0.5)),view)*(0.5+0.5*fine)*mix(0.45*rope,1.0,flat_)*smoothstep(26.0,34.0,deep);
		e+=(mix(vec3(0.55,0.030,0.003),vec3(2.2,0.42,0.045),v.x)*v.x+vec3(0.30,0.028,0.004)*exp(-v.y*2.6)*0.5)*flat_*(1.0-0.75*hush)*(1.0-0.97*swept(p))*smoothstep(26.0,36.0,deep);
		ALBEDO=enc(c*(1.0-k)); EMISSION=enc(e*k); ROUGHNESS=0.9; SPECULAR=0.0; AO=1.0-k;
	} else {
	float dist=length(VERTEX), near=smoothstep(45.0,5.0,dist), mid=smoothstep(260.0,30.0,dist), heat=clamp(uv.y,0.0,1.0), live=smoothstep(0.03,0.2,uv.y), lake=smoothstep(1.2,1.9,uv.y), day=smoothstep(-0.1,0.3,dot(sky_up,air_sun)); vec3 w=pow(abs(n),vec3(8.0)); w/=w.x+w.y+w.z;
	float rag=0.0, grain=0.5; if(uv.x>-4.0){ grain=stone(p*0.11,w); rag=(texture(tex,p.xz*0.035+p.y*0.02).r-0.5)*5.0+(grain-0.5)*1.4; } float in_=uv.x>-4.0?smoothstep(-0.5,0.4,uv.x+rag*0.55):0.0; // 縁はちぎれて、焦げた岩へなじむ
	float wet=smoothstep(0.003,0.10,skin.g-max(skin.r,skin.b)); vec3 c=dec(mix(skin.rgb,vec3(0.15,0.14,0.125),wet)), glow=vec3(0.0); float h=0.0, ro=0.95;
	float burnt=0.0; // 洞窟の口のまわり。冷えて固まった黒い溶岩が、ちぎれた縁で山肌へなじむ
	if(route[0].w>0.0){ float d=distance(p,route[0].xyz); if(d<16.0){ float k=(d-7.5)*0.42+(texture(tex,p.zy*0.045).r-0.5)*6.0; burnt=k<-2.1?1.0:k>2.5?0.0:smoothstep(1.0,-0.6,k+(fbm(p*0.9)-0.5)*3.0); } }
	if(in_<1.0&&burnt<1.0){ // 岩。surface.gdshader の岩と同じ見え方
		float f=fbm(p*2.4), ff=fbm(p*9.0), fg=near>0.0?fbm(p*38.0):0.5, cr=mid>0.0?smoothstep(0.025,0.0,abs(fbm(p*1.7+5.0)+(ff-0.5)*0.12-0.5)):0.0;
		c*=mix(0.55,1.35,f)*mix(1.0,0.75+0.5*ff,mid)*mix(1.0,0.7+0.6*fg,near)*(1.0-0.4*cr*mid); h=(f*0.12+ff*0.04-cr*0.03)*mid+fg*0.012*near;
		float blot=texture(tex,p.xz*0.06+p.y*0.03).r*0.55+f*0.45; float green=wet*smoothstep(0.62-0.30*wet,0.80-0.24*wet,blot+(ff-0.5)*0.25); c=mix(c,vec3(0.017,0.029,0.008)*mix(0.45,1.7,ff),green*0.85); // 苔。谷すじに固まる
		float s=smoothstep(0.4,0.6,skin.a+((f-0.5)*0.4+(ff-0.5)*0.25)*mid); c=mix(c,vec3(0.80,0.86,0.95)*mix(0.86,1.06,f),s); h*=1.0-0.75*s;
		float e=dot(sky_up,air_sun), dark=smoothstep(0.05,-0.25,e); c=mix(c,vec3(dot(c,vec3(0.25,0.55,0.2)))*mix(vec3(1.12,1.0,0.88),vec3(0.92,1.0,1.1),dark),earthly*(0.65*smoothstep(0.36,0.08,e)+0.15*dark));
	}
	if(burnt>0.0){ vec2 k=crust(p*1.7,w); float fine=stone(p*0.41,w), gap=smoothstep(0.035,0.004,k.y); c=mix(c,vec3(0.0105,0.0092,0.0090)*mix(0.45,1.9,k.x*0.6+fine*0.4)*(1.0-0.75*gap),burnt); h=mix(h,k.x*0.45-gap*0.16+fine*0.05,burnt); ro=mix(ro,0.72,burnt); }
	if(in_>0.0){
		float t=game_time*0.09, t0=fract(t), t1=fract(t+0.5); vec3 go=way*mix(0.25,1.3,heat)*7.0; // 模様を少しずつ流し、二枚を交互に見せて、つなぎ目を隠す
		vec2 k=mix(crust(p-go*(t0-0.5),w),crust(p-go*(t1-0.5)+37.0,w),abs(t0*2.0-1.0)); float fine=near>0.0?stone(p*0.41,w):0.5;
		float edge=smoothstep(3.0,0.8,uv.x+rag*0.3)*(1.0-lake), body=smoothstep(0.0,3.0,uv.x+rag*0.3)*in_; float open=(mix(0.004,0.040,heat*heat)+0.010*edge)*mix(1.5,1.0,day)*(0.7+0.6*grain), px=length(fwidth(p))*0.012; // 中腹は黒い皮が大半。赤は、火口の下と、先端と、縁の割れ目に集まる
		if(lake>0.0){ vec2 z=p.xz*0.105, bend=vec2(texture(tex,p.xz*0.017).r,texture(tex,p.zx*0.017+0.4).r)-0.5; vec2 r=raft(z+bend*1.5); float wide=0.3+1.5*smoothstep(0.35,0.65,texture(tex,p.xz*0.008+game_time*0.0006).r);
			k=mix(k,vec2(k.x*0.5+r.y*0.5,min(r.x*0.55+(grain-0.5)*0.02,k.y*2.2+0.03)),lake); open=mix(open,0.030*wide,lake); }
		float crack=smoothstep(open+px,open*0.25,k.y)*open/(open+px*0.6); // 遠くで割れ目が画素より細くなる分は、色は変えずに明るさだけを下げる。離れても赤い筋に見える
		float hot=0.45+0.65*heat+0.25*edge+0.5*(k.x-0.5)+0.25*(fine-0.5)*near;
		vec3 fire=mix(vec3(0.9,0.05,0.004),vec3(2.8,0.50,0.035),smoothstep(0.35,0.95,hot))+vec3(1.3,1.0,0.22)*smoothstep(0.85,1.2,hot);
		glow=(fire*crack+vec3(0.75,0.045,0.004)*heat*smoothstep(open*4.0+0.02,open*0.5,k.y)*mix(0.32,0.11,day)*(0.4+1.2*grain))*body*live; // 割れ目のまわりだけ、皮ごしにも赤い
		vec3 skin=vec3(0.0056,0.0050,0.0050)*mix(0.5,1.9,k.x*0.5+grain*0.5)*mix(1.0,0.45+1.1*fine,near)*(1.0-0.8*crack);
		c=mix(c,skin,in_); ro=mix(ro,0.62+0.3*grain,in_); h=mix(h,(k.x*0.5-crack*0.2)*mid+grain*0.22*mid+fine*0.05*near,in_);
	}
	if(live>0.0&&in_>0.0&&abs(UV2.x)<8.0&&fwidth(UV2.x)<3.0*length(fwidth(p))){ // 途切れない赤い筋。火口から先端まで、ゆっくり下る。離れても一画素より細くならないので、流れている山と分かる。横の距離が急に飛ぶ所は、別の筋の左右の変わり目なので描かない
		float bits=texture(tex,vec2(UV2.x*0.05,UV2.y*0.045-game_time*0.045)).r*0.6+texture(tex,vec2(UV2.x*0.16+0.3,UV2.y*0.12-game_time*0.10)).r*0.4; float s=abs(UV2.x+(texture(tex,vec2(UV2.y*0.013,0.37)).r-0.5)*3.0+(texture(tex,vec2(UV2.y*0.06-game_time*0.004,0.71)).r-0.5)*0.5);
		float px=fwidth(UV2.x)*0.7, wide=max(0.45+0.35*smoothstep(0.35,0.65,bits),px), v=smoothstep(wide+px,wide*0.3,s)*in_*(1.0-lake)*live;
		glow=mix(glow,mix(vec3(1.0,0.075,0.005),vec3(2.6,0.46,0.030),smoothstep(0.36,0.66,bits+0.10*heat))*mix(1.0,0.72+0.7*texture(tex,p.xz*0.31+p.y*0.2).r,near),v)+vec3(0.75,0.05,0.005)*exp(-s*1.5)*0.20*in_*(1.0-lake)*live;
	}
	if(uv.x<0.5&&uv.x>-10.0) glow+=vec3(0.95,0.115,0.014)*(0.03+4.0*c)*(0.35+0.45*heat)*live*exp(min(uv.x,0.0)*0.42)*smoothstep(-10.0,-5.0,uv.x)*(1.0-in_)*mix(1.1,0.03,day); // 流れに近い岩ほど、赤く照らされる
	ALBEDO=enc(c); ROUGHNESS=ro; SPECULAR=mix(0.4,0.2,in_); EMISSION=enc(glow); vec3 bare=NORMAL; NORMAL=bump(NORMAL,VERTEX,h); if(earthly>0.0) NORMAL=graze(bare,NORMAL,(VIEW_MATRIX*vec4(air_sun,0.0)).xyz);
	}
}
