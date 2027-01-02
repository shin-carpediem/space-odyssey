shader_type spatial;
#include "fog.gdshaderinc"
#include "peel.gdshaderinc"
// こぼれる土くれと小石。INSTANCE_CUSTOM: [横 0〜1, 種, 散らばり -1〜1, 大きさ + 10×動き]。動き 0: 巻いた縁から幕になって落ちる / 1: 伏せた所から、地面を低く転がって広がる / 2: 波の行く手を、先に転がる
uniform vec3 loam; uniform vec3 clay; uniform float span=100.0; uniform float open=0.0; uniform float way=1.0; varying vec3 m; varying float id; // way: 1 伏せていく -1 起き上がる
void vertex(){
	vec4 c=INSTANCE_CUSTOM; float mode=floor(c.w/10.0), big=c.w-mode*10.0, k=size.z, s=(c.x*2.0-1.0)*size.x, z1=hash1(c.y+0.37); vec3 p=vec3(0.0); bool on; id=c.y; float turn=0.0;
	if(mode<0.5){ float r=rad(s), z=lead(s), w=pow(fract(c.y+tm*0.4),1.5), e=sag(s); on=r>6.0*k&&e<0.5&&calm()<0.4; ivec3 q=near_tears(s); float A=curl_end(s,q); vec2 at=prof(s,r,z,A+0.1,thick(r)*0.5); float wide=(0.6+5.0*z1*z1)*k*(0.25+w); p=put(s+c.z*wide,vec2(at.x+(hash1(c.y*3.1)-0.5)*wide*1.3,at.y*(1.0-min(w*1.15,1.0))+0.12*k)); turn=w*9.0; }
	else if(mode<1.5){ float since=way>0.0?sag_(s)-0.55-0.5*z1:1.0-sag_(s)-0.5*z1, age=since*2.0, r=rad(s); on=age>0.0&&age<3.0&&low>0.0&&r>3.0; float far=age*(1.0-0.16*age)*(5.0+9.0*c.y), hop=abs(sin(age*(3.0+2.0*z1)))*(1.0-age/3.0)*(1.2+2.2*c.y); p=put(s+c.z*far*0.7,vec2(lead(s)+r*(1.1+0.9*z1)+far,hop+big*0.3)); big*=1.0-smoothstep(2.3,3.0,age); turn=age*6.0; }
	else { float z=max(run,0.0)+1.0+pow(c.y,1.6)*(low>0.99||run<=0.0?span*open:34.0), hop=abs(sin(tm*(5.0+4.0*z1)+c.y*40.0))*0.5*z1; on=open>0.0&&z<span*open; p=put(s*0.9,vec2(z,hop+big*0.3)); turn=run*0.5; }
	if(!on) VERTEX=vec3(0.0,-1e4,0.0);
	else { vec3 x=normalize(vec3(hash1(c.y*5.0)-0.5,hash1(c.y*7.0)-0.5,hash1(c.y*9.0)-0.5)); float an=c.y*40.0+turn, cs=cos(an), sn=sin(an); vec3 v=VERTEX*vec3(1.0,0.5+0.4*z1,0.7+0.5*hash1(c.y*11.0)); v=v*cs+cross(x,v)*sn+x*dot(x,v)*(1.0-cs); NORMAL=NORMAL*cs+cross(x,NORMAL)*sn+x*dot(x,NORMAL)*(1.0-cs); m=v*2.0+c.y*50.0; VERTEX=p+v*big; }
}
void fragment(){ float b=vnoise(m*0.8); vec3 c=mix(loam,clay*0.75,smoothstep(0.3,0.9,id))*(0.45+0.7*b); ALBEDO=enc(c); ROUGHNESS=0.95; SPECULAR=0.1; FOG=haze(length(VERTEX)); }
