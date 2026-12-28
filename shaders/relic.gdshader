shader_type spatial;
render_mode cull_back;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
// 地球の古代遺構の石。壁の内側は surface.gdshader の石積みと同じ、冷たく無傷の石。壁の外だけが風雨にさらされて、色が抜け、角が欠け、雨だれが垂れ、北と足もとと目地から苔が這う
uniform vec4 base:source_color; uniform float hall; uniform float roof; uniform vec3 north; uniform float wet=0.5; uniform sampler2D ground:repeat_enable,filter_linear_mipmap_anisotropic; // 石室の半径と高さ / 遺構の座標で見た北 / その土地の湿り気
varying vec3 p; varying vec3 n;
void vertex(){ p=VERTEX; n=NORMAL; }
float seam(float x,float w){ return smoothstep(w,w*0.35,0.5-abs(fract(x)-0.5)); }
void fragment(){
	vec3 c=dec(base.rgb); vec3 a=abs(n); vec2 q=a.y>max(a.x,a.z)?p.xz:(a.x>a.z?p.zy:p.xy);
	float dist=length(VERTEX); float near=smoothstep(45.0,5.0,dist), mid=smoothstep(260.0,30.0,dist);
	vec4 t1=texture(ground,q*0.41), t2=texture(ground,q.yx*0.083+0.37); // 割れた岩と土の質感 (world/ground.py)
	float r=length(p.xz); float open=max(smoothstep(hall+1.6,hall+3.4,r),step(roof+2.5,p.y)); // 外にさらされているか
	vec2 qw=q+(t2.bg-0.45)*0.14*open; // 目地は長い年月で波打つ
	float v=qw.y/0.8; float row=floor(v); float u=qw.x/1.7+0.5*mod(row,2.0)+hash13(vec3(row,2.0,1.0))*0.2; float id=hash13(vec3(floor(u),row,9.0));
	vec3 col=vec3(0.0); float h=0.0;
	if(open<1.0){
		float g=fbm(p*0.9), f=fbm(p*5.0); float s=max(seam(u,0.022),seam(v,0.045));
		col=c*(0.78+0.4*id)*mix(0.75,1.15,g)*mix(1.0,0.7+0.6*f,mid)*(1.0-0.5*s*mid); h=(f*0.035-s*0.05)*mid;
	}
	if(open>0.0){
		float grit=t1.b*0.65+t1.g*0.35, wide=t2.b; float big=vnoise(p*0.21+7.0)*0.65+vnoise(p*0.63)*0.35;
		float flat_up=smoothstep(0.45,0.9,n.y), wall=1.0-abs(n.y); float eave=smoothstep(hall+11.5,hall+9.0,r)*step(p.y,roof)*step(1.0,p.y); // 軒の下は雨が当たらない
		vec2 e=vec2((0.5-abs(fract(u)-0.5))*1.7,(0.5-abs(fract(v)-0.5))*0.8); float em=min(e.x,e.y);
		float chip=smoothstep(0.0,0.07,wide*0.34+t1.b*0.16+id*0.10-0.20-em*0.9-length(e)*0.22); // 石の角ほど欠ける
		float gap=smoothstep(0.045,0.008,em-(grit-0.45)*0.07); // 目地は痩せて、溝が開く
		vec3 w=mix(vec3(0.062,0.062,0.065),vec3(0.205,0.198,0.180),smoothstep(0.25,0.75,big*0.6+wide*0.4))*(0.68+0.55*id)*(0.35+1.25*grit); // 日と雨で抜けた灰色
		w=mix(w,w*1.35+0.014,chip*0.8); w*=1.0-0.6*gap*mid;
		// 雨だれ: 上の角から下へ伝う黒ずみと、にじんだ石灰
		float run=vnoise(vec3(p.x*2.1,p.y*0.06,p.z*2.1))*0.55+vnoise(vec3(p.x*8.0,p.y*0.16,p.z*8.0))*0.45; float fade=smoothstep(0.2,0.7,vnoise(vec3(p.x*0.6,p.y*0.22,p.z*0.6)));
		w=mix(w,w*0.20,smoothstep(0.47,0.68,run+(grit-0.45)*0.16)*wall*(0.35+0.65*fade)*(1.0-0.45*eave)); w=mix(w,vec3(0.20,0.195,0.175)*(0.4+1.1*grit),smoothstep(0.36,0.20,run-(grit-0.45)*0.22)*wall*0.42*(1.0-fade));
		// 地衣: 粒の寄り集まった淡い染み。まれに橙
		float li=vnoise(p*2.3+11.0)*0.45+grit*0.55; w=mix(w,mix(vec3(0.175,0.185,0.14),vec3(0.20,0.12,0.035),smoothstep(0.68,0.78,vnoise(p*0.7+5.0)))*(0.35+1.1*t1.g),smoothstep(0.56,0.74,li)*0.6*mix(1.0,0.3,eave));
		// 苔: 上を向く面、北、足もと、目地。湿った土地ほど厚い
		float low=smoothstep(8.0,-0.5,p.y)*wall; float cover=flat_up*(0.20+0.42*smoothstep(0.40,0.0,em))+max(dot(n,north),0.0)*0.45+low*0.52+gap*0.34+wet*0.42-eave*0.42+(big-0.5)*1.5+(vnoise(p*2.1+4.0)-0.5)*0.8+(vnoise(p*6.5)-0.5)*0.5+(grit-0.45)*0.45-0.72;
		float m=smoothstep(0.0,0.3,cover); float tuft=vnoise(p*31.0)*0.5*near+t1.r*0.5+0.25*(1.0-near);
		vec3 green=mix(vec3(0.014,0.022,0.007),mix(vec3(0.066,0.088,0.022),vec3(0.105,0.094,0.032),smoothstep(0.45,0.7,vnoise(p*0.5+2.0))),tuft*(0.7+0.6*big)); w=mix(w,green,m*0.94);
		w=mix(w,vec3(0.075,0.052,0.030)*(0.3+1.2*t1.a),flat_up*eave*smoothstep(0.40,0.62,big+(wide-0.45)*0.6)*0.8); // 軒の下に吹きだまった土と枯れ葉
		float hw=mix((grit*0.055+wide*0.05-gap*0.07-chip*0.07)*mid,(0.03+tuft*0.03)*mid,m*0.8);
		col=mix(col,w,open); h=mix(h,hw,open);
	}
	ALBEDO=enc(col); METALLIC=0.1*(1.0-open); ROUGHNESS=mix(0.9,0.96,open); SPECULAR=mix(0.4,0.2,open);
	NORMAL=bump(NORMAL,VERTEX,h);
}
