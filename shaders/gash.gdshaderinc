// 穴を開けない技が、地面に残す浅い跡。見た目だけで、地面の高さも当たりも変えない。種類の番号は world/scars.gd の Mark
// v は跡の中心から測った地面の上の位置 (m)、r は跡の半径。col を塗り、地面の傾き (m あたりの高さの差) を返す
vec2 gash(int kind,vec2 v,float r,float mid,float fine,float grain,float dist,inout vec3 col){
	float d=max(length(v),0.01), a=atan(v.y,v.x), near=smoothstep(260.0,40.0,dist); vec2 out_=v/d, side=vec2(-out_.y,out_.x);
	vec3 soil=vec3(0.115,0.090,0.066)*(0.45+0.6*fine+0.5*grain);
	if(kind==1){ // 引きはがされた浅いくぼみ。縁が低く盛り上がり、ひびが外へ走る
		float q=d/(r*0.42)+(mid-0.5)*0.3; if(q>2.6) return vec2(0.0);
		float u=a*1.75+(mid-0.5)*0.7+(fine-0.5)*0.2, gap=abs(fract(u)-0.5)/1.75*d; float crack=smoothstep(0.22,0.05,gap)*smoothstep(0.6,1.0,q)*smoothstep(2.6,1.3,q)*near;
		col=mix(col,soil*mix(0.72,1.15,smoothstep(0.2,1.1,q)),smoothstep(1.4,0.95,q)*0.92); col*=1.0-0.75*crack;
		if(q<1.0) return out_*1.1*q*(1.0-q*q); return out_*0.28*sin((q-1.0)*13.96)*step(q,1.45); }
	if(kind==2){ // 根が突き破って、土が筋に盛り上がった
		float f=d/r; if(f>1.1) return vec2(0.0);
		float u=a*1.4324+f*1.6+(mid-0.5)*0.9; float w=(fract(u)-0.5)/1.4324*d/(r*0.045*(1.15-f*0.7)); float k=exp(-w*w)*smoothstep(1.05,0.7,f+(mid-0.5)*0.4)*smoothstep(0.02,0.12,f);
		col=mix(col,soil,smoothstep(0.12,0.5,k)*0.92); col*=1.0-0.7*smoothstep(0.16,0.04,abs(w+(fine-0.5)*0.5))*k*near; return side*(-1.1*w*k); }
	if(kind%16==4){ // 光の矢の群れの跡: 飛んできた向きにそろった、細長い浅いくぼみ。奥の縁に土が寄る
		float w=float(kind/16)/255.0*6.2831853, c=r*0.13; vec2 ax=vec2(cos(w),sin(w)), q=vec2(dot(v,ax),dot(v,vec2(-ax.y,ax.x))); vec2 tilt=vec2(0.0);
		q.x*=0.55; q.x+=c*fract(sin(floor(q.y/c)*12.99)*43.76); vec2 id=floor(q/c), h=fract(sin(vec2(dot(id,vec2(127.1,311.7)),dot(id,vec2(269.5,183.3))))*43758.5453); if(length((id+0.5)*c/vec2(0.55,1.0))>r*(0.7+0.35*h.x)||fract(h.x*7.3+h.y*3.1)<0.22) return tilt; // 列にならないよう、段ごとにずらし、ところどころ抜く
		vec2 p=(q-(id+0.24+h*0.52)*c)/vec2(0.55,1.0)/(c*(0.55+0.55*h.y)); vec2 e=p/vec2(0.66,0.14); float g=length(e)+(fine-0.5)*0.35;
		col=mix(col,soil*mix(0.22,0.8+0.5*smoothstep(0.0,0.7,e.x),smoothstep(0.35,1.1,g)),smoothstep(1.5,1.0,g)*0.95); if(g<1.3) tilt=(e.x*ax*0.35+e.y*vec2(-ax.y,ax.x))*1.3*(1.0-g*g*0.6);
		return tilt; }
	// 剣の刺さった跡。細い切れ込みと、わずかにめくれた土
	float c=r*0.27; vec2 id=floor(v/c); vec2 h=fract(sin(vec2(dot(id,vec2(127.1,311.7)),dot(id,vec2(269.5,183.3))))*43758.5453); vec2 p=v-(id+0.3+h*0.4)*c; if(length((id+0.5)*c)>r) return vec2(0.0);
	float t=h.x*6.2832; vec2 x=vec2(cos(t),sin(t)); vec2 e=vec2(dot(p,x)/(r*0.030),dot(p,vec2(-x.y,x.x))/(r*0.0036)); float g=length(e)+(fine-0.5)*0.5;
	col=mix(col,soil,smoothstep(3.2,1.4,length(e*vec2(1.0,0.5)))*0.8); col*=1.0-0.9*smoothstep(1.1,0.7,g); return vec2(0.0);
}
