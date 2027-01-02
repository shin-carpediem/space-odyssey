shader_type spatial;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
// 珊瑚礁 (world/reef.gd)。COLOR: 色と種類 (0 砂 / 0.33 石灰岩と藻 / 0.66 塊の珊瑚 / 0.85 卓状 / 1 枝)
global uniform float game_time; global uniform vec3 haze_col; global uniform float haze_density;
#ifdef REBIRTH
#include "rebirth.gdshaderinc"
#endif
uniform float R=2500.0; // 星の半径。海面からの深さを、節の座標から出す
varying vec3 p; varying vec3 n;
void vertex(){
#ifdef REBIRTH
	re_p=VERTEX;
#endif
	p=VERTEX; n=NORMAL; }
float mesh(vec2 q){ vec2 w=vec2(vnoise(vec3(q*0.7,game_time*0.35)),vnoise(vec3(q.yx*0.7+9.0,game_time*0.35))); return pow(1.0-abs(vnoise(vec3(q*0.9+w*1.6,game_time*0.5))*2.0-1.0),5.0); } // 波が底に結ぶ光の網
void fragment(){
#ifdef REBIRTH
	vec3 re=re_stage(re_one,re_p,length(VERTEX)); if(re.x<0.0) discard;
#endif
	float dist=length(VERTEX), near=smoothstep(45.0,6.0,dist), mid=smoothstep(160.0,25.0,dist), k=COLOR.a, deep=-(p.y+dot(p.xz,p.xz)/(2.0*R));
	float rock=smoothstep(0.08,0.28,k)*step(k,0.5), lump=step(0.5,k)*step(k,0.75), plate=step(0.75,k)*step(k,0.92), twig=step(0.92,k), sand=step(k,0.5)*(1.0-rock);
	float f=fbm(p*1.3), g=mid>0.0?vnoise(p*6.0):0.5, fine=near>0.0?vnoise(p*31.0):0.5, h=0.0; vec3 c=dec(COLOR.rgb);
	c*=mix(1.0,0.72+0.56*f,0.6); 
	float rip=sin(dot(p.xz,vec2(6.0,3.4))+f*9.0)*0.5+0.5; c*=mix(1.0,(0.90+0.14*rip)*(0.92+0.16*fine),sand*mid); h+=rip*0.018*sand*mid; // 砂の波紋
	c*=mix(vec3(1.0),mix(vec3(0.62,0.66,0.48),vec3(1.25,1.18,1.12),smoothstep(0.3,0.7,g*0.6+f*0.5))*(0.75+0.5*fine),rock); h+=(f*0.14+g*0.05*mid+fine*0.012*near)*rock; // 藻と、桃色がかった石灰の殻
	if(lump>0.0){ vec3 q=p*7.0+vec3(vnoise(p*3.0),vnoise(p*3.0+5.0),vnoise(p*3.0+11.0))*2.6; float groove=mid>0.0?smoothstep(0.0,0.42,abs(vnoise(q)*2.0-1.0)):0.6; c*=mix(1.0,0.50+0.72*groove,mid); h+=groove*0.022*mid+fine*0.003*near; } // 脳のような溝
	if(plate>0.0){ float bud=mid>0.0?vnoise(p*vec3(19.0,9.0,19.0)):0.5; c*=mix(1.0,0.45+1.1*bud,mid*smoothstep(-0.2,0.5,n.y)+0.0); h+=bud*0.035*mid; } // 上の面いっぱいの、短い枝
	if(twig>0.0){ c*=mix(1.0,0.72+0.56*fine,near); h+=fine*0.006*near; } // 小さなポリプの粒
	c*=mix(1.0,0.55,smoothstep(0.1,-0.02,deep)*smoothstep(-0.55,-0.12,deep)*(1.0-sand*0.5)); // 波に濡れた、水ぎわ
	float wet=smoothstep(-0.45,0.0,deep); if(deep>0.05&&mid>0.0) c*=1.0+(mesh(p.xz*2.1+p.y*0.4)*0.55-0.08)*smoothstep(0.05,0.5,deep)*smoothstep(9.0,2.0,deep)*mid*max(n.y,0.0);
	NORMAL=bump(NORMAL,VERTEX,h); ROUGHNESS=mix(0.95,0.5,wet); SPECULAR=0.35;
	vec3 o=vec3(0.0);
#ifdef REBIRTH
	c=mix(c,re_dust*(0.6+0.7*vnoise(re_p*6.0)),re.x)*(1.0-re.z); o=re_light*re.y;
#endif
	ALBEDO=enc(c); EMISSION=enc(o); FOG=vec4(haze_col,1.0-exp(-dist*haze_density));
}
