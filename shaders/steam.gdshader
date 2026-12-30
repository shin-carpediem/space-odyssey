shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,skip_vertex_transform,shadows_disabled; // 灯りを受ける描き方は、灯りの組み合わせごとに組み立て直され、初めて見る時に画面が止まる。明るさは下で決める
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
// 煙突から立ちのぼる蒸気。街じゅうの煙突を一度に描く。こちらを向く板 (x は左右 -1〜1、y は根もとからの高さ 0〜1) に、昇りながらほどける雲を描く
global uniform float game_time; global uniform vec3 sky_col; global uniform vec3 sky_up; global uniform vec3 air_sun;
varying float id; varying float far; varying vec2 at;
void vertex(){
	id=float(INSTANCE_ID)*3.7; vec3 o=(MODELVIEW_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz; vec3 up=normalize((MODELVIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz); vec3 east=normalize((MODELVIEW_MATRIX*vec4(1.0,0.0,0.0,0.0)).xyz);
	at=VERTEX.xy; float y=at.y; far=smoothstep(800.0,250.0,-o.z); float tall=(22.0+9.0*fract(id*0.61))*mix(0.35,1.0,far); // 遠くでは短く薄く。空から見て、白い棒の並びにならない
	vec3 v=o+up*y*tall+east*y*y*(9.0+2.0*sin(game_time*0.3+id))+normalize(cross(up,-o))*at.x*(1.3+7.5*y); if(far<=0.0||length(MODEL_MATRIX[1].xyz)<0.5) v=o; // 遠くと、壊れた建物の煙突では描かない
	POSITION=PROJECTION_MATRIX*vec4(v,1.0); VERTEX=v;
}
void fragment(){
	float t=game_time; float w=1.3+7.5*at.y; vec3 q=vec3(at.x*w*0.35,at.y*7.0-t*0.55,id); // 太さに合わせて模様を取るので、上ほど雲のかたまりが大きく見える
	float n=vnoise(q)*0.55+vnoise(q*2.3+vec3(0.0,-t*0.35,4.0))*0.3+vnoise(q*5.1)*0.15;
	float a=smoothstep(1.0,0.2,abs(at.x))*smoothstep(0.0,0.04,at.y)*smoothstep(1.0,0.25,at.y)*smoothstep(0.22+0.3*at.y,0.6+0.25*at.y,n+0.12);
	float high=dot(sky_up,air_sun); vec3 lit=sky_col*0.8+vec3(0.72,0.66,0.57)*smoothstep(-0.05,0.20,high); // 空の光と、透ける日。昼でも白く飛ばず、雲のかたまりが見える明るさ
	ALBEDO=enc(vec3(0.68,0.62,0.55)*(0.55+0.8*n))*lit; ALPHA=a*0.8*far*smoothstep(2.0,12.0,-VERTEX.z);
}
