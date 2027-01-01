shader_type canvas_item;
// 世界地図 (ui/atlas.gd)。岸の線と、起伏の陰は、ここで高さから引く
uniform sampler2D land: filter_linear, repeat_enable;
uniform sampler2D tall: filter_linear, repeat_enable; // 海面からの高さ (m)
uniform vec2 size; // 絵の画素の数
uniform vec3 deep;
float at4(vec2 p){ p/=size; return texture(tall,vec2(p.x,clamp(p.y,0.5/size.y,1.0-0.5/size.y))).r; }
float h(vec2 uv){ vec2 p=uv*size-0.5, i=floor(p), f=p-i, a=f*f, b=a*f, w0=(1.0-3.0*f+3.0*a-b)/6.0, w1=(4.0-6.0*a+3.0*b)/6.0, w3=b/6.0, w2=1.0-w0-w1-w3, l=w0+w1, r=w2+w3, lo=i-0.5+w1/l, hi=i+1.5+w3/r; // なめらかな補間 (三次のBスプライン)。画素の角も、格子の筋も見せない
	return l.y*(l.x*at4(lo)+r.x*at4(vec2(hi.x,lo.y)))+r.y*(l.x*at4(vec2(lo.x,hi.y))+r.x*at4(hi)); }
vec3 soft(vec2 uv){ vec3 c=vec3(0.0); float all=0.0; for(int j=-2;j<=2;j++) for(int i=-2;i<=2;i++){ vec2 o=vec2(float(i),float(j)); float w=exp(-dot(o,o)*0.35); c+=texture(land,uv+o*1.6/size).rgb*w; all+=w; } return c/all; } // 森と砂の境を、にじませる。岸の線と起伏は、高さから引くのでぼけない
void fragment(){
	vec2 e=vec2(0.6)/size; float at=h(UV);
	vec2 tilt=vec2(h(UV+vec2(e.x,0.0))-h(UV-vec2(e.x,0.0)),h(UV+vec2(0.0,e.y))-h(UV-vec2(0.0,e.y)))/(1.2*49.0);
	float lit=dot(normalize(vec3(-tilt*2.2,1.0)),normalize(vec3(-0.55,-0.65,0.75)));
	vec3 col=soft(UV)*(0.35+0.95*clamp(lit,0.0,1.2));
	float aa=max(fwidth(at),0.01), dry=smoothstep(-aa,aa,at);
	vec3 water=mix(deep*1.35+vec3(0.0,0.03,0.045),deep,smoothstep(0.0,-14.0,at)); // 岸のそばは、わずかに明るい
	vec2 rim=smoothstep(vec2(0.0),vec2(0.018,0.036),min(UV,1.0-UV)); // 四角い縁は、外へ溶ける
	COLOR=vec4(mix(water,col,dry)+vec3(0.16)*smoothstep(aa*1.6,0.0,abs(at))*dry,rim.x*rim.y);
}
