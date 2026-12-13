shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform float seconds;
uniform vec3 tint;
varying float pulse;
void vertex() {
    float seed=INSTANCE_CUSTOM.r;
    vec3 p=MODEL_MATRIX[3].xyz;
    p.x+=.108*sin(seconds*.26+seed*103.);
    p.y+=.122*cos(seconds*.48+seed*79.);
    p.z+=.06*sin(seconds*.33+seed*121.);
    pulse=pow(.5+.5*cos(seconds*(.63+seed*.27)+seed*438.),2.);
    vec3 eye=(VIEW_MATRIX*vec4(p,1.)).xyz;
    eye.xy+=VERTEX.xy*INSTANCE_CUSTOM.g*(.81+.19*pulse);
    POSITION=PROJECTION_MATRIX*vec4(eye,1.);
}
void fragment() {
    float r=length(UV-.5);
    float energy=.17*exp(-r*r*22.)+.85*exp(-r*r*700.);
    ALBEDO=tint*(.42+1.65*pulse);
    ALPHA=energy;
}
