shader_type spatial;
render_mode cull_disabled;
#include "fog.gdshaderinc"
#include "peel.gdshaderinc"
#include "meadow.gdshaderinc"
// めくれた面と背中に付いた草の株。INSTANCE_CUSTOM: [横 0〜1, 土地の上の場所 0〜1, 大きさ, 乱れ (負なら背中)]
varying vec3 turf; varying float top; varying float tone;
void vertex(){
	vec4 c=INSTANCE_CUSTOM; float k=size.z, s=(c.x*2.0-1.0)*size.x, r=rad(s), z=lead(s), one=abs(c.w); vec3 p,x,y; bool on; float s1=s+k;
	if(c.w<0.0){ float all=(bow.z+bow.w*size.y*1.3)+0.9*size.y, from=z+fore(s,r), w=mod(from-c.y*all,all)/tail(s,r); on=w>0.05&&w<0.97&&r>3.0*k; vec2 q=back(s,r,z,w); on=on&&q.y>0.4*k; p=put(s,q); turf=meadow(native(s,q.x).xyz,native(s,q.x).w,length((MODELVIEW_MATRIX*vec4(p,1.0)).xyz))*1.2; x=put(s1,back(s1,rad(s1),lead(s1),w))-p; y=put(s,back(s,r,z,w+0.01))-p; }
	else { float all=size.y*3.9, a=mod(c.y*all+run,all)/r-HALF_PI; on=a>-0.9&&a<1.1&&(a>0.3||one<0.1)&&r>4.0*k; p=vec3(0.0); x=vec3(1.0,0.0,0.0); y=vec3(0.0,1.0,0.0);
		if(on){ ivec3 q=near_tears(s); float v=(a+HALF_PI)*r/k-run/k, A=curl_end(s,q); vec2 d=crack(s,a,v,A,r,q); on=d.x<-2.0*k&&d.y<-9.0; float off=-(2.6*nz(vec2(s/k*1.3,v*1.3+77.0))+0.7*nz(vec2(s/k*6.0,v*6.0)))*k+0.1*k; p=put(s,prof(s,r,z,a,off)); vec4 b=native(s,z+r-(a+HALF_PI)*r); turf=meadow(b.xyz,b.w,length((MODELVIEW_MATRIX*vec4(p,1.0)).xyz))*1.2; x=put(s1,prof(s1,rad(s1),lead(s1),a,off))-p; y=put(s,prof(s,r,z,a+0.03,off))-p; } }
	if(!on||low>0.97) VERTEX=vec3(0.0,-1e4,0.0);
	else { vec3 n=normalize(cross(x,y)); x=normalize(x); y=cross(n,x); float h=one*40.0; x=x*cos(h)+y*sin(h); y=cross(n,x); top=VERTEX.y; tone=fract(one*17.0); VERTEX=p+(x*VERTEX.x+n*VERTEX.y+y*VERTEX.z)*c.z; NORMAL=n; }
}
void fragment(){ if(!FRONT_FACING) NORMAL=-NORMAL; vec3 c=turf*(0.7+0.9*tone)*mix(0.5,1.5,clamp(top*1.4,0.0,1.0)); c=mix(c,c*vec3(1.35,1.15,0.6),smoothstep(0.5,0.9,tone)*0.6); ALBEDO=enc(c); BACKLIGHT=enc(c*0.7); ROUGHNESS=1.0; SPECULAR=0.0; FOG=haze(length(VERTEX)); }
