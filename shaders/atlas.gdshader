shader_type canvas_item;
// 世界地図 (ui/atlas.gd)。岸の線と、起伏の陰は、ここで高さから引く
uniform sampler2D land: filter_linear, repeat_enable;
uniform sampler2D tall: filter_linear, repeat_enable; // 海面からの高さ (m)
uniform vec2 size; // 絵の画素の数
uniform vec3 deep;
float h(vec2 uv){ vec2 p=uv*size+0.5, i=floor(p), f=p-i; f=f*f*f*(f*(f*6.0-15.0)+10.0); p=(i+f-0.5)/size; return texture(tall,vec2(p.x,clamp(p.y,0.5/size.y,1.0-0.5/size.y))).r; }
void fragment(){
	vec2 e=vec2(0.8)/size; float at=h(UV);
	vec2 tilt=vec2(h(UV+vec2(e.x,0.0))-h(UV-vec2(e.x,0.0)),h(UV+vec2(0.0,e.y))-h(UV-vec2(0.0,e.y)))/(2.0*48.0);
	float lit=dot(normalize(vec3(-tilt*2.2,1.0)),normalize(vec3(-0.55,-0.65,0.75)));
	vec3 col=texture(land,UV).rgb*(0.35+0.95*clamp(lit,0.0,1.2));
	float aa=max(fwidth(at),0.01), dry=smoothstep(-aa,aa,at);
	vec3 water=mix(deep*1.9+vec3(0.0,0.012,0.02),deep,smoothstep(0.0,-16.0,at)); // 岸のそばは、わずかに明るい
	vec2 rim=smoothstep(vec2(0.0),vec2(0.018,0.036),min(UV,1.0-UV)); // 四角い縁は、外へ溶ける
	COLOR=vec4(mix(water,col,dry)+vec3(0.16)*smoothstep(aa*1.6,0.0,abs(at))*dry,rim.x*rim.y);
}
