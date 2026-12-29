shader_type spatial;
render_mode cull_back;
#include "haven.gdshaderinc"
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
// 地から伸びる根や幹。UV.x が周、UV.y が道のり(m)、UV2.x が太さ、UV2.y が根元からの割合。k まで伸び、fade で痩せて消える
uniform float k=1.0; uniform float fade=1.0;
void vertex(){ VERTEX-=NORMAL*UV2.x*(1.0-smoothstep(k,k-0.15,UV2.y)*fade); }
void fragment(){
	if(sheltered((INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz)) discard; // 守りの円の中には描かない
	float a=UV.x*6.2832; float rr=max(UV2.x,0.25)*3.4; vec3 q=vec3(cos(a)*rr,sin(a)*rr,UV.y*0.8); float dist=length(VERTEX); // 模様は実寸で。太い幹でも皮の板が引き伸びない
	float tone=fbm(q*0.8), fine=vnoise(q*vec3(9.0,9.0,5.0));
	float ridge=(1.0-abs(2.0*vnoise(q*3.2+tone*0.6)-1.0))*0.62+(1.0-abs(2.0*vnoise(q*7.5+5.0)-1.0))*0.38; // 縦長の皮の板と、その間の溝
	float cut=smoothstep(0.09,0.0,abs(vnoise(vec3(q.xy*2.2,q.z*2.8)+tone)-0.5)); // 皮の板は横にも割れて、短冊に分かれる
	float knot=smoothstep(0.7,0.9,vnoise(q*vec3(0.8,0.8,0.45)+11.0)); // 節
	ridge=mix(ridge*(1.0-0.75*cut),0.5+0.5*sin(knot*26.0),knot*0.8);
	float plate=smoothstep(0.3,0.7,ridge);
	vec3 c=mix(vec3(0.085,0.058,0.04),vec3(0.2,0.145,0.1),tone)*(0.7+0.6*fine); // 樹皮の灰茶。板ごとに濃淡がある
	c=mix(vec3(0.022,0.014,0.009),c,0.25+0.75*plate); // 溝は暗い
	c=mix(c,vec3(0.07,0.09,0.03),smoothstep(0.6,0.85,vnoise(q*0.9+3.0))*plate*0.35); // 所々に苔
	c=mix(c,vec3(0.2,0.22,0.17)*(0.7+0.5*fine),smoothstep(0.6,0.68,fbm(q*1.6+20.0))*plate*0.45); // 白っぽい地衣
	ALBEDO=enc(c); ROUGHNESS=0.97; SPECULAR=0.1;
	NORMAL=bump(NORMAL,VERTEX,(ridge*0.2+knot*0.08+fine*0.035)*smoothstep(400.0,30.0,dist));
}
