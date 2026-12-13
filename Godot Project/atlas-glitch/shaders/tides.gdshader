shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
varying vec3 world;
void vertex(){
    world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment(){
    vec2 p = world.xz * 3.4 + world.y * vec2(1.4,2.7);
    float t = TIME * 0.78;
    p += vec2(sin(p.y*0.86 + t), cos(p.x*0.75 - t)) * 0.74;
    float a = sin(p.x+t) + cos(p.y-t*0.9) + sin(dot(p,vec2(0.72,0.64))+t);
    float b = cos(p.x-t*0.7) + sin(p.y+t*0.45) + cos(p.y-p.x+t);
    float wave = pow(max(0.0,1.0-abs(a)*0.86),5.0) * (0.3+0.7*abs(sin(b)));
    ALBEDO = vec3(0.15,0.84,1.0);
    ALPHA = 0.028 + wave*0.28 + 0.08*pow(max(0.0,1.0-abs(b)),6.0);
}
