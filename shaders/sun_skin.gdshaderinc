#include "noise.gdshaderinc"
#include "bump.gdshaderinc"
#include "fog.gdshaderinc"
// くぼ地の黒い太陽の腕と手の肌 (sun_arm, sun_hand)。焼けて縮んだ石のような地に、張った筋が走り、出た所は擦れて骨の色がのぞく。太陽に近いほど闇に溶け、ひびの奥は、太陽のふちと同じ白い光
uniform vec3 sun; uniform float sun_r=85.0; // 太陽の中心 (節の座標) と半径
varying vec3 m; varying vec3 w; varying float rise; varying float grain; // m: 曲げる前の所 (m) / w: 節の座標 / rise: まわりより出ているほど 1 / grain: 腕ごとの違い
void skin(vec3 view,vec3 flat_n,out vec3 c,out vec3 em,out float ro,out vec3 n){
	float far=length(view), close=smoothstep(160.0,12.0,far), mid=smoothstep(900.0,120.0,far); vec3 q=m+grain*37.0;
	float big=vnoise(q*0.07), lumps=vnoise(q*vec3(0.34,0.16,0.34)), grit=vnoise(q*1.7), string=vnoise(vec3(q.x*0.95,q.y*0.045,q.z*0.95)); // string: 長さの向きへ走る筋
	float crack=abs(vnoise(q*vec3(0.17,0.10,0.17)+9.0)-0.5)+0.10*(grit-0.5), open=smoothstep(0.045,0.008,crack)*smoothstep(0.35,0.6,big+0.25*lumps);
	float bare=smoothstep(0.50,0.76,rise+0.42*(lumps-0.5)+0.34*(string-0.5)+0.22*(big-0.5)); // 骨の出ている所
	vec3 burnt=mix(vec3(0.050,0.044,0.043),vec3(0.17,0.135,0.11),lumps*0.6+0.4*string)*(0.65+0.7*grit), bone=mix(vec3(0.30,0.245,0.18),vec3(0.56,0.50,0.41),string)*(0.62+0.5*grit)*(0.75+0.5*big);
	c=mix(burnt,bone,bare*0.85); c=mix(c,vec3(0.012),open); c*=mix(0.35,1.0,smoothstep(0.12,0.5,rise)); // くぼみは暗い
	float away=distance(w,sun)/sun_r, born=smoothstep(1.02,1.95,away+0.35*(string-0.5)); // 付け根: 闇が筋の間に残り、少しずつ肌になる
	c*=born; em=vec3(0.95,0.96,1.0)*open*(smoothstep(4.2,1.3,away)*1.6*smoothstep(0.98,1.25,away)); ro=mix(0.62,0.88,bare); ro=mix(1.0,ro,born);
	n=bump(flat_n,view,(lumps*1.3+string*0.9)*mid*0.9+grit*0.22*close-open*0.8*mid);
}
