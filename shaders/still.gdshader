shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;
#include "noise.gdshaderinc"
// 敵が抜け出てくる裂け目。景色そのものが縦に引き伸ばされ、縁へ寄るほど色と光を失い、足もとから細く、底の知れない暗がりが立ちのぼる。
// 縁取りも光もない。幅は変わらず、上へ伸びるだけ。UV.x が高さ(0 下 1 上)、UV.y が幅
uniform vec3 col; uniform float pull=0.0; uniform float rise=0.0; uniform float aspect=5.0; uniform float seed=0.0; // pull 景色の歪み, rise 暗がりの伸びた高さ
uniform sampler2D view:hint_screen_texture,filter_linear,repeat_disable; uniform sampler2D depth_tex:hint_depth_texture,filter_nearest;
varying vec3 tall; varying vec3 wide;
void vertex(){ tall=(MODELVIEW_MATRIX*vec4(1.0,0.0,0.0,0.0)).xyz; wide=(MODELVIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz; }
vec2 look(vec3 v,mat4 proj){ vec4 c=proj*vec4(v,1.0); return clamp(c.xy/c.w*0.5+0.5,0.002,0.998); }
void fragment(){
	float y=UV.x, x=(UV.y-0.5)*2.0; const float foot=0.055; // foot: 地面の高さ
	float top=foot+0.86*rise; float q=clamp((y-foot)/max(top-foot,0.001),0.0,1.0);
	float mid=0.17*sin(y*2.9+seed)+0.06*sin(y*6.1+seed*2.0)-0.17*sin(foot*2.9+seed); // まっすぐでも左右対称でもない、ゆるい曲がり
	float thin=pow(1.0-q,0.45); float half_w=(0.105+0.03*sin(y*4.3+seed*3.0))*thin*step(0.001,rise);
	float side=abs(x-mid); float d=y<top?side-half_w:length(vec2(side,(y-top)*aspect)); d=max(d,0.0);
	float frame=smoothstep(1.0,0.3,abs(x))*smoothstep(1.0,0.78,y)*smoothstep(0.0,0.05,y)*pull;
	float hair=vnoise(vec3(x*11.0,y*0.7,seed))*0.6+vnoise(vec3(x*31.0,y*0.9,seed+5.0))*0.4; // 縦に長く引かれた筋
	float w=exp(-d*1.0)*frame, near=exp(-d*(1.1+2.2*hair))*frame, rim=exp(-d*11.0)*frame*step(0.001,rise); // 引き伸ばし・色抜け・陰り。外ほど広く、内ほど狭い
	// 縦にだけ引き伸ばす: 地平のあたりの景色が、上へ長く伸びる。伸びかたは所ごとに少し違う
	float reach=(y-foot-0.03)*w*(0.9+0.16*(vnoise(vec3(x*5.0,seed*7.0,1.0))-0.5)); vec3 from=VERTEX-tall*reach; vec2 at=look(from,PROJECTION_MATRIX);
	float z=texture(depth_tex,at).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	z=z*2.0-1.0;
#endif
	vec4 hit=INV_PROJECTION_MATRIX*vec4(at*2.0-1.0,z,1.0); float gap=(hit.z/hit.w-VERTEX.z)/length(tall);
	if(gap>-0.15&&gap<0.45) at=look(from+wide*(x<mid?0.6:-0.6),PROJECTION_MATRIX); // 出てくる敵は引き伸ばさず、その横の景色を使う
	vec3 c=texture(view,at).rgb; float g=dot(c,vec3(0.3,0.59,0.11));
	c=mix(c,vec3(g),smoothstep(0.05,0.5,near)); c=c*(1.0-0.62*near)*(1.0-0.6*rim)/(1.0+1.1*near*g); // 明るい景色ほど深く陰らせる。縁が白く残らないように
	c+=vec3(0.21,0.215,0.225)*near*(0.5+hair)*(1.0-rim)*(1.0-smoothstep(0.03,0.25,g)); // 夜は、色の抜けた灰色の靄として浮く
	// 中: 奥行きの読めない暗がり。目を凝らすと、奥でかすかな明るみが漂う。先へ行くほど景色に溶ける
	float in_=smoothstep(0.05+0.1*q,-0.05,side-half_w+0.1*q*(hair-0.5))*smoothstep(1.0,0.3,q)*step(0.001,rise); vec3 far=vec3((x-mid)*2.0+VIEW.x*3.0,y*aspect*0.5+VIEW.y*3.0,TIME*0.12+seed);
	vec3 deep=mix(vec3(0.5),col,0.35)*pow(fbm(far),3.0)*0.10;
	c=mix(c,deep,in_);
	ALBEDO=c; ALPHA=max(smoothstep(0.0,0.12,w),in_*pull);
}
