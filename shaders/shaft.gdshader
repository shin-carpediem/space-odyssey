shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,fog_disabled,shadows_disabled;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "canyon.gdshaderinc"
// 天井の裂け目から落ちる光の帯に浮く、砂ぼこり。COLOR.a が 1 なら帯そのもの (薄い面を重ねる)、0 なら一粒ずつ。壁が吸うと壁へ寄り、吐くと押し返される
uniform float tide=0.0; // 壁へ寄った量 (m)
global uniform float game_time; varying vec3 p; varying float far;
void vertex(){
	p=VERTEX; if(COLOR.a<0.5){ vec3 s=COLOR.rgb; p.y=2.8+fract((p.y-2.8)/12.0-game_time*(0.006+0.012*s.x))*12.0; p.x+=sin(game_time*0.21*(0.5+s.y)+s.z*40.0)*0.5; } // 粒は、ゆっくり舞い降りる
	float near=smoothstep(16.0,1.0,p.z+66.0); p.z-=tide*near; p.x-=(p.x+21.0)*0.05*tide*near; VERTEX=p; vec4 q=MODELVIEW_MATRIX*vec4(p,1.0);
	if(COLOR.a<0.5){ far=smoothstep(0.6,2.5,-q.z); q.xy+=(UV-0.5)*(0.018+0.03*COLOR.r); }
	else far=smoothstep(1.0,6.0,-q.z);
	POSITION=PROJECTION_MATRIX*q; // 一度でも書くなら、どの頂点でも書く
}
void fragment(){
	vec3 sun=shaftlight(); float a;
	if(COLOR.a<0.5) a=smoothstep(0.5,0.1,length(UV-0.5))*(0.05+0.95*beam(p,0.8))*0.55;
	else { vec3 q=p+SUN*game_time*0.05+vec3(0.0,0.0,tide*0.7); float s=0.275+0.10*sin(UV.x*19.0+COLOR.r*31.0+UV.y*1.3)+0.07*sin(UV.x*33.0-COLOR.r*17.0-UV.y*0.9)+vnoise(q*vec3(0.55,0.35,0.55))*0.75; float x=abs(UV.x*2.0-1.0); a=pow(max(1.0-x*x,0.0),2.0)*smoothstep(-64.8,-58.5,p.z)*smoothstep(14.2,10.0,p.y)*smoothstep(0.0,0.10,UV.y)*smoothstep(1.0,0.55,UV.y)*s*s*0.115; }
	ALBEDO=enc_add(sun*a*far);
}
