shader_type spatial;
render_mode unshaded,fog_disabled,cull_disabled;
// 板からはがれて、風に流れる朱のかけら (life/lacquer.gd)。表は朱、裏は地金
uniform mat3 turn;
void vertex(){ float a=INSTANCE_CUSTOM.x, t=INSTANCE_CUSTOM.y; vec3 v=VERTEX*(1.0-smoothstep(0.75,1.0,t)); v.z+=v.x*v.x*1.2; v=vec3(v.x,v.y*cos(a+t*9.0)-v.z*sin(a+t*9.0),v.y*sin(a+t*9.0)+v.z*cos(a+t*9.0)); VERTEX=vec3(v.x*cos(a)-v.z*sin(a),v.y,v.x*sin(a)+v.z*cos(a)); }
void fragment(){ ALBEDO=FRONT_FACING?vec3(0.72,0.085,0.03):vec3(0.62,0.68,0.74); }
