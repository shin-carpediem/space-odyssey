shader_type spatial;
#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "fog.gdshaderinc"
uniform vec4 base:source_color; uniform vec4 lit:source_color; uniform float lit_rate=0.4; uniform float energy=1.5; uniform vec2 cell=vec2(2.2,3.2); uniform float metal=0.2; uniform float shop=1.0; uniform float vary=0.0;
uniform float rivet=0.0; // 鋲で継いだ金属の筒 (蒸気の街の釜や塔)。まわりを等分した丸い窓と、板の継ぎ目が巻く
varying vec3 p; varying vec3 n; varying float turn; varying float id; varying vec3 ray;
void vertex(){ p=VERTEX; n=NORMAL; turn=UV.x*10.0; id=float(INSTANCE_ID); ray=VERTEX-(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.0)).xyz; }
void fragment(){
	vec3 wall_c=dec(base.rgb); vec3 lit_c=dec(lit.rgb);
	if(vary>0.5){ float pid=hash13(vec3(id,4.0,7.0)); // 棟ごとに壁の色が違う: 砂色、白、濃い石、元の色
		wall_c=pid<0.28?dec(vec3(0.66,0.6,0.51)):(pid<0.5?dec(vec3(0.74,0.72,0.68)):(pid<0.66?dec(vec3(0.36,0.35,0.36)):wall_c)); }
	vec3 fn=normalize(cross(dFdx(p),dFdy(p))); if(dot(fn,n)<0.0) fn=-fn; float side=step(abs(fn.y),0.5);
	vec3 rt=normalize(vec3(fn.z+1e-5,0.0,-fn.x)); vec2 q=vec2(rivet>0.5?turn*cell.x:dot(p,rt),p.y); vec2 e=q/cell; vec2 f=fract(e); vec2 ij=floor(e);
	float dist=length(VERTEX); float mid=smoothstep(350.0,50.0,dist); float near=smoothstep(60.0,8.0,dist);
	float day=clamp(length(haze_col)*1.3,0.0,1.0);
	// 壁: 暖色はレンガ、それ以外はコンクリートパネル
	float g=fbm(p*0.35), ff=vnoise(p*14.0); vec3 wall=wall_c*mix(0.7,1.15,g); float h=0.0; float ro=0.85;
	if(rivet>0.5){ // 互い違いに継いだ鉄板。縁に沿って鋲が並び、継ぎ目から錆と緑青が垂れる
		vec2 b=q/vec2(cell.x,cell.y*0.5); b.x+=0.5*mod(floor(b.y),2.0); vec2 bf=0.5-abs(fract(b)-0.5); vec2 m=bf*vec2(cell.x,cell.y*0.5); float sm=max(smoothstep(0.05,0.02,m.x),smoothstep(0.05,0.02,m.y));
		vec2 s=fract(q/0.42)-0.5; float row=max(smoothstep(0.07,0.05,abs(m.x-0.18))*smoothstep(0.16,0.12,abs(s.y)),smoothstep(0.07,0.05,abs(m.y-0.18))*smoothstep(0.16,0.12,abs(s.x)));
		float drip=smoothstep(0.35,0.75,vnoise(vec3(q.x*2.2,q.y*0.25,id)))*fract(b.y); wall*=mix(1.0,0.62+0.7*hash13(vec3(floor(b),6.0)),mid)*(0.85+0.3*ff*near); wall=mix(wall,vec3(0.05,0.13,0.10),drip*0.55*mid); wall*=1.0-0.7*sm*mid; wall*=1.0+0.8*row*near; h+=(row*0.03-sm*0.02)*mid; ro=0.42+0.3*drip;
	}else if(wall_c.r>wall_c.b*1.35){ vec2 b=q/vec2(0.44,0.15); b.x+=0.5*mod(floor(b.y),2.0); vec2 bf=0.5-abs(fract(b)-0.5);
		float m=max(smoothstep(0.05,0.02,bf.x),smoothstep(0.14,0.06,bf.y))*near;
		wall*=mix(1.0,0.7+0.6*hash13(vec3(floor(b),2.0)),near); wall=mix(wall,vec3(0.42,0.39,0.35),m*0.6); h-=m*0.008;
	}else{ wall*=mix(1.0,0.88+0.24*ff,near); h+=ff*0.004*near; }
	if(side<0.5&&rivet<0.5){ // 屋上: 防水の敷き板に、水たまりの跡
		vec2 tf=abs(fract(p.xz/1.5)-0.5); float sm=smoothstep(0.46,0.49,max(tf.x,tf.y));
		wall=vec3(0.27,0.27,0.26)*mix(0.75,1.1,g)*(0.9+0.2*ff)*(1.0-0.35*sm*mid)*(1.0-0.3*smoothstep(0.5,0.7,fbm(p*0.13+id)));
	}
	wall*=1.0-0.35*smoothstep(0.45,0.8,vnoise(vec3(q.x*1.7,q.y*0.12,id)))*side; // 雨だれ
	wall*=1.0-0.4*smoothstep(1.6,0.0,p.y)*side; // 足元の汚れ
	float band=side*smoothstep(0.05,0.03,abs(f.y-0.04)); wall*=1.0-0.35*band*mid; h+=band*0.05*mid;
	// 1階は大きな店先と扉
	float ground=step(abs(ij.y),0.1)*shop; float door=ground*step(0.72,hash13(vec3(ij.x,id,3.0)));
	vec4 r=mix(vec4(0.17,0.83,0.24,0.86),vec4(0.07,0.93,0.06,0.9),ground); r=mix(r,vec4(0.24,0.76,0.0,0.76),door);
	vec2 aa=fwidth(e)+0.002;
	float w=side*smoothstep(r.x-aa.x,r.x+aa.x,f.x)*smoothstep(r.y+aa.x,r.y-aa.x,f.x)*smoothstep(r.z-aa.y,r.z+aa.y,f.y)*smoothstep(r.w+aa.y,r.w-aa.y,f.y);
	vec2 in_f=(f-r.xz)/(r.yw-r.xz); vec2 edge=min(in_f,1.0-in_f)*(r.yw-r.xz)*cell;
	if(rivet>0.5){ float wide=length(vec2(dot(dFdx(p),rt),dot(dFdy(p),rt)))/max(length(vec2(dFdx(turn),dFdy(turn))),1e-5); vec2 o=(f-0.5)*vec2(wide,cell.y); float rim=clamp(min(wide,cell.y)*0.32,0.2,1.3)-length(o); w=side*smoothstep(-0.02,0.02,rim)*step(0.35,hash13(vec3(ij,3.0))); edge=vec2(max(rim-0.06,0.0)); } // 丸い窓 (wide: 筒の太さごとの、ひと区切りの幅)。ところどころは塞がっている
	float mull=smoothstep(0.03,0.02,abs(in_f.x-0.5)*(r.y-r.x)*cell.x);
	float frame=w*max(smoothstep(0.09,0.07,min(edge.x,edge.y)),mull*(1.0-door));
	// 窓の奥の部屋(視線を箱の内側に当てる)
	vec3 rd=normalize(vec3(dot(ray,rt),ray.y,-dot(ray,fn))); rd.z=max(rd.z,0.02);
	float rnd=hash13(vec3(ij+0.5,id+floor(fn.x*2.0+fn.z*5.0+0.5))); float on=step(1.0-lit_rate,rnd);
	vec3 pos=vec3(f*cell,0.0); vec3 room=vec3(cell,2.6+rnd*1.5);
	vec3 t=vec3((step(0.0,rd.x)*room.x-pos.x)/(abs(rd.x)<1e-4?1e-4:rd.x),(step(0.0,rd.y)*room.y-pos.y)/(abs(rd.y)<1e-4?1e-4:rd.y),room.z/rd.z);
	float tm=min(t.x,min(t.y,t.z)); vec3 hit=pos+rd*tm; float rr=hash13(vec3(ij,id+9.0));
	vec3 inn=mix(vec3(0.55,0.5,0.42),vec3(0.35,0.42,0.5),rr);
	if(tm==t.y) inn=rd.y>0.0?vec3(0.75):vec3(0.24,0.16,0.10);
	else if(tm==t.z){ inn*=0.85; if(hit.y<1.0+rr&&abs(hit.x-room.x*(0.3+0.4*rr))<0.55) inn=mix(vec3(0.25,0.12,0.07),vec3(0.12,0.2,0.3),rr); }
	inn*=1.0-0.5*hit.z/room.z;
	float blind=step(0.55,hash13(vec3(ij,id+21.0)))*(1.0-ground)*step(1.0-hash13(vec3(ij,id+22.0))*0.8,in_f.y);
	inn=mix(inn,vec3(0.62,0.58,0.5)*(0.8+0.2*sin(q.y*70.0)),blind);
	inn=mix(inn*vec3(0.10,0.12,0.15),inn*lit_c,on);
	vec3 far_c=mix(vec3(0.03,0.045,0.06),lit_c*0.4,on); inn=mix(far_c,inn,mid);
	// ガラスは空を映す: 見上げる向きほど青く濃く、浅い角度ほど強く映り込む。板ごとにわずかに傾いていて、映り込みが揃わない
	float fr=0.07+0.93*pow(1.0-max(dot(NORMAL,VIEW),0.0),4.0);
	vec3 rf=reflect(normalize(ray),fn); float tilt=(rnd-0.5)*0.22;
	vec3 sky=mix(haze_col*1.15,haze_col*vec3(0.42,0.6,1.0)*0.75,smoothstep(-0.05,0.75,rf.y+tilt))*fr*(0.85+0.3*rr);
	float glass=w*(1.0-frame); float rev=1.0-0.65*smoothstep(0.84,0.97,in_f.y); // 窓は壁より奥にあり、上の縁に影が落ちる
	vec3 fc=mix(wall_c*0.35+0.05,vec3(0.10,0.06,0.04),door);
	ALBEDO=mix(mix(wall,fc,frame),mix(inn*0.2*rev*(1.0-0.6*fr*day),vec3(0.12,0.07,0.04),door*step(in_f.y,0.7)),glass);
	EMISSION=glass*(inn*on*energy*mix(mix(vec3(1.3),vec3(2.4,1.5,0.7),earthly),vec3(0.12),day)+sky*1.5*rev)*(1.0-door*step(in_f.y,0.7));   // 昼は部屋の明かりより空の映り込みが勝つ
	ROUGHNESS=mix(ro,0.08,glass); METALLIC=metal*(1.0-glass)*0.5; SPECULAR=mix(0.35,0.7,glass);
	h-=w*0.09*mid; h+=frame*0.05*mid;
	NORMAL=bump(NORMAL,VERTEX,h*mid);
	ALBEDO=enc(ALBEDO); EMISSION=enc(EMISSION);
}
