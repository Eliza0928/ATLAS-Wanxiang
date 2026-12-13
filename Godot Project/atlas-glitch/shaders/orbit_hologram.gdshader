shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
varying vec3 local_pos;
void vertex(){local_pos=VERTEX;}
void fragment(){
 float rim=pow(1.0-abs(dot(normalize(NORMAL),normalize(VIEW))),2.4);
 float lines=pow(.5+.5*sin(local_pos.y*170.0-TIME*.65),24.0);
 ALBEDO=vec3(.20,.83,.70);
 EMISSION=vec3(.12,.65,.53)*.7;
 ALPHA=.004+.038*rim+.020*lines;
}
