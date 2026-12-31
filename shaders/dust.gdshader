shader_type spatial;
render_mode blend_mix,depth_draw_never,cull_disabled,vertex_lighting,fog_disabled;
// 溝に沿って立つ土煙 (life/assault.gd の _haze)。こちらを向く板に、4つの形を焼いた絵 (life/dust.py) を貼る。日の当たり方は角でだけ求め、遠くの分も白くかすませない
// 目の前の板は、画面いっぱいを何枚も塗って重く、地面との境に硬い線も出る。奥行きが near の間でなめらかに薄くし、それより近ければ角を一点につぶして、まったく塗らない
uniform vec2 near=vec2(14.0,45.0); uniform vec3 col:source_color=vec3(1.0); uniform float hot=0.0; /* 1 なら、放った光の熱が残る */ uniform sampler2D tex:source_color,filter_linear_mipmap,repeat_disable;
global uniform vec3 sky_up; global uniform vec3 air_sun;
varying vec2 ember; // 放った光の残りの熱 (1 から、寿命 6.5 秒のうちの約 4.7 秒で 0 へ) / 板の下ほど 1。煙の下側を内から照らす。昼はほとんど見せない
void vertex(){
	float old=min(INSTANCE_CUSTOM.y/0.72,1.0); ember=vec2(hot*(1.0-old*old)*mix(0.08,1.0,smoothstep(0.1,-0.1,dot(sky_up,air_sun))),UV.y);
	float a=INSTANCE_CUSTOM.x, i=min(floor(INSTANCE_CUSTOM.z*4.0),3.0); UV=UV*0.5+0.5*vec2(mod(i,2.0),floor(i*0.5));
	mat4 m=mat4(vec4(normalize(INV_VIEW_MATRIX[0].xyz),0.0),vec4(normalize(INV_VIEW_MATRIX[1].xyz),0.0),vec4(normalize(INV_VIEW_MATRIX[2].xyz),0.0),MODEL_MATRIX[3]);
	float seen=smoothstep(near.x,near.y,-(VIEW_MATRIX*MODEL_MATRIX[3]).z); COLOR.a*=seen;
	VERTEX=seen>0.0?mat3(vec3(cos(a),-sin(a),0.0),vec3(sin(a),cos(a),0.0),vec3(0.0,0.0,1.0))*(VERTEX*length(MODEL_MATRIX[0].xyz)):vec3(0.0);
	MODELVIEW_MATRIX=VIEW_MATRIX*m; MODELVIEW_NORMAL_MATRIX=mat3(MODELVIEW_MATRIX);
}
void fragment(){ vec4 t=texture(tex,UV); ALBEDO=col*t.rgb*COLOR.rgb; ALPHA=t.a*COLOR.a;
	EMISSION=mix(vec3(0.3,0.02,0.004),vec3(0.9,0.24,0.045),ember.x)*ember.x*ember.y*ember.y*t.rgb; }
