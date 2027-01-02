#include "noise.gdshaderinc"
// 大地をめくって進むもの (life/peel.gd) の形。網は動かず、場所はここで決める。曲面の式は life/peel_sheet.gd と同じ。片方だけを変えると、見える所と技の当たる所が食い違う
// 座標は x=横 s、y=上、z=進む向き。原点は、現れた時の前の縁の、まんなかの地面。巨体そのものと、攻めの波 (小さな同じ形) の両方に使う
uniform sampler2D land: filter_nearest,repeat_disable; uniform mat3 frame; // 地面の高さ (原点からの m) と湿り気 / 面の座標の向き (横、上、前) を、星の座標へ
uniform vec4 lay; // 絵の左手前の s と z / 升の幅 / 星の中心から原点まで
uniform vec4 size=vec4(200.0,34.0,1.0,0.17); // 横の半幅 / 縁の半径 / 大きさ k (波は小さい) / うねりの強さ
uniform vec4 bow=vec4(70.0,9.0,60.0,4.6); // 両端の遅れ / 縁の出入り / 背中の長さ (もとの分、半径に掛ける分)
uniform float run=0.0; uniform float tm=0.0; uniform float low=0.0; uniform vec3 man=vec3(0.0); // 進んだ道のり / うねりの時計 / 0 立っている 〜 1 草原 / 人の s と z、面より低い所にいれば z=1
uniform vec4 tears[20]; uniform vec4 twigs[20]; // 裂け目 [s, 始まる角, 半幅, 種] と、その枝 [角, 長さ, 太さ, 種]。巨体では 0 番が、まんなかの大きな裂け目
const float HALF_PI=1.5707963;
float nz(vec2 p){ p*=0.02; return (vnoise(vec3(p,3.3))*0.65+vnoise(vec3(p*2.1,9.1))*0.35)*2.0-1.0; }
float hash1(float x){ return fract(sin(x*127.1)*43758.5453); }
bool huge(){ return size.z>0.5; }
float wilt(){ return huge()?min(low/0.75,1.0):0.0; } // 力の抜け。端から順に
float calm(){ return huge()?smoothstep(0.7,1.0,low):low; } // 草原へ戻る
float sag_(float s){ return (wilt()*1.5-(s+200.0)/400.0)*2.0; }
float sag(float s){ return huge()?smoothstep(0.0,1.0,sag_(s)):0.0; }
float roll(float s){ return sin(s*0.026-tm*0.8)*(1.0-sag(s)); } // 端から端へ伝わる、ゆっくりしたうねり
float ripple(float x){ return 0.6*sin(x*0.047+1.3)+0.4*sin(x*0.021+4.0); }
float rad(float s){ return max(0.5*size.z*size.z,size.y*pow(max(0.0,1.0-pow(abs(s)/size.x,2.4)),0.6)*(1.0+0.11*ripple(s/size.z)+size.w*roll(s))); }
float lead(float s){ float q=s/size.x; return run-bow.x*q*q+bow.y*ripple(s/size.z*0.7+300.0); }
float thick(float r){ return clamp(r*0.2,0.5*size.z,7.0*size.z); }
// めくれた面の断面 [z, 高さ]。a は下 (-90度) から奥 (0)、頂 (90度) を回り、その先は巻きをきつくして垂れる。off は裏の側へ
vec2 prof(float s,float r,float z,float a,float off){
	float q=r*(1.0-0.38*max(0.0,a-HALF_PI)/1.2), e=sag(s);
	return vec2(z+r-cos(a)*(q+off)*0.92+e*r*0.8*smoothstep(-0.6,1.4,a),(2.0*r-q+sin(a)*(q+off))*(1.0-0.88*e)*(1.0-calm())-0.3*min(1.0,size.z*3.0)-(huge()?4.0:1.0)*calm());
}
float fore(float s,float r){ return r*(0.9+0.8*sag(s)); } // 背中の始まり。伏せる時は、前へ倒れる縁についていく
float tail(float s,float r){ return bow.z+bow.w*r+fore(s,r); }
// 背中。巻いた縁のすぐ後ろから尾まで、なだらかに下って元の地面に溶ける
vec2 back(float s,float r,float z,float w){
	float y=(2.0*r+0.75*thick(r))*(1.0-0.88*sag(s))*(1.0-calm())*(1.0-smoothstep(0.0,1.0,pow(w,0.8))), zz=z+fore(s,r)-w*tail(s,r);
	return vec2(zz,y+2.2*size.z*nz(vec2(s*1.5,zz*1.1)/size.z)*sin(w*3.1416)*smoothstep(0.0,6.0*size.z,y)-0.35*min(1.0,size.z*3.0)*smoothstep(0.5,1.0,w)-2.0*calm());
}
vec2 soil_at(vec2 q){
	vec2 n=vec2(textureSize(land,0)), g=clamp((q-lay.xy)/lay.z,vec2(0.0),n-1.01); ivec2 i=ivec2(g); vec2 f=g-vec2(i);
	return mix(mix(texelFetch(land,i,0).rg,texelFetch(land,i+ivec2(1,0),0).rg,f.x),mix(texelFetch(land,i+ivec2(0,1),0).rg,texelFetch(land,i+ivec2(1,1),0).rg,f.x),f.y);
}
float ground_at(vec2 q){ return soil_at(q).r; }
vec4 native(float s,float z){ vec2 g=soil_at(vec2(s,z)); return vec4(frame*(normalize(vec3(s,lay.w,z))*(lay.w+g.r)),g.g); } // めくられる前に、この芝があった所 [星の座標、湿り気]
// 横 s、前 z、地面からの高さ y を、節の座標へ。人のまわりでは、めくれた所も地面に戻り、人が中へ入ることはない
vec3 put(float s,vec2 q){
	float y=q.y; if(man.z>0.0) y=mix(y,-1.5,man.z*smoothstep(60.0,16.0,distance(vec2(s,q.x),man.xy)));
	vec3 d=normalize(vec3(s,lay.w,q.x)); return d*(lay.w+ground_at(vec2(s,q.x))+y)-vec3(0.0,lay.w,0.0);
}
ivec3 near_tears(float s){ // 近い三本の番号
	ivec3 q=ivec3(19); vec3 b=vec3(1e9); for(int i=0;i<20;i++){ float d=abs(tears[i].x-s)-tears[i].z; if(d<b.x){ b=vec3(d,b.xy); q=ivec3(i,q.xy); } else if(d<b.y){ b.yz=vec2(d,b.y); q.yz=ivec2(i,q.y); } else if(d<b.z){ b.z=d; q.z=i; } } return q;
}
float curl_end(float s,ivec3 q){ // どこまで巻いたか。ちぎれた縁は不ぞろいでも、とがらせない
	float u=s/size.z, A=(huge()?2.38:1.95)+0.30*nz(vec2(u*1.3+500.0,run/size.z*1.1))+0.05*nz(vec2(u*9.0+70.0,run/size.z*2.0));
	for(int i=0;i<3;i++){ vec4 t=tears[q[i]]; A-=(0.10+0.30*fract(t.w))*exp(-pow((s-t.x-6.0*size.z*nz(vec2(t.w,5.0)))/(t.z*1.2+2.5*size.z),2.0)); } return A;
}
// 裂け目の中なら正。縁までの隔たり (m)。y は、まんなかの大きな裂け目だけの隔たり
vec2 crack(float s,float a,float v,float A,float r,ivec3 q){
	float k=size.z, d=-99.0, dg=-99.0;
	for(int i=0;i<3;i++){ vec4 t=tears[q[i]], w=twigs[q[i]];
		if(a>=t.y&&t.z>0.0){ float c=t.x+k*(13.0*nz(vec2(v*0.9+t.w,1.0))+2.5*nz(vec2(v*7.0+t.w,50.0))), d1=t.z*sqrt(clamp((a-t.y)/max(A-t.y,0.1),0.0,1.0))*(0.75+0.5*nz(vec2(v*3.0+t.w*2.0,90.0)))-abs(s-c); d=max(d,d1); if(huge()&&q[i]==0) dg=d1; }
		float along=w.y==0.0?-1.0:(s-t.x)/w.y; if(along>=0.0&&along<=1.0) d=max(d,w.z*(1.0-along)-abs(a-w.x-0.32*nz(vec2(s/k*1.6+w.w,130.0)))*r);
	}
	return vec2(d+0.55*k*nz(vec2(s/k*16.0,v*16.0)),dg);
}
