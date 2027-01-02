shader_type spatial;
render_mode unshaded,cull_disabled,skip_vertex_transform,shadows_disabled,fog_disabled; // 灯りを受ける描き方は、初めて見る時に画面が止まる
#include "screen.gdshaderinc"
// 自然遺産の上を舞う鳥の大群 (world/flock.gd)。一羽は三角二枚。VERTEX は場所ではなく、群れの中での [先頭からの順 0〜1, 芯からの遠さ 0〜1, 芯のまわりの角]。飛ぶ道はここで決める
global uniform float game_time; global uniform vec3 sky_col;
const float HIGH=500.0; const float FALL=0.035; // HIGH: 群れの高さ。FALL: 群れを離れ、真下の地面へらせんで下りる鳥の割合
vec3 spine(float a,float t){ float r=188.0+56.0*sin(a*2.0+t*0.13); return vec3(cos(a)*r+34.0*sin(t*0.031),HIGH+70.0*sin(a+t*0.11)+22.0*sin(t*0.047),sin(a)*r+34.0*cos(t*0.037)); }
vec3 path(vec3 q,float t){
	if(q.x<FALL){ float go=fract(q.x/FALL+0.05*sin(q.x/FALL*40.0)+t*0.012); float a=t*0.11+go*19.0; return mix(spine(a,t),vec3(cos(a),0.0,sin(a))*24.0+vec3(0.0,16.0,0.0),smoothstep(0.0,1.0,go))+vec3(cos(q.z),sin(q.z*2.0),sin(q.z))*q.y*(38.0-26.0*go); }
	float s=(q.x-FALL)/(1.0-FALL); float x=2.0*s-1.0; s=0.5+0.5*x*(1.0+0.34*pow(abs(x),7.0)*(1.0+0.75*sin(q.z*37.0+q.y*61.0))); // 帯の両端は、鳥がまばらに伸びて消える
	s+=(0.062*sin(s*12.0+t*0.21)+0.014*sin(s*31.0-t*0.37+1.0))*(1.0-x*x*x*x); // 帯に沿って鳥を寄せる。寄った所は影のように濃く、あいだは薄い。数は増やさない
	float a=t*0.11-s*2.5; float w=158.0*pow(sin(3.1416*clamp(s*0.70+0.15,0.004,0.996)),0.7)*(0.55+0.45*sin(s*7.0+t*0.33)); // 帯のように平たい切り口。よじれて、細く見える所と、濃く重なる所が動いていく
	vec2 e=vec2(cos(q.z),sin(q.z))*q.y; e.x+=0.30*sin(e.x*4.5+s*9.0+t*0.29)*(1.0-e.x*e.x); e*=vec2(w,w*0.30*(1.0-0.5*abs(e.x)));
	float turn=s*3.4+t*0.23; e=mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)))*e;
	return spine(a,t)+vec3(cos(a),0.0,sin(a))*e.x+vec3(0.0,e.y,0.0)+vec3(sin(q.z*91.0),sin(q.z*57.0+q.y*40.0),sin(q.y*83.0+q.z*23.0))*9.0*(0.35+q.y); // 一羽ずつの散らばり。縁を布のように見せない
}
varying float haze;
void vertex(){
	float t=game_time; vec3 p=path(VERTEX,t); vec3 v=(MODELVIEW_MATRIX*vec4(p,1.0)).xyz; float d=length(v); haze=1.0-exp(-d*0.00008); // 空の霧をそのまま受けると、遠くで空の色に溶けて見えなくなる。霞むのは、その二割ほど
	vec3 go=normalize(path(VERTEX,t+0.25)-p); vec3 wing=normalize(cross(go,vec3(0.0,1.0,0.0))); wing=normalize(wing-vec3(0.0,0.35,0.0)); vec3 back=cross(wing,go); // 内へ傾いて回る
	float dot_px=d*2.0/(abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y); float size=max(1.2,dot_px*2.2); // ウェブの描き方では、縦の符号が逆になる。 遠くても、一羽が点として残る
	mat3 eye=transpose(mat3(MODELVIEW_MATRIX)); float flat_on=smoothstep(1.0,2.5,dot_px*4.0/1.2); wing=mix(wing,normalize(eye[0]),flat_on); go=mix(go,normalize(eye[1]),flat_on); // 真横から見た鳥は厚みがなく、点にもならずに消える。遠くでは、こちらを向く影にする
	size*=smoothstep(3800.0,2800.0,d)*smoothstep(0.0,0.2,sin((t-30.0)*0.0261799)); // 空の高みからは見えない。2分舞っては、2分いない。一羽ずつが8秒かけて大きくなり、また小さくなって消える。一巡りの 240 秒は、game_time が戻る 3600 秒を割り切る
	float flap=sin(t*9.0+VERTEX.z*31.0)*smoothstep(-0.5,0.4,sin(t*0.7+VERTEX.y*40.0)); // 羽ばたきと滑空
	p+=(wing*UV.x+go*UV.y+back*abs(UV.x)*flap*0.55)*size; v=(MODELVIEW_MATRIX*vec4(p,1.0)).xyz; POSITION=PROJECTION_MATRIX*vec4(v,1.0); VERTEX=v;
}
void fragment(){ ALBEDO=enc(mix(vec3(0.018,0.020,0.026)+sky_col*0.03,sky_col*0.7,haze)); }
