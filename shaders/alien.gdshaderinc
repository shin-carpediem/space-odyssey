// 地球でない星の地表。文明ごとに、地面そのものが見慣れない理屈でできている。模様は歩く目の高さから宇宙まで、同じものが続いて見える
// style は Themes.LOOK の番号
// 1近未来: 等高線に光を通した段丘  2電脳: 黒曜石の六角と走る信号  3古代: 金の筋の走る大理石  4蒸気: 緑青と錆に埋もれた歯車の化石
// 5菓子: 渦を巻く飴と、重ね菓子の崖  6機械: 継ぎ合わせた鋼板と回路  7水晶: 面ごとに色の変わる結晶
vec2 cube_uv(vec3 d){ vec3 a=abs(d); return a.y>=max(a.x,a.z)?d.xz/a.y:(a.x>=a.z?d.zy/a.x:d.xy/a.z); } // 面の境でしか途切れない平らな座標
float hash2(vec2 p){ vec3 q=fract(vec3(p.xyx)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float line(float x,float w,float aa){ return smoothstep(w+aa,w,abs(x))*clamp(w*2.5/(w+aa),0.0,1.0); } // 遠くでは細らせず、淡くする
vec4 hexes(vec2 p){ const vec2 s=vec2(1.0,1.7320508); vec4 c=floor(vec4(p,p-vec2(0.5,1.0))/s.xyxy)+0.5; vec4 h=vec4(p-c.xy*s,p-(c.zw+0.5)*s);
	vec4 o=dot(h.xy,h.xy)<dot(h.zw,h.zw)?vec4(h.xy,c.xy):vec4(h.zw,c.zw+0.5); vec2 q=abs(o.xy); return vec4(0.5-max(dot(q,s*0.5),q.x),o.zw,0.0); } // 縁までの距離、番号
vec3 rainbow(float t){ return 0.5+0.5*cos(6.2832*(t+vec3(0.0,0.33,0.67))); }

void alien(int style,vec3 up,vec3 view,float R,float h,float dist,float rocky,float big,float mid,float patch_n,vec4 g1,vec4 g2,vec4 g3,float t,inout vec3 col,inout float bh,inout float ro,inout float metal,inout vec3 glow){
	vec2 q=cube_uv(up)*R; vec2 fw=fwidth(q); float aa=clamp(max(fw.x,fw.y),0.004,200.0); // 面の境で跳ねた値は使わない
	if(aa>100.0) aa=dist*0.002;
	float flat_k=1.0-rocky; float fine_k=smoothstep(0.6,0.05,aa); float lum=dot(col,vec3(0.3,0.6,0.1));
	if(style==6){
		vec2 c=floor(q/9.0); vec2 f=fract(q/9.0)*9.0; float s=hash2(c); float n=s<0.35?1.0:(s<0.7?2.0:4.0); // 大板・四つ割り・小板
		vec2 sub=floor(f/(9.0/n)); vec2 sf=fract(f/(9.0/n))*(9.0/n); vec2 e=min(sf,9.0/n-sf); float d=min(e.x,e.y); float id=hash2(c*7.0+sub+3.0); float far_k=smoothstep(0.8,4.0,aa); vec2 w2=q/520.0; float hb=hash2(floor(w2)+11.0); float nb=hb<0.25?1.0:(hb<0.6?2.0:4.0); vec2 w3=fract(w2)*nb; float slab=hash2(floor(w2)*5.0+floor(w3)+2.0); float gap=line((0.5-max(abs(fract(w3.x)-0.5),abs(fract(w3.y)-0.5)))*520.0/nb,2.5,aa); // 遠くでは小さな板をならし、大小の大板の継ぎ目に替える
		float seam=line(d,0.045,aa); float bolt=smoothstep(0.09,0.05,length(e-0.45))*fine_k;
		vec3 plate=vec3(0.13,0.14,0.16)*mix(0.35+1.5*id*id,0.45+1.1*slab,far_k)*(1.0-0.6*gap)*(0.75+0.5*g2.b); plate=mix(plate,vec3(0.24,0.11,0.05)*(0.6+0.8*g1.g),smoothstep(0.55,0.8,patch_n+(g2.g-0.4)*0.5)*0.7); // 錆
		float bus=line(abs(sf.x-4.5/n)-0.35,0.06,aa)*step(0.62,id)+line(abs(sf.y-4.5/n)-0.35,0.06,aa)*step(id,0.22);
		float run=smoothstep(0.85,1.0,fract((sf.x+sf.y)*0.05+id*9.0-t*0.25));
		vec3 cliff=vec3(0.15,0.16,0.18)*(0.6+0.8*g2.b)*(0.7+0.5*step(0.5,fract(h/3.0))); // 切り立った所は、機関の断面のような層
		col=mix(plate*(1.0-0.75*seam)*(1.0+0.6*bolt),cliff,rocky);
		glow+=vec3(1.0,0.42,0.08)*(bus*(0.25+1.6*run)*(1.0-far_k)+gap*far_k*step(0.55,slab)*0.35)*flat_k+vec3(1.0,0.35,0.06)*line(fract(h/12.0)-0.5,0.012,aa*0.1)*rocky*0.9;
		bh+=(id*0.10*fine_k-seam*0.05*fine_k+bolt*0.03+bus*0.02)*flat_k+rocky*0.25*step(0.5,fract(h/3.0)); ro=mix(0.42,0.6,g1.g); metal=0.12;
	}else if(style==4){
		vec2 c=floor(q/150.0); vec2 o=vec2(hash2(c),hash2(c+17.0))*0.4+0.3; vec2 f=q-(c+o)*150.0; float r=22.0+24.0*hash2(c+5.0); float d=length(f); float an=atan(f.y,f.x)+hash2(c+9.0)*6.28;
		float n=floor(r*0.7); float tooth=smoothstep(-0.35,0.35,sin(an*n)); float rim=r+3.2*tooth; float gear=smoothstep(aa+0.4,-aa-0.4,d-rim); float hole=smoothstep(aa+0.4,-aa-0.4,d-r*0.16);
		float spoke=smoothstep(0.55,0.75,abs(sin(an*3.0))); float web=smoothstep(r*0.24,r*0.24+1.0,d)*smoothstep(r*0.78,r*0.78-1.0,d)*spoke; gear*=(1.0-hole)*(1.0-web); gear*=step(0.25,hash2(c+31.0))*flat_k; // 歯車の化石
		float pat=smoothstep(0.42,0.62,patch_n*0.5+big*0.5+(g2.g-0.4)*0.25);
		vec3 rust=mix(vec3(0.30,0.11,0.035),vec3(0.42,0.22,0.09),g1.g+0.2*mid), verd=mix(vec3(0.05,0.22,0.19),vec3(0.22,0.46,0.38),g2.b);
		col=mix(col*vec3(1.0,0.86,0.66),rust,0.55*flat_k); col=mix(col,verd,pat*mix(0.55,0.75,rocky)); col=mix(col,mix(rust*0.7,vec3(0.5,0.31,0.11),0.6)*(0.55+0.75*g2.b),rocky*(1.0-pat));
		col=mix(col,mix(vec3(0.40,0.24,0.09),verd,smoothstep(0.35,0.7,g2.g+pat*0.4))*(0.6+0.6*g1.b),gear); col*=1.0-0.5*line(d-rim,0.7,aa)*step(0.25,hash2(c+31.0))*flat_k;
		bh+=gear*0.9*smoothstep(0.0,0.6,1.0-aa); metal=0.15*gear; ro=mix(0.85,0.45,gear);
	}else if(style==1){
		float w=h/9.0+(big-0.5)*1.2+(mid-0.5)*0.25; float band=fract(w); float aw=max(fwidth(w),0.0005); if(aw>0.4) aw=0.4;
		float ring=line(band-0.5,0.018,aw); float main_k=step(0.8,hash2(vec2(floor(w),3.0)));
		vec3 lay=mix(vec3(0.42,0.13,0.05),vec3(0.62,0.30,0.14),hash2(vec2(floor(w),1.0))); lay=mix(lay,vec3(0.62,0.55,0.50),step(0.82,hash2(vec2(floor(w),7.0)))*0.8); // ときどき白い塩の層
		col=mix(col,lay*(0.55+0.6*mix(g2.g,g2.b,rocky)+0.3*g1.g),mix(0.72,0.95,rocky)); col*=mix(1.0,0.62,smoothstep(0.25,0.0,band)); // 段の影
		glow+=mix(vec3(0.05,0.75,0.95),vec3(0.4,1.0,1.0),main_k)*ring*(0.10+0.9*main_k*smoothstep(0.55,1.0,vnoise(vec3(q*0.02,t*0.4))))*smoothstep(0.7,0.2,aw);
		bh+=smoothstep(0.1,0.6,band)*mix(0.1,0.7,rocky)*smoothstep(500.0,60.0,dist);
	}else if(style==7){
		float fa=g3.b, fb=g2.b; float ang=dot(view,normalize(vec3(fa-0.5,fb-0.5,0.6))); // 結晶の面は、見る向きで色が変わる
		vec3 ir=rainbow(fa*1.6+fb*0.5+ang*0.9+big); ir=mix(vec3(dot(ir,vec3(0.33))),ir,0.8);
		col=mix(col,vec3(0.10,0.09,0.30)+ir*vec3(0.42,0.34,0.62),mix(0.5,0.85,rocky)); col*=0.45+1.0*fb;
		float v=abs(vnoise(vec3(q*0.045,1.0))+0.35*(patch_n-0.5)-0.5); float vein=line(v,0.006,aa*0.05); float beat=0.35+0.65*pow(0.5+0.5*sin(dot(q,vec2(0.021,0.017))-t*1.1),4.0);
		glow+=mix(vec3(0.15,0.75,1.0),vec3(0.85,0.25,1.0),big)*(vein*0.7+smoothstep(0.05,0.0,v)*0.10)*beat;
		bh+=(fb*0.55+g1.b*0.06*fine_k)*smoothstep(260.0,20.0,dist)+fa*2.2*smoothstep(15.0,60.0,dist)*smoothstep(900.0,200.0,dist); ro=mix(0.38,0.2,fb); 
	}else if(style==3){
		float m1=abs((vnoise(vec3(q*0.011,3.0))+0.6*(big-0.5))-0.5), m2=abs(vnoise(vec3(q*0.09,4.0))+0.5*(mid-0.5)-0.5);
		vec3 marble=mix(vec3(0.56,0.53,0.48),vec3(0.30,0.31,0.34),smoothstep(0.16,0.0,m2)*0.55)*(0.6+0.55*g2.b); float gold=max(line(m1,0.010,aa*0.012),line(m2,0.012,aa*0.09)*0.6);
		float bare=max(rocky,smoothstep(0.56,0.66,patch_n)*0.9); col=mix(col,marble,bare*0.92); col=mix(col,vec3(0.75,0.48,0.12)*(0.7+0.5*g1.b),gold*bare); metal=0.2*gold*bare; ro=mix(ro,0.35,gold*bare); glow+=vec3(0.9,0.55,0.12)*gold*bare*0.10;
	}else if(style==5){
		vec2 c=floor(q/46.0); vec2 f=fract(q/46.0)-0.5+(vec2(hash2(c),hash2(c+4.0))-0.5)*0.3; float l=length(f); float an=atan(f.y,f.x); float rr=0.18+0.13*hash2(c+2.0); float disc=smoothstep(rr+aa/46.0,rr-aa/46.0,l)*step(0.55,hash2(c+8.0))*flat_k*smoothstep(9.0,3.0,aa); // 埋まった渦巻き飴
		float sw=smoothstep(-0.25,0.25,sin(an*4.0+l*46.0*(hash2(c)>0.5?1.0:-1.0))); vec3 hue=hash2(c+6.0)<0.4?vec3(0.75,0.05,0.10):(hash2(c+6.0)<0.7?vec3(0.06,0.55,0.42):vec3(0.75,0.32,0.03));
		float mar=vnoise(vec3(q*0.018+vec2(mid,big)*2.6,2.0)); float mb=mix(smoothstep(0.35,0.65,0.5+0.5*sin(mar*26.0)),smoothstep(0.35,0.65,0.5+0.5*sin(vnoise(vec3(q*0.0045,6.0))*30.0)),smoothstep(1.0,5.0,aa)); vec3 cream=mix(vec3(0.68,0.20,0.32),vec3(0.74,0.60,0.50),mb); cream=mix(cream,vec3(0.34,0.62,0.54),smoothstep(0.58,0.75,big+0.2*(mar-0.5))*0.7);
		float y=h/5.5+(mid-0.5)*0.9; float la=hash2(vec2(floor(y),2.0)); vec3 cake=la<0.35?vec3(0.13,0.05,0.022):(la<0.6?vec3(0.70,0.57,0.40):(la<0.8?vec3(0.68,0.20,0.28):vec3(0.42,0.23,0.09))); cake*=0.7+0.5*g2.g; float drip=smoothstep(0.0,0.12,fract(y)-0.1*vnoise(vec3(q*0.35,9.0))); // 重ね菓子の断面
		col=mix(cream*(0.72+0.4*g1.g),cake*mix(0.6,1.0,drip),rocky); col=mix(col,mix(vec3(0.74,0.70,0.64),hue,sw),disc); float sugar=pow(max(sin(hash13(floor(vec3(q*55.0,1.0)))*60.0+dot(view,vec3(9.0,14.0,21.0))),0.0),30.0)*fine_k*smoothstep(30.0,3.0,dist);
		glow+=vec3(1.0,0.95,0.9)*sugar*0.22*(1.0-disc)*step(0.7,hash2(floor(q*55.0))); ro=mix(0.6,0.12,disc); bh+=disc*(0.35+0.05*sw)*smoothstep(1.0,0.1,aa)+mb*0.05*flat_k*fine_k;
	}else if(style==2){
		vec4 x=hexes(q/7.0); float id=mix(hash2(x.yz),0.5,smoothstep(0.8,3.0,aa)); float e=x.x*7.0; float edge=line(e,0.05,aa); float wave=pow(max(0.0,sin(length(q-floor(q/600.0)*600.0-300.0)*0.035-t*1.6+hash2(floor(q/600.0))*6.28)),18.0)*step(0.45,hash2(floor(q/600.0)+3.0)); float on=step(0.86,id);
		vec3 glass=vec3(0.035,0.025,0.06)*(0.6+1.2*id)+col*0.18; col=mix(glass*(0.7+0.5*g1.b),vec3(0.05,0.03,0.09)*(0.4+1.1*g2.b),rocky);
		vec3 neon=mix(vec3(1.0,0.05,0.62),vec3(0.05,0.75,1.0),smoothstep(0.4,0.6,big)); glow+=neon*(edge*(0.10+1.5*wave+0.8*on)+on*0.10*smoothstep(0.0,2.5,e)*smoothstep(3.0,0.3,aa))*flat_k;
		vec2 v=vec2(q.x+q.y,h)/vec2(1.6,1.0); float col_id=hash2(vec2(floor(v.x),5.0)); float rain=pow(fract(v.y*0.045+t*(0.10+0.2*col_id)+col_id*7.0),9.0); glow+=neon*rain*smoothstep(0.30,0.20,abs(fract(v.x)-0.5))*step(0.55,col_id)*step(0.35,fract(v.y*1.4))*rocky*1.1*smoothstep(3.0,0.4,aa); // 崖を流れ落ちる信号
		bh+=(id*0.22-edge*0.05)*flat_k*smoothstep(0.7,0.1,aa); ro=mix(0.16,0.4,rocky); 
	}
}
