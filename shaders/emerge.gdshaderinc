// 描く範囲に入った草木を、いきなり出さず小さな芽から育てる。描くかどうかは集まりの中心までの距離 (visibility_range_end) で決まるので、育ち具合も同じ中心 mid から測り、
// 現れる瞬間の大きさを必ず 0 にする。luck (0〜1) で一株ずつ育つ時をずらす。reach は描く距離で、0 なら何もしない
uniform float reach=0.0;
float emerge(vec3 mid,vec3 eye,float luck){ float near=(0.99-distance(mid,eye)/reach)/0.3; return smoothstep(0.0,0.6,near-luck*0.4); }
// 技が壊した跡では、草花が踏みしだかれて低く寝る。mess は中心 (世界の座標) と半径で、まわりの跡だけを Planet._pick_mess が渡す
uniform int mess_n=0; uniform vec4 mess[8];
float crushed(vec3 at){ float o=1.0; for(int i=0;i<mess_n;i++) o=min(o,mix(0.22,1.0,smoothstep(0.55,1.05,distance(at,mess[i].xyz)/mess[i].w))); return o; }
