shader_type spatial;
render_mode cull_disabled;
// 人を乗せる大きな鳥の羽 (creatures/earth/raptor.py)。頂点の色は R=根もとから先まで (体の羽は 1 まで、風切羽は半分まで) G=ぬれ・つや B=薄い羽 A=一枚ごとの明るさ
#include "pelt.gdshaderinc"
global uniform float game_time;
uniform float wind=0.3; // 風に震える強さ。速く飛ぶほど大きい
varying float along; varying float tone;
void vertex(){
	gloss=COLOR.g; leafy=COLOR.b; along=COLOR.r*leafy; tone=COLOR.a; way=(MODELVIEW_MATRIX*vec4(TANGENT,0.0)).xyz;
	float ph=game_time*(9.0+4.0*wind)+COLOR.a*60.0; float gust=0.6+0.4*sin(game_time*1.7+VERTEX.z*9.0+VERTEX.x*5.0);
	VERTEX+=NORMAL*(sin(ph)+0.5*sin(ph*1.73+1.0))*along*along*0.0032*wind*gust;
}
void fragment(){
	vec4 t=texture(pelt,UV); if(leafy<0.5&&!FRONT_FACING) discard; // 羽だけ、裏も描く
	vec3 c=dec(t.rgb); float fine=smoothstep(9.0,2.5,length(VERTEX));
	if(leafy>0.5){
		float x=(1.0-UV.y)*float(textureSize(pelt,0).y)/96.0*2.0-1.0; float r=length(vec2(x,clamp((along-0.52)/0.48,0.0,1.0))); // 体の羽は先を丸く、縁は羽枝ごとに長さを変えて切る
		float lash=(along*96.0-abs(x)*18.0)+sign(x)*37.0+tone*91.0; float k=floor(lash); float slit=abs(fract(lash)-0.5)*2.0; // 羽枝の一本ずつ
		float split=fract(sin(floor(lash/7.0)*78.2+tone*40.0)*437.58); split=split*split*smoothstep(0.75,1.0,abs(fract(lash/7.0)-0.5)*2.0); // ところどころ、束ごとに割れる
		float full=1.0-(0.035*fract(sin(k*12.99)*437.58)+0.018*slit)*fine-0.13*split*smoothstep(0.3,0.9,r);
		if(along>0.03&&r>full||abs(x)>0.25+along*7.0) discard; // 根もとは細く。角を見せない
		c*=(0.74+0.42*tone)*mix(0.62,1.0,smoothstep(0.05,0.55,max(along,0.25)*1.6))*(1.0-0.07*slit*fine); // 前の羽に隠れる根もとは暗い
	}
	c=tame(c); float fr=pow(1.0-max(dot(NORMAL,VIEW),0.0),3.0); c=mix(c,c*1.3+0.01,fr*(1.0-gloss)*0.5);
	dye=c; ALBEDO=enc(c); ROUGHNESS=mix(rough,0.3,gloss); SPECULAR=0.3; if(leafy<0.5) NORMAL=bump(NORMAL,VERTEX,(dot(t.rgb,vec3(0.5))-0.5)*relief*(1.0-0.9*smoothstep(0.7,0.95,gloss))*smoothstep(25.0,4.0,length(VERTEX)));
}
