// 水晶の星 (Body.gem)。半透明は使わず、面ごとの映り込みと、屈折した視線の先に見える内側の割れ目で、透けて見せる
global uniform vec3 sky_col;
uniform sampler2D facets:repeat_enable,filter_linear_mipmap_anisotropic; // 劈開面の型 (world/facets.py)
uniform vec3 stone[4]; uniform vec4 lamp; // 石の色と、奥にともる光 (Gem.HABITS)
vec3 gem_hot(vec3 h){ return mix(mix(vec3(dot(h,vec3(0.33))),h,1.5)*2.5+0.02,lamp.rgb,lamp.a); }
vec3 gem_hue(vec3 d,float k){ // 土地ごとに、四つの石のあいだを移り変わる。k で一つずつ揺らし、ところどころは透明
	float z=clamp(0.5+0.30*sin(d.x*5.1+d.y*3.3+1.0)+0.30*sin(d.z*6.3-d.y*4.7)+(k-0.5)*0.20,0.0,1.0)*3.0;
	vec3 c=mix(mix(stone[0],stone[1],smoothstep(0.25,0.85,z)),mix(stone[2],stone[3],smoothstep(2.15,2.8,z)),smoothstep(1.2,1.8,z));
	return mix(c,vec3(0.34,0.41,0.52),smoothstep(0.90,0.96,k)*0.8);
}
vec3 gem_env(vec3 r,float sharp){ // 映り込む空と、まわりの結晶。向きを角ばった区切りで分けるので、面の中に別の面が映って見える
	float u=dot(r,sky_up); vec3 e=mix(sky_col*0.5+air_col*air_col*0.2*atmo_amount,haze_col*0.8,pow(1.0-abs(u),3.0)); e=mix(sky_col*0.05,e,smoothstep(-0.25,0.10,u));
	return e*mix(1.0,0.30+1.5*hash13(floor(r*vec3(3.1,2.3,2.7)+7.0)),sharp);
}
float crack(float f,float w){ float g=max(fwidth(f),1e-4); return smoothstep(w+g*1.5,max(w-g*0.5,0.0),abs(f-0.5))*min(1.0,(w+g*0.25)/g); } // 雑音の等しい高さの線を、ひびにする。閉じた網にならず、傾きの急な所ほど細い。g は一画素ぶんで、それより細い線は薄くする
float split(float b,float w,float a){ a=clamp(a,0.003,0.04); return smoothstep(w+a,w-a,b); } // 縁までの距離から、近くでもぼやけない線を引く。a は一画素ぶんのならし
