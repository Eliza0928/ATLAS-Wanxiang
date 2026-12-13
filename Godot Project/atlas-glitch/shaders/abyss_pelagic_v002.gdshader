shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float seconds;
uniform float violet;
varying vec3 wp;
void vertex() {
    wp=(MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
float hash(float n){return fract(sin(n*91.171)*5744.856);}
float noise(float n) {
    float u=fract(n);
    return mix(hash(floor(n)),hash(floor(n)+1.),u*u*(3.-2.*u));
}
void fragment() {
    vec2 p=wp.xy;
    float t=seconds*.14;
    float depth=smoothstep(-2.6,10.7,p.y);
    float lens=exp(-.010*pow(abs(p.x+3.5),2.)-.019*pow(abs(p.y-9.),2.));
    vec3 low=mix(vec3(.001,.014,.058),vec3(.009,.004,.063),violet);
    vec3 high=mix(vec3(.003,.117,.24),vec3(.015,.055,.238),violet);
    vec3 glow=mix(vec3(.13,.89,1.15),vec3(.02,.50,.96),violet);
    float axis=(p.x-2.9-.48*p.y)/(1.+.022*(12.-p.y));
    float x=axis+.12*sin(t*.4+p.y*.28)+.25*sin(axis*.82+t*.64)+.12*sin(axis*1.44-t);
    float beams=pow(noise(x*.60+t*.1),2.)*.37+pow(noise(x*1.1-t*.13),4.)*.21+pow(noise(x*3.7+t*.26),4.)*.087;
    beams*=.68+.32*noise(x*6.4-t*.19);
    vec3 sea=mix(low,high,pow(depth,1.09));
    float veil=exp(-.036*pow(abs(p.x+1.),2.)-.17*pow(abs(p.y-3.8),2.));
    sea+=glow*(.22*lens+beams*pow(depth,1.46)*1.79+.15*veil);
    sea+=vec3(.025,.09,.25)*veil;
    sea+=vec3(.171,.027,.476)*exp(-.026*pow(abs(p.x-5.77),2.)-.16*pow(abs(p.y-2.59),2.))*(.36+violet);
    sea+=vec3(.002,.064,.098)*exp(-.062*pow(abs(p.x+6.7),2.)-.31*pow(abs(p.y-1.21),2.));
    float edge=.68+.32*exp(-.017*pow(abs(p.x+.45),2.));
    ALBEDO=sea*vec3(.49,.54,.76)*edge;
}
