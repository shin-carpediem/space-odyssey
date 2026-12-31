shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,skip_vertex_transform,shadows_disabled;
#include "screen.gdshaderinc"
// 火口から立つ煙 (world/lava.gd)。こちらを向く板が、昇りながら太って風に流れ、薄れて消える。根もとの下側だけ、溶岩に照らされて赤い
global uniform float game_time; global uniform vec3 sky_col; global uniform vec3 sky_up; global uniform vec3 air_sun; uniform sampler2D tex:repeat_enable,filter_linear_mipmap;
uniform sampler2D depth_tex:hint_depth_texture,filter_nearest; uniform float tall=300.0; uniform float wide=1.0; uniform float pale=0.0; // pale: 雪や海に触れて立つ、白い湯気
varying float id; varying float high; varying float full; varying float under;
void vertex(){
	float go=fract(COLOR.r+game_time*mix(0.011,0.045,pale)); id=COLOR.b*37.0; high=go; vec3 v0=VERTEX+vec3(cos(id*3.0),0.0,sin(id*3.0))*9.0*wide*(1.0+go*1.5); v0.y+=pow(go,mix(0.8,1.7,pale))*tall; v0.x+=go*go*tall*0.42+sin(go*7.0+game_time*0.05)*7.0*go*wide; v0.z+=sin(go*5.0+id)*9.0*go*wide;
	vec3 v=(MODELVIEW_MATRIX*vec4(v0,1.0)).xyz; float dist=length(v); vec3 up=normalize((MODELVIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz), side=normalize(cross(up,-v)); vec3 top=normalize(cross(-normalize(v),side));
	float r=(13.0+44.0*pow(go,0.75))*wide; full=smoothstep(0.0,0.07,go)*smoothstep(1.0,mix(0.45,0.25,pale),go)*smoothstep(20.0*wide,70.0*wide,dist); if(dist>1500.0&&COLOR.g>0.5) full=0.0; // 遠くでは半分の枚数
	if(dist>1500.0) r*=1.25; if(full<=0.0) r=0.0; v+=(side*UV.x+top*UV.y)*r; under=UV.y; POSITION=PROJECTION_MATRIX*vec4(v,1.0); VERTEX=v;
}
void fragment(){
	float r=length(UV); if(r>1.0) discard;
	float z=texture(depth_tex,SCREEN_UV).r; float ndc=z;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ndc=z*2.0-1.0;
#endif
	vec4 b=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,ndc,1.0); float gap=z<=1e-7?1e6:VERTEX.z-b.z/b.w; // 山に触れる所は、線にならずやわらかく消える
	float t=game_time; float a=texture(tex,UV*0.11+vec2(id,-t*0.006)).r*0.6+texture(tex,UV*0.29+vec2(id*1.7+t*0.003,-t*0.014)).r*0.4;
	float puff=smoothstep(0.98,0.25,r+(a-0.5)*1.1); float day=smoothstep(-0.05,0.20,dot(sky_up,air_sun));
	vec3 ash=mix(vec3(0.10,0.092,0.09),vec3(0.30,0.285,0.28),smoothstep(0.0,0.6,high))*(0.55+0.9*a)*(0.8+0.25*under);
	vec3 c=ash*(sky_col*0.8+vec3(1.0,0.93,0.84)*day)+vec3(0.95,0.17,0.025)*smoothstep(0.24,0.0,high)*(0.55-0.35*under)*(0.35+a)*mix(1.0,0.25,day);
	c=mix(c,vec3(0.50,0.52,0.54)*(0.6+0.7*a)*(sky_col*0.8+vec3(1.0,0.95,0.88)*day)+vec3(0.55,0.09,0.012)*smoothstep(0.30,0.0,high)*mix(1.0,0.12,day),pale);
	ALBEDO=enc(c); ALPHA=puff*full*mix(0.62,0.42,pale)*smoothstep(0.0,mix(2.0+12.0*wide,2.0,pale),gap);
}
