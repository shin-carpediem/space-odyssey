shader_type spatial;
render_mode cull_back,fog_disabled,ambient_light_disabled;
#include "screen.gdshaderinc"
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "crypt.gdshaderinc"
// 石室の内張り。長い年月、雨も日も当たらなかった切り石。床は入口から番人まで、踏まれた所だけが鈍く光り、壁の光の筋を映す
global uniform vec3 haze_col; global uniform float haze_density;
uniform sampler2D ground:repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 p; varying vec3 n; varying flat vec3 cam;
void vertex(){ p=VERTEX; n=NORMAL; cam=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.0)).xyz; }
void fragment(){
	vec3 m=normalize(n); float r=length(p.xz), a=atan(p.x,p.z); bool slab=abs(p.x)<2.6&&abs(p.z+26.0)<2.6&&p.y<22.5&&(m.y<0.5); bool lvl=m.y>0.7; bool under=m.y<-0.7;
	float near=smoothstep(40.0,4.0,length(VERTEX));
	vec2 q=slab?vec2(p.x+p.z,p.y):lvl?p.xz:under?vec2(a*24.0,r):vec2(a*r,p.y);
	vec4 t1=texture(ground,q*0.31), t2=texture(ground,q.yx*0.071+0.37); float grit=t1.b*0.65+t1.g*0.35, wide=t2.b;
	// 石の割り付け。壁は一段ごとに幅がずれ、床は大きな敷石、奥の石柱は一枚岩
	vec2 sz=lvl?vec2(3.1,2.3):vec2(2.4,1.25); vec2 qw=q+(t2.bg-0.45)*0.10; float v=qw.y/sz.y; float row=floor(v); float u=qw.x/sz.x+0.5*mod(row,2.0)+hash13(vec3(row,2.0,1.0))*0.35; float id=hash13(vec3(floor(u),row,9.0));
	vec2 e=vec2((0.5-abs(fract(u)-0.5))*sz.x,(0.5-abs(fract(v)-0.5))*sz.y); float em=slab?9.0:min(e.x,e.y); float chip=slab?0.0:smoothstep(0.0,0.10,wide*0.32+t1.b*0.16+id*0.08-0.18-em*0.7-length(e)*0.16);
	float gap=smoothstep(0.050,0.012,em-(grit-0.45)*0.05);
	float big=vnoise(p*0.17+3.0)*0.6+vnoise(p*0.6)*0.4;
	vec3 c=mix(vec3(0.085,0.082,0.080),vec3(0.205,0.190,0.168),smoothstep(0.2,0.8,big*0.6+wide*0.5))*(0.70+0.5*id)*(0.45+1.1*grit);
	if(slab) c=vec3(0.030,0.031,0.035)*(0.6+0.8*grit); // 奥の石柱だけは、どこから運んだのか分からない黒い石
	float weep=lvl||slab?0.0:smoothstep(0.50,0.72,vnoise(vec3(a*22.0,p.y*0.07,1.0))*0.6+vnoise(vec3(a*70.0,p.y*0.2,5.0))*0.4); c*=1.0-0.55*weep; // 染み出した水の跡
	c=mix(c,c*1.3+0.01,chip*0.7); c*=1.0-0.75*gap;
	float worn=lvl?smoothstep(3.6,1.2,abs(p.x+sin(p.z*0.21)*0.7)+(wide-0.5)*2.2)*smoothstep(4.0,9.0,p.z):0.0; // 入口から番人の前まで、踏みならされた道
	c=mix(c,c*1.18+0.012,worn); float dust=lvl?smoothstep(26.0,35.0,r+(big-0.5)*8.0)*(1.0-worn):0.0; c=mix(c,vec3(0.135,0.122,0.105)*(0.6+0.8*t1.a),dust*0.6); // 壁ぎわに積もった塵
	if(lvl) c=mix(c,vec3(0.075,0.055,0.033)*(0.65+0.5*t1.a),smoothstep(26.0,35.0,p.z+(wide-0.5)*9.0+abs(p.x)*0.25)*0.85*step(0.0,p.z)); // 入口から吹き込んだ土
	float h=(grit*0.022+wide*0.03)*(1.0-0.75*worn)-gap*0.05-chip*0.05; NORMAL=bump(NORMAL,VERTEX,h*near);
	vec3 bn=normalize(inverse(mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX))*NORMAL);
	float occ=lvl?mix(0.45,1.0,smoothstep(0.0,3.0,APO-r)):slab?1.0:under?0.55:mix(0.45,1.0,smoothstep(1.4,4.5,p.y)); if(lvl) occ*=mix(0.35,1.0,smoothstep(2.5,5.0,length(p.xz-vec2(0.0,-26.0))));
	vec3 l=crypt_light(p,bn)*occ; vec3 em_=c*l*3.2;
	if(lvl){ // 磨かれた床に映る、壁の光の筋と入口の空
		vec3 vd=normalize(p-cam); vec3 rn=normalize(mix(vec3(0.0,1.0,0.0),bn,0.30)); vec3 rd=reflect(vd,rn); float b=dot(p.xz,rd.xz), aa=dot(rd.xz,rd.xz); float t=(-b+sqrt(max(b*b+aa*(APO*APO-r*r),0.0)))/max(aa,1e-4); vec3 hit=p+rd*t;
		float gloss=(0.25+0.75*worn)*(1.0-0.8*gap)*(1.0-dust)*(0.35+0.65*smoothstep(0.35,0.6,wide)); float fr=0.05+0.95*pow(1.0-max(dot(-vd,rn),0.0),5.0); float w=0.12+t*0.022;
		float s=length(hit.xz-slit_at(hit.xz)); float k=exp(-s*s/(w*w))*(0.12/w)*smoothstep(12.0+t*0.1,11.0-t*0.1,hit.y);
		float tz=(-23.4-p.z)/min(rd.z,-1e-4); vec3 hs=p+rd*tz; float ks=(tz>0.0&&rd.z<0.0)?exp(-hs.x*hs.x/(w*w))*(0.2/w)*smoothstep(20.0,18.0,hs.y)*smoothstep(1.0,4.0,hs.y):0.0;
		float gt=smoothstep(5.6,4.4,abs(hit.x))*step(0.0,hit.z)*smoothstep(14.0,12.0,hit.y);
		em_+=(COLD*crypt_lines*(k+ks)*5.0+sky_in()*gt*0.6)*gloss*fr; }
	// 光の筋。壁の目地の奥からもれる細い光と、石柱を貫く一本
	float d=slab?abs(p.x)+(abs(m.z)>0.5?0.0:9.0):(lvl||under)?9.0:length(p.xz-slit_at(p.xz)); float in_y=slab?smoothstep(3.0,3.4,p.y)*smoothstep(19.0,18.6,p.y):smoothstep(12.0,11.7,p.y);
	float half_w=(slab?0.16:0.10)*(0.75+0.5*wide); float beam=smoothstep(half_w,half_w*0.6,d+(grit-0.5)*0.05)*in_y; em_=mix(em_,mix(COLD*1.3,vec3(0.75,0.95,1.05),smoothstep(0.35,1.0,crypt_lines))*crypt_lines*1.1,beam);
	float mist=lvl?(1.0-exp(-length(VERTEX)*haze_density))*smoothstep(27.0,36.0,p.z):0.0; em_=mix(em_,haze_col,mist); c*=1.0-mist; // 外の霞は、敷居ぎわの床まで。中へは入らない
	em_*=used_to(cam);
	ALBEDO=enc(c)*used_to(cam); EMISSION=enc(em_); ROUGHNESS=mix(0.95,0.45,worn); SPECULAR=0.25; METALLIC=0.0;
}
