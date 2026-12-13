shader_type spatial;
render_mode unshaded, wireframe, blend_add, depth_draw_never, cull_disabled;
void fragment(){
 ALBEDO=vec3(.33,.92,.80);
 EMISSION=vec3(.18,.68,.55)*.6;
 ALPHA=.006;
}
