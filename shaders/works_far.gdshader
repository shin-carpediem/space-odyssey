shader_type spatial;
render_mode unshaded,depth_draw_never;
// 遠くにいる間の、パムッカレの丘の中の面。一点に畳んで、何も描かない。本物 (works_rock) は描く式が長く、始まりの場所からでも組み立てられて、メモリを取ってしまう。透ける物にしてあるのは、影と奥行きの分まで組み立てないため
void vertex(){ VERTEX=vec3(0.0); }
void fragment(){ ALBEDO=vec3(0.0); ALPHA=0.0; }
