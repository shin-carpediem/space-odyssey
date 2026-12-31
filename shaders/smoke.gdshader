shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,skip_vertex_transform,shadows_disabled;
#include "screen.gdshaderinc"
// 火口から立つ煙 (world/lava.gd)。こちらを向く板が、昇りながら太って風に流れ、薄れて消える。根もとの下側だけ、溶岩に照らされて赤い
global uniform float game_time; global uniform vec3 sky_col; global uniform vec3 sky_up; global uniform vec3 air_sun; uniform sampler2D tex:repeat_enable,filter_linear_mipmap;
uniform sampler2D depth_tex:hint_depth_texture,filter_nearest; uniform float tall=300.0; uniform float wide=1.0; uniform float pale=0.0; uniform float glow=1.0; uniform float root=0.0; // glow: 溶岩に照らされる赤み。0 なら、滝の霧と泉の湯気。root: 泉の水面の半径 (0 なら滝)。水面じゅうから立って一本に集まり、時々だけ高く上がる。頂点の色の a が 0 の板は、滝の霧にかかる虹。pale: 雪や海に触れて立つ、白い湯気
varying float id; varying float high; varying float full; varying float under; varying float bow;
void vertex(){
	bow=1.0-COLOR.a; float low=pale*glow; float wet=pale-low; float gush=root>0.0?smoothstep(0.25,0.8,sin(game_time*0.09)):1.0; float lift=tall*mix(0.34,1.0,gush); float go=fract(COLOR.r+game_time*mix(mix(0.011,0.045,low),0.016,wet)); id=COLOR.b*37.0; high=go; vec3 v0=VERTEX+vec3(cos(id*3.0),0.0,sin(id*3.0))*(9.0*wide*(1.0+go*1.5)+root*sqrt(fract(id*7.3))*(1.0-smoothstep(0.0,0.45,go))); v0.y+=pow(go,mix(mix(0.8,1.7,low),1.25,wet))*lift; v0.x+=go*go*tall*mix(0.42,0.75,wet)+sin(go*7.0+game_time*0.05)*7.0*go*wide; v0.z+=sin(go*5.0+id)*9.0*go*wide;
	vec3 v=(MODELVIEW_MATRIX*vec4(v0,1.0)).xyz; float dist=length(v); vec3 up=normalize((MODELVIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz), side=normalize(cross(up,-v)); vec3 top=normalize(cross(-normalize(v),side));
	float r=(13.0+44.0*pow(go,0.75))*wide; full=smoothstep(0.0,0.07,go)*smoothstep(1.0,mix(0.45,0.25,low),go)*smoothstep(20.0*wide,70.0*wide,dist)*mix(1.0,(1.0-go)*mix(1.0,1.35,gush*step(0.1,root)),wet); full*=mix(mix(0.35,1.0,smoothstep(100.0,350.0,dist)),1.0,glow); if(dist>1500.0&&COLOR.g>0.5) full=0.0; // 霧は、近くでは薄れて滝を隠さない。遠くでは半分の枚数
	if(bow>0.5){ // 日を背にして見る時だけかかる。低い日ほど濃い
		vec3 sunv=(VIEW_MATRIX*vec4(air_sun,0.0)).xyz; float noon=dot(sky_up,air_sun); v=(MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz; dist=length(v); side=normalize(cross(up,-v)); top=up; r=tall;
		full=smoothstep(-0.05,-0.55,dot(v/dist,sunv))*smoothstep(0.02,0.15,noon)*smoothstep(0.85,0.6,noon)*smoothstep(90.0,220.0,dist);
	}
	if(dist>1500.0&&bow<0.5) r*=1.25; if(full<=0.0) r=0.0; v+=(side*UV.x+top*UV.y)*r; under=UV.y; POSITION=PROJECTION_MATRIX*vec4(v,1.0); VERTEX=v;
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
	float night=1.0-day; vec3 ash=mix(vec3(0.10,0.092,0.09),vec3(0.30,0.285,0.28),smoothstep(0.0,0.6,high))*(0.55+0.9*a)*(0.8+0.25*under)*mix(0.38,1.0,day);
	vec3 c=ash*(sky_col*0.8+vec3(1.0,0.93,0.84)*day)+vec3(0.95,0.17,0.025)*smoothstep(mix(0.17,0.24,day),0.01,high)*(0.55-0.45*under)*(0.35+a)*mix(1.3,0.25,day);
	c=mix(c,vec3(0.50,0.52,0.54)*(0.6+0.7*a)*mix(1.3,1.0,glow)*(sky_col*0.8+vec3(1.0,0.95,0.88)*day+(1.0-glow)*vec3(0.075,0.09,0.12)*night)+glow*vec3(0.55,0.09,0.012)*smoothstep(0.30,0.0,high)*mix(1.0,0.12,day),pale);
	float alpha=puff*full*mix(0.62,mix(0.46,0.42,glow),pale)*smoothstep(0.0,mix(2.0+12.0*wide,mix(7.0,2.0,glow),pale),gap);
	if(bow>0.5){ float k=(r-0.79)/0.20; // 内が紫、外が赤
		c=clamp(vec3(smoothstep(0.45,0.85,k)+0.35*smoothstep(0.22,0.0,k),smoothstep(0.15,0.45,k)*smoothstep(0.95,0.6,k),smoothstep(0.55,0.2,k)),0.0,1.0)*0.9+0.12;
		alpha=full*0.36*smoothstep(0.0,0.3,k)*smoothstep(1.0,0.7,k)*smoothstep(-0.55,0.35,UV.y+0.12*UV.x)*smoothstep(0.15,0.75,a+0.15*UV.y)*smoothstep(0.0,12.0,gap); }
	ALBEDO=enc(c); ALPHA=alpha;
}
