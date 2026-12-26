// 魔法陣の図形。p は -1..1、戻り値は (線の明るさ, まわりの光)
float h1(float x){ return fract(sin(x*127.1+3.7)*43758.5453); }
float seg(vec2 p,vec2 a,vec2 b){ vec2 q=p-a,d=b-a; return length(q-d*clamp(dot(q,d)/max(dot(d,d),1e-5),0.0,1.0)); }
vec2 turned(vec2 p,float a){ float c=cos(a),s=sin(a); return vec2(p.x*c-p.y*s,p.x*s+p.y*c); }
// 3x3の点を一筆でつないだ、架空の文字
float rune(vec2 q,float id){
	float d=9.0; vec2 a=floor(vec2(h1(id),h1(id+41.3))*3.0)-1.0;
	for(int i=0;i<4;i++){ vec2 b=floor(vec2(h1(id*1.7+float(i)*3.1),h1(id*2.3+float(i)*7.7))*3.0)-1.0; d=min(d,seg(q,a*vec2(0.5,0.68),b*vec2(0.5,0.68))); a=b; }
	return d;
}
float band(vec2 p,float mid,float hh,float n,float seed,float spin){
	float a=fract(atan(p.y,p.x)/6.2831853+1.0+spin)*n;
	return rune(vec2((fract(a)-0.5)*6.2831853*mid/n,length(p)-mid)/hh,floor(a)+seed)*hh;
}
float star(vec2 p,int n,int skip,float r,float grow){
	float d=9.0,st=6.2831853/float(n);
	for(int i=0;i<n;i++){ vec2 a=vec2(sin(float(i)*st),cos(float(i)*st))*r,b=vec2(sin(float(i+skip)*st),cos(float(i+skip)*st))*r; d=min(d,seg(p,a,mix(a,b,grow))); }
	return d;
}
float dots(vec2 p,int n,float r,float size){
	float st=6.2831853/float(n),a=atan(p.x,p.y); a=(fract(a/st+0.5)-0.5)*st;
	return abs(length(vec2(sin(a),cos(a))*length(p)-vec2(0.0,r))-size);
}
vec2 sigil(vec2 p,int n,float seed,float open,float t){
	float r=length(p),aa=fwidth(p.x)+fwidth(p.y),an=atan(p.y,p.x)/6.2831853+0.5;
	vec2 sum=vec2(0.0);
	float grow=smoothstep(0.35,0.9,open);
	vec2 p1=turned(p,t*0.35),p2=turned(p,-t*0.5);
	float lines[9];
	lines[0]=abs(r-0.96); lines[1]=abs(r-0.915); lines[2]=band(p,0.845,0.05,54.0,seed,t*0.03);
	lines[3]=abs(r-0.775); lines[4]=star(p1,n,2,0.775,grow); lines[5]=dots(p1,n,0.775,0.055);
	lines[6]=min(abs(r-0.44),abs(r-0.33)); lines[7]=band(p,0.385,0.042,30.0,seed+90.0,-t*0.06); lines[8]=min(star(p2,n,1,0.33,grow),star(p2,n,n/2,0.33,grow));
	float wide[9]={0.011,0.004,0.0055,0.006,0.0065,0.006,0.005,0.0045,0.004};
	for(int i=0;i<9;i++){
		float shown=step(fract(an+float(i)*0.37),clamp(open*1.9-float(i)*0.1,0.0,1.0));   // 1本ずつ円周に沿って描かれる
		float w=wide[i];
		sum+=vec2(smoothstep(w+aa,w*0.4,lines[i])*min(1.0,w*3.0/aa+0.25),exp(-lines[i]*42.0)*0.3)*shown;
	}
	float tick=step(0.5,fract(an*144.0))*smoothstep(0.012,0.006,abs(r-0.937))*step(an,open);
	sum.x+=tick*0.6; sum.y+=exp(-r*3.5)*0.35*open;
	return sum*step(r,1.0);
}
