shader_type spatial;
render_mode cull_disabled;
#include "fog.gdshaderinc"
#include "bump.gdshaderinc"
#include "peel.gdshaderinc"
#include "meadow.gdshaderinc"
// 大地をめくって進むもの。草の面、崩れた土、巻いた縁、裏の土、垂れる根、背中を、一枚の網で描く。攻めの波と、帯の両側を走る土のひびにも使う。形は peel.gdshaderinc
// 面とひびは、ただの格子 (PlaneMesh) の x を横に、z を段の番号に読みかえる。段は、下から 前・縁・裏・背中 の順 (rows)。根だけは網に [横, 割合] と、縁からのずれ (NORMAL) を持つ
uniform int what=0; uniform vec4 rows=vec4(84.0,9.0,12.0,40.0); // what: 0 面 4 根 5 ひび
uniform vec3 loam; uniform vec3 clay; uniform float span=100.0; uniform float open=0.0; // span: 帯の長さ / open: ひびがどこまで走ったか 0〜1
const float ACROSS[7]={-2.0,-1.1,-0.42,0.0,0.42,1.1,2.0}; const float HIGH[7]={-0.05,0.8,1.0,-0.02,1.0,0.8,-0.05}; const float DEEP[7]={2.0,2.6,1.2,0.0,1.2,2.6,2.0}; // ひびの断面。盛り上がった土のふちと、暗い溝
varying vec4 c0; varying vec2 uv; varying float hole; varying float part; varying vec4 born; // born: この芝が、もとあった所。  c0: 草か土か、明るさ、表からの深さ/12、この土地に無い色
void vertex(){
	float s=VERTEX.x,t=VERTEX.y,k=size.z; int kind=what; hole=-1.0;
	if(what==0){ float j=round((0.5-VERTEX.z)*(rows.x+rows.y+rows.z+rows.w+3.0)); s=VERTEX.x*2.0*size.x; // 四つの帯を、続きの段に並べる
		vec4 e=rows+1.0; float j1=j-e.x, j2=j1-e.y, j3=j2-e.z;
		if(j1<-0.5) t=j/rows.x; else if(j2<-0.5){ kind=1; t=(j1+1.0)/(rows.y+2.0); } else if(j3<-0.5){ kind=2; t=j2/rows.z; } else { kind=3; t=j3/rows.w; } }
	part=float(kind);
	float r=rad(s),z=lead(s),T=thick(r); vec2 at,s2,t2; float s1=s+1.5*k;
	if(kind==5){
		int i=int(round((VERTEX.x+0.5)*13.0)), e=i%7; float edge=i<7?-1.0:1.0, zz=(0.5-VERTEX.z)*span, on=step(zz,open*span)*step(run+3.0,zz)*step(0.5,open*span);
		float x=edge*size.x+1.3*nz(vec2(zz*3.0,edge*90.0))+0.5*nz(vec2(zz*16.0,edge*50.0))+ACROSS[e]*(0.75+0.45*nz(vec2(zz*5.0+200.0,edge*40.0)));
		c0=vec4(0.0,0.5,DEEP[e]/12.0,0.0); uv=vec2(x,zz); VERTEX=put(x,vec2(zz,on>0.5?HIGH[e]*(0.8+0.7*nz(vec2(zz*14.0,ACROSS[e]*60.0)))+0.05:-3.0)); NORMAL=vec3(0.0,1.0,0.0);
	}else if(kind==3){
		at=back(s,r,z,t); s2=back(s1,rad(s1),lead(s1),t); t2=back(s,r,z,t+0.01); uv=vec2(s,at.x)/k; c0=vec4(smoothstep(0.015,0.06,t+0.02*nz(vec2(s*9.0,7.0)/k)),0.5,0.1,0.0); hole=-at.y; born=native(s,at.x); // 背中は、土地に付いた模様のまま
		vec3 p=put(s,at); NORMAL=normalize(cross(put(s1,s2)-p,put(s,t2)-p)); VERTEX=p;
	}else{
		ivec3 q=near_tears(s); float A=curl_end(s,q), u=s/k;
		born=native(s,z+r-(mix(-HALF_PI,A,kind==0?t:1.0)+HALF_PI)*r);
		if(kind==0){
			float a=mix(-HALF_PI,A,t), v=(a+HALF_PI)*r/k-run/k; vec2 d=crack(s,a,v,A,r,q); float top=smoothstep(1.0,1.3,a);
			float deep=mix(mix(min(6.0*k,1.5*k+r*0.2),T*0.6,smoothstep(0.4,0.9,a)),T*0.5,top), rec=clamp(d.x*3.4,0.0,deep), sit=smoothstep(0.0,0.9,a+HALF_PI);
			float push=huge()?exp(-pow(max(0.0,abs(s-tears[0].x)-tears[0].z*0.55)/13.0,2.0))*exp(-a*a)*5.5:0.0;
			float swell=push*(1.0-smoothstep(0.0,3.0,d.x))+(2.6*nz(vec2(u*1.3,v*1.3+77.0))+0.7*nz(vec2(u*6.0,v*6.0)))*k*sit, lip=0.9*k*exp(-abs(d.x)/(2.5*k))*smoothstep(0.0,0.6,a+HALF_PI);
			if(d.y>-16.0){ float w=clamp(1.0+d.y/16.0,0.0,1.0), under=smoothstep(0.7,-0.1,a); swell*=1.0-w*under; lip*=1.0-w*under; rec+=(1.0-sqrt(max(0.0,1.0-w*w)))*(r*0.32+2.0)*under; } // 大きな裂け目の下のふちは、崩れて丸くなだれる。尖った角を残さない
			float off=rec-swell-lip; at=prof(s,r,z,a,off); s2=prof(s1,rad(s1),lead(s1),a,off); t2=prof(s,r,z,a+0.03,off);
			float below=huge()?smoothstep(0.55,-0.25,a):0.35; c0=vec4(smoothstep(0.30*k,-0.25*k,d.x)*(1.0-below*smoothstep(-0.45,0.0,nz(vec2(u*2.2+40.0,v*2.2)))),0.5-0.41*below,max(rec/k,0.6)/12.0,0.0); uv=vec2(u,v);
			hole=top<0.01&&r>6.0*k?d.x*3.4-deep*1.02:-1.0;
			vec3 p=put(s,at); NORMAL=normalize(cross(put(s1,s2)-p,put(s,t2)-p)); VERTEX=p;
		}else if(kind==2){
			float a=mix(A,huge()?1.05:1.5,t), v=(a+2.0)*r/k, off=T+k*(1.5*nz(vec2(u*5.0,v*5.0+400.0))+0.8*nz(vec2(u*15.0,v*15.0)));
			at=prof(s,r,z,a,off); s2=prof(s1,rad(s1),lead(s1),a,off); t2=prof(s,r,z,a-0.03,off); uv=vec2(u,v+300.0); c0=vec4(0.0,0.5,(3.0+5.0*abs(nz(vec2(u*3.0,v*3.0))))/12.0,huge()?0.38*smoothstep(0.1,0.35,nz(vec2(u*2.4+90.0,v*2.4))):0.0);
			vec3 p=put(s,at); NORMAL=normalize(cross(put(s1,s2)-p,put(s,t2)-p)); VERTEX=p;
		}else{
			vec2 c=prof(s,r,z,A,T*0.5), o=normalize(prof(s,r,z,A,T)-prof(s,r,z,A,0.0)+vec2(0.0,1e-5)), f=normalize(prof(s,r,z,A+0.05,T*0.5)-c+vec2(1e-5,0.0));
			if(kind==1){ float b=t*3.14159; vec2 n=-o*cos(b)+f*sin(b)*1.1; at=c+n*T*0.5*(1.0+0.22*nz(vec2(u*9.0,t*300.0))*sin(b)); uv=vec2(u,A*r/k+t*8.0); // 太く丸い縁。草は半ばまで回りこみ、あとは土
				c0=vec4(smoothstep(1.35,0.9,b+0.35*nz(vec2(u*10.0,20.0))),0.5,(1.0-cos(b))*3.5/12.0,huge()?0.6*smoothstep(2.3,2.8,b):0.0); VERTEX=put(s,at); NORMAL=normalize(vec3(0.0,n.y,n.x)); }
			else { at=c+o*T*0.3+f*T*0.35; float e=(1.0-sag(s))*(1.0-calm())*step(5.0*k,r); uv=vec2(s*7.0,t); c0=vec4(0.0,0.5,0.14,0.0); vec3 hang=NORMAL*e; hang.xz+=0.06*hang.y*vec2(sin(tm*0.9+s),cos(tm*0.7+s*1.7)); VERTEX=put(s,at)+hang; NORMAL=vec3(0.0,0.3,0.95); }
		}
	}
}
void fragment(){
	if(hole>0.0) discard;
	float dist=length(VERTEX), near=smoothstep(60.0,8.0,dist), mid=smoothstep(420.0,60.0,dist);
	vec3 q=vec3(uv,c0.b*12.0); vec2 at=uv+q.z*vec2(0.37,0.61); float b=texture(tex,at*0.05).r, f=texture(tex,at*0.33+0.4).r*0.6+texture(tex,at*0.81).r*0.4; // 計算の模様は重いので、画像のむらを読む
	float deep=c0.b*12.0+(b-0.5)*2.2, grassy=c0.r, dent=0.0, dark=1.0;
	if(part>2.5&&part<3.5){ // 背中の芝は、持ち上げられて板に割れる。低い尾では、割れ目も消えて元の草原
		vec2 x=uv/15.0+0.28*vec2(texture(tex,uv*0.012).r,texture(tex,uv*0.012+0.5).r), g=floor(x); float f1=9.0,f2=9.0,id=0.0;
		for(int j=-1;j<2;j++) for(int i=-1;i<2;i++){ vec2 h=g+vec2(float(i),float(j)); float n=hash13(vec3(h,4.0)); vec2 o=h+vec2(n,fract(n*57.3))-x; float l=dot(o,o); if(l<f1){ f2=f1; f1=l; id=n; } else if(l<f2) f2=l; }
		float up=smoothstep(2.0,14.0,-hole), px=length(fwidth(uv))/15.0, gap=smoothstep(0.10+px,0.02,(sqrt(f2)-sqrt(f1))*(0.8+0.5*b))*up*min(1.0,0.08/(0.06+px))*smoothstep(0.40,0.62,texture(tex,uv*0.006+0.3).r*0.7+b*0.3); grassy*=1.0-0.8*gap; dark=1.0-0.6*gap; // 割れるのは所々。どこも同じに割れると、獣の柄に見える
		dent=(-gap*1.6+(id-0.5)*0.8*up)*smoothstep(0.06,0.015,px); // 画素より細くなる遠さでは、線を太く淡くし、凹凸も付けない。点線に見えるのを防ぐ
	}
	vec3 g=grassy>0.0?meadow(born.xyz,born.w,dist):vec3(0.0);
	vec3 s=mix(loam*0.45,loam,smoothstep(0.4,1.6,deep)); s=mix(s,clay*0.75,smoothstep(3.2,5.4,deep)*0.7); // 黒土、土、明るい下の土
	s*=(0.6+0.5*b)*mix(1.0,0.55+0.9*f,mid); s=mix(s,clay*(0.5+0.5*f),smoothstep(0.70,0.78,f)*0.5*mid);
	s=mix(s,vec3(0.060,0.018,0.050)*(0.7+0.6*b),c0.a); // いちばん下だけ、この土地に無い色
	ALBEDO=enc(mix(s,g,grassy)*(mix(0.2,1.8,c0.g)*dark)); ROUGHNESS=0.95; SPECULAR=0.1; FOG=haze(dist);
	vec3 n=part>4.5?normalize(cross(dFdy(VERTEX),dFdx(VERTEX))):NORMAL; if(part>4.5&&dot(n,VIEW)<0.0) n=-n;
	NORMAL=bump(n,VERTEX,(b*1.2+f*0.25)*mid*mix(1.0,0.6,grassy)+dent+texture(tex,at*2.1).r*0.05*near);
}
