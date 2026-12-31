shader_type spatial;
// 吹雪の粒: 目のまわりの箱を、粒が風で流れ、端から出ると反対の端へ戻る。動きはすべてここで解く (world/blizzard.gd)
// 近くの粒は狭い箱、遠くの粒は広い箱を回るので、近くは大きく速く、遠くは細かく多く見える
render_mode unshaded,skip_vertex_transform,blend_mix,depth_draw_never,cull_disabled,fog_disabled,shadows_disabled;
global uniform vec3 sky_up;
uniform vec3 wind=vec3(1.0,0.0,0.0); uniform vec3 moved; uniform float flow; uniform float amount=0.0; uniform vec3 tone=vec3(0.8); // moved: 目が動いた分 (風・上・横)。flow: 風が進んだ長さ
varying float al;
void vertex(){
	vec3 side=cross(wind,sky_up); vec4 k=COLOR; float box=mix(9.0,50.0,k.r*k.r); float go=0.75+0.5*k.g; float sway=flow*0.11*go+k.b*40.0;
	vec3 o=mod(VERTEX*box+vec3(flow*go,-flow*(0.05+0.10*k.a),0.0)-moved,vec3(box))-box*0.5; o.yz+=vec2(sin(sway),cos(sway*0.8))*0.22;
	float far=length(o); al=smoothstep(box*0.5,box*0.36,far)*smoothstep(1.6,3.2,far)*amount;
	vec3 at=wind*o.x+sky_up*o.y+side*o.z; vec3 dir=normalize(wind+sky_up*(cos(sway)*0.10-0.10)-side*sin(sway*0.8)*0.10);
	float wide=mix(0.006,0.018,k.b*k.b); float px=1.1/(PROJECTION_MATRIX[1][1]*VIEWPORT_SIZE.y)*far; al*=mix(1.0,wide/max(wide,px),0.6); wide=max(wide,px); // 一画素より細い粒は、幅を保って薄くする
	vec3 w=cross(dir,at/far); w/=max(length(w),0.05);
	VERTEX=(VIEW_MATRIX*vec4(CAMERA_POSITION_WORLD+at+dir*(UV.x-0.5)*mix(0.05,0.34,k.a*k.g)+w*(UV.y-0.5)*2.0*wide,1.0)).xyz;
}
void fragment(){ vec2 q=abs(UV-0.5)*2.0; ALBEDO=tone; ALPHA=al*(1.0-q.x*q.x)*smoothstep(1.0,0.4,q.y); }
