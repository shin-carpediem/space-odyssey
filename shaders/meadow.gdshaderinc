// 地球の野の地面の色。めくれた大地 (peel) が、まわりの地面と同じ色でつながるように、terrain.gdshader の色の決め方から、なだらかな野の分だけを写したもの。あちらの色を変えたら、ここも合わせる
// lp: 星の中心から見た場所 / damp: 湿り気 (planet.gd の moisture) / dist: 目からの隔たり
uniform vec3 c_low; uniform vec3 c_mid; uniform float R=4000.0; uniform float amp=1.0; uniform float sea=0.0; global uniform float game_time;
uniform sampler2D tex: repeat_enable,filter_linear_mipmap_anisotropic; uniform sampler2D ground: repeat_enable,filter_linear_mipmap_anisotropic;
vec3 lin(vec3 c){ return pow(c,vec3(1.75)); }
float tri(vec3 p,vec3 w){ return texture(tex,p.yz).r*w.x+texture(tex,p.zx).r*w.y+texture(tex,p.xy).r*w.z; }
vec4 tri4(vec3 p,vec3 w){ return texture(ground,p.yz)*w.x+texture(ground,p.zx)*w.y+texture(ground,p.xy)*w.z; }
vec3 meadow(vec3 lp,float damp,float dist){
	vec3 up=normalize(lp), w=pow(abs(up),vec3(4.0)), ws=pow(abs(up),vec3(10.0)); w/=w.x+w.y+w.z; ws/=ws.x+ws.y+ws.z;
	float mid=tri(lp*0.017,w), big=tri(lp*0.0013,w), patch_n=tri(lp*0.055,w), fine=mix(tri(lp*0.21,w),0.5,smoothstep(40.0,250.0,dist)), h=length(lp)-R, t=h/amp+(mid-0.5)*0.12+(big-0.5)*0.35, deep_=clamp(1.0-(h-sea)/max(amp*0.55-sea,1.0),0.0,1.0), wv=clamp(damp,-1.0,1.0);
	vec4 g1=tri4(lp*0.52,ws), g2=tri4(lp.yzx*0.117+0.3,ws.yzx), g3=tri4(lp*0.019,ws);
	vec3 col=mix(lin(c_low),lin(c_mid),max(smoothstep(0.02,0.14,t),smoothstep(-0.42,-0.12,wv+(mid-0.5)*0.2)*0.9));
	col=mix(col,col*vec3(0.62,0.72,0.5),smoothstep(0.42,0.78,patch_n)*0.7);
	float veg=smoothstep(0.75,0.5,t); col=mix(col,col*vec3(1.14,1.02,0.6),veg*smoothstep(0.52,0.72,tri(lp*0.0061,w))*0.6); col=mix(col,col*vec3(0.55,0.72,0.5),veg*smoothstep(0.5,0.3,mid)*0.6);
	float lat=abs(up.y)+(big-0.5)*0.25; col=mix(col,vec3(0.50,0.34,0.165),smoothstep(0.2,0.3,lat)*smoothstep(0.56,0.46,lat)*smoothstep(0.44,0.56,texture(tex,lp.xz*0.00021).r+(big-0.5)*0.3)*smoothstep(0.7,0.4,t));
	wv+=(patch_n-0.5)*0.05; float soft=smoothstep(0.0,0.15,deep_), woods=soft*smoothstep(-0.08,0.06,wv); col=mix(col,col*vec3(0.4,0.52,0.34),woods*0.85);
	col=mix(col,col*vec3(0.5,0.62,0.6),soft*smoothstep(0.24,0.32,wv)*smoothstep(0.74,0.84,deep_)*0.8);
	col=mix(col,vec3(0.33,0.255,0.14)*(0.6+0.8*patch_n),soft*smoothstep(-0.26,-0.50,wv+(g3.g-0.35)*0.25)*0.7);
	float green=smoothstep(-0.5,-0.1,wv+(patch_n-0.5)*0.9), litter=smoothstep(0.02,0.16,wv+(patch_n-0.5)*0.5)*smoothstep(0.35,0.75,g1.a+(g2.a-0.5)*0.5+0.25), turf_=smoothstep(0.0,0.22,g1.r-g1.g*0.75-(1.0-green)*0.95+0.12)*(1.0-litter*0.75);
	vec3 dirt=mix(col,vec3(dot(col,vec3(0.4,0.4,0.2)))*vec3(1.35,1.0,0.68),0.75)*(0.55+0.85*g1.g+0.35*g2.g); dirt=mix(dirt,vec3(0.21,0.2,0.185)*(0.55+0.9*g1.g),smoothstep(0.42,0.6,g1.g)*0.7);
	vec3 blade=mix(col,vec3(dot(col,vec3(0.3,0.6,0.1)))*vec3(0.92,1.06,0.52),0.35)*0.8*mix(vec3(0.36,0.42,0.40),vec3(1.62,1.46,1.12),smoothstep(0.1,0.95,g1.r))*(0.78+0.44*g2.r);
	vec3 leaves=mix(vec3(0.016,0.012,0.008),mix(vec3(0.082,0.047,0.025),vec3(0.108,0.078,0.040),g2.a),smoothstep(0.1,0.9,g1.a));
	col=mix(col,mix(mix(dirt*(1.0-0.6*woods),blade*(1.0-0.35*woods),turf_),leaves,litter*0.85),smoothstep(1500.0,250.0,dist));
	col*=(0.62+0.4*mid+0.25*(big-0.5)+0.1*fine)*mix(0.72,1.06,smoothstep(0.42,0.6,texture(tex,(lp.xz+lp.y*0.37)*0.00045+game_time*0.0012).r));
	float top=max(col.r,max(col.g,col.b)); return col/(1.0+1.2*top*top);
}
