// 水晶の星の地面と海。大きさの違う劈開面を重ね、歩く目の高さから宇宙まで、同じ理屈の面が続いて見える
// deep: 海面からの高さ / rift: 割れ目の底への近さ (Gem.glowing) / face: 面の向き (NORMAL の代わりに使う)
void gem_ground(vec3 up,vec3 n,vec3 v,float r,float deep,float rift,float dist,float rocky,float t,out vec3 col,out float ro,out vec3 glow,out vec3 face){
	vec2 q=cube_uv(up)*r; vec3 lay=up, at=up*(r+deep), ax=dFdx(at), ay=dFdy(at); if(dot(n,up)<0.80&&dist<1500.0){ vec3 m=abs(n); lay=n; q=m.x>m.y&&m.x>m.z?at.yz:m.y>m.z?at.zx:at.xy; } // 急な斜面には横から貼る。真上から貼ると、面が縦に伸びて垂れて見える。継ぎ目は、面の境目にまぎれる
	vec3 la=abs(lay); bool lx=la.x>la.y&&la.x>la.z, ly=la.y>la.z; vec2 gx=lx?ax.yz:ly?ax.zx:ax.xy, gy=lx?ay.yz:ly?ay.zx:ay.xy; // 貼り方の継ぎ目で跳ねない、細かさの目安。跳ねると、継ぎ目に点線が出る
	vec3 tx=normalize(cross(lay,vec3(0.31,0.8,0.52))), ty=cross(lay,tx); float day=smoothstep(-0.1,0.3,dot(up,air_sun));
	float close=smoothstep(26.0,5.0,dist), wide=smoothstep(25.0,110.0,dist), high=smoothstep(700.0,2600.0,dist), ice=smoothstep(0.30,0.08,deep)*smoothstep(-0.5,-0.2,deep)*(1.0-high); // ice: 海。平らに磨かれた一枚の結晶
	n=normalize(mix(n,up,high*0.75)); rocky*=1.0-high; // 遠くの粗い網は面を拾いそこねるので、面の向きは絵の側だけで作る
	vec4 a=textureGrad(facets,q/74.0,gx/74.0,gy/74.0), b=textureGrad(facets,q.yx/690.0+0.37,gx.yx/690.0,gy.yx/690.0), c=high>0.0?texture(facets,q/(r*1.7)+0.11):vec4(0.5), d=close>0.0?textureGrad(facets,q.yx/8.3,gx.yx/8.3,gy.yx/8.3):vec4(0.5); // 6m・56m・星の七分の一・70cm の面
	vec2 k=(b.rg-0.5)*mix(0.40*wide,0.8,high)+(c.rg-0.5)*1.5*high+(a.rg-0.5)*0.8*(1.0-high)+(d.rg-0.5)*0.45*close; k*=mix(1.0,0.06,ice);
	face=normalize(n+tx*k.x+ty*k.y); vec3 rf=refract(-v,face,0.67); if(ice>0.0) rf=normalize(mix(rf,refract(-v,up,0.67),ice)); vec2 go=vec2(dot(rf,tx),dot(rf,ty))/max(-dot(rf,up),0.35); // 海は平らに磨かれているので、奥の割れ目がぎざぎざにずれない
	float id=mix(mix(a.a,b.a,0.4*wide),mix(c.a,b.a,0.3),high); vec3 hue=gem_hue(up,mix(mix(0.5,b.a,wide),c.a,high)); vec3 hot=gem_hot(hue,up,b.a); // 大きな面 (wide) は、足もとでは縁の画素が見えるので淡くする
	float w1=mix(23.0,61.0,ice); vec4 in1=textureGrad(facets,(q+go*mix(2.6,5.0,ice))/w1+0.6,gx/w1,gy/w1); // 面の奥に見える、内側の割れ目
	col=hue*(0.13+0.80*id*id)*(0.35+0.9*in1.a);
	vec3 inner=normalize(face+tx*(in1.r-0.5)*1.7+ty*(in1.g-0.5)*1.7); float spark=pow(max(dot(reflect(-air_sun,inner),v),0.0),24.0)*day*(1.0-high); // 奥の面が日を返す
	float nv=max(dot(face,v),0.0); float f=0.05+0.50*pow(1.0-nv,5.0);
	glow=gem_env(reflect(-v,face),1.0-high)*f*(0.4+0.8*id)+(hue*0.9+0.04)*spark+hue*0.10*in1.a*day;
	float rim=smoothstep(0.05,0.0,a.b)*smoothstep(160.0,20.0,dist)+smoothstep(0.04,0.0,d.b)*close*0.25; vec3 bev=reflect(-v,normalize(n+tx*(a.r-0.5)*2.2+ty*(a.g-0.5)*2.2));
	glow+=rim*(1.0-ice)*((hue+0.30)*pow(max(dot(bev,air_sun),0.0),24.0)*day*0.45+sky_col*0.05*smoothstep(0.7,0.98,dot(bev,up))); // 縁は、日か空を返す所だけ光る
	float beat=0.45+0.55*pow(0.5+0.5*sin(dot(up,vec3(31.0,47.0,23.0))-t*0.5),2.0);
	float cut=smoothstep(0.42,0.80,rift)*(1.0-high)*(1.0-0.75*rocky); if(cut>0.0){ // 大地の割れ目。底へ向かって暗く沈み、奥に光がある
		float core=smoothstep(0.84,1.04,rift+(in1.a-0.5)*0.30); col*=1.0-0.6*cut; glow=mix(glow,glow*0.4,cut)+hot*(core*(0.10+0.75*in1.a*in1.a+0.5*smoothstep(0.07,0.0,in1.b))+0.10*cut*in1.a)*beat*(1.0+2.6*(1.0-day))+hot*cut*0.10*(1.0-day); } // 夜は、奥の光が勝つ
	if(ice>0.0){ // 海: 磨かれた面の下に、深さの違う割れ目が重なって沈む
		vec4 in2=textureGrad(facets,(q+go*17.0).yx/210.0,gx.yx/210.0,gy.yx/210.0); vec3 sea_c=hue*(0.05+0.30*in2.a*in2.a)*(0.5+0.6*in1.a); float l1=split(in1.b,0.030,dist*0.0012)*smoothstep(420.0,40.0,dist), l2=split(in2.b,0.030,dist*0.0004)*smoothstep(1500.0,200.0,dist);
		col=mix(col,sea_c,ice); glow=mix(glow,gem_env(reflect(-v,face),0.0)*(0.04+0.55*pow(1.0-nv,5.0))+hue*spark*0.8+(sky_col*0.03+hue*0.38)*l1*(0.3+0.7*in1.a)+hot*l2*0.45*beat+hue*0.12*in2.a*day,ice);
	}
	ro=mix(mix(0.18,0.36,id),0.10,ice); ro=mix(ro,0.42,smoothstep(300.0,1500.0,dist));
}
