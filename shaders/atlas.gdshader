shader_type canvas_item;
// 世界地図 (ui/atlas.gd)。陸と海の二色だけ。境は、ここで引く
uniform sampler2D tall: filter_linear; // 陸 1、海 -1。裏側の一点までを入れた、丸い絵
uniform float size; // 絵の一辺の画素
uniform float far = 1.0; // そのうち、地図に出す所
uniform vec4 sea: source_color;
uniform vec4 land: source_color;
float at4(vec2 p){ return texture(tall,p/size).r; }
float h(vec2 uv){ vec2 p=uv*size-0.5, i=floor(p), f=p-i, a=f*f, b=a*f, w0=(1.0-3.0*f+3.0*a-b)/6.0, w1=(4.0-6.0*a+3.0*b)/6.0, w3=b/6.0, w2=1.0-w0-w1-w3, l=w0+w1, r=w2+w3, lo=i-0.5+w1/l, hi=i+1.5+w3/r; // なめらかな補間 (三次のBスプライン)。画素の角も、格子の筋も見せない
	return l.y*(l.x*at4(lo)+r.x*at4(vec2(hi.x,lo.y)))+r.y*(l.x*at4(vec2(lo.x,hi.y))+r.x*at4(hi)); }
void fragment(){ float at=h((UV-0.5)*far+0.5), aa=max(fwidth(at),0.001); COLOR=mix(sea,land,smoothstep(-aa,aa,at)); }
