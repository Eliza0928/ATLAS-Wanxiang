shader_type canvas_item;
void fragment(){
    float r = length(UV - vec2(0.5));
    COLOR = vec4(mix(vec3(0.015,0.028,0.06),COLOR.rgb,1.0-smoothstep(0.245,0.25,r)),1.0);
}
