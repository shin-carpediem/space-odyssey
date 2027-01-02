shader_type spatial;
render_mode unshaded, cull_back;
#include "grotto.gdshaderinc"
// 無数の輪 (life/hoops.gd)。水晶ではない、正体の分からない暗い金属。見る向きで色が沈み、内側の縁だけが細く光る
// COLOR: r 内側の縁 1 / g 輪をまわる向き 0〜1。INSTANCE_CUSTOM: x 縁の光 (負なら、輪そのものを暗くする) / y 0 白い光 〜 1 予兆の橙 / z 一つずつの乱数
uniform mat4 home; uniform bool light=false; // light: 筒をくぐって飛ぶ、光だけの輪
varying vec3 p; varying vec3 n; varying vec3 eye; varying vec4 own;
void vertex(){ own=light?vec4(1.0,1.0,0.0,1.0):INSTANCE_CUSTOM; own.w=clamp(1.0+own.x,0.0,1.0); own.x=max(own.x,0.0); p=(home*MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; n=normalize(mat3(home*MODEL_MATRIX)*NORMAL); eye=(home*vec4(CAMERA_POSITION_WORLD,1.0)).xyz; }
void fragment(){
	float dist=length(p-eye); vec3 v=(p-eye)/max(dist,0.001), N=normalize(n), r=reflect(v,N); float nv=clamp(dot(N,-v),0.0,1.0);
	vec3 glow=mix(vec3(0.50,0.82,1.0),vec3(1.0,0.36,0.07),own.y);
	float sky=smoothstep(-0.3,0.9,r.y), cell=smoothstep(0.42,0.86,vnoise(r*vec3(3.4,2.2,3.4)+own.z*31.0));
	vec3 o=mix(vec3(0.004,0.018,0.030),vec3(0.026,0.004,0.040),smoothstep(0.15,0.85,nv))*(0.35+1.1*sky*sky+2.0*cell); // 正面は紫黒、斜めは青黒
	o+=mix(vec3(0.05,0.42,0.55),vec3(0.42,0.08,0.62),smoothstep(-0.5,0.7,r.y+0.5*sin(own.z*19.0)))*pow(1.0-nv,3.5)*(0.06+0.60*cell); // 縁をかすめる所だけ、向きで色が変わる
	float run=0.75+0.25*sin(COLOR.g*TAU*3.0-game_time*(1.2+own.x*5.0)+own.z*40.0), lip=smoothstep(0.30,0.62,COLOR.r);
	o=mix(o,glow*(0.12+3.4*own.x)*run+vec3(0.9)*smoothstep(0.75,1.3,own.x),lip)+glow*own.x*(0.10+0.55*own.x)*(0.04+COLOR.r)*(1.0-lip);
	o*=own.w;
	if(light) o=vec3(5.0,5.6,6.4)*(0.55+0.45*max(nv,COLOR.r)); // 筒の橙と見分けのつく、白に近い光
	ALBEDO=deepen(o,dist);
}
