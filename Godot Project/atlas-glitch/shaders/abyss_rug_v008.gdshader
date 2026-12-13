shader_type spatial;
// The field, scalloped petals and plaited trim share the same deck coordinates.
// Working in metres keeps the rings aligned across the three concentric meshes.
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 p;
void vertex(){ p=VERTEX; }
float stroke(float d,float w){
    float width=max(.0004,fwidth(d)*.62);
    return 1.-smoothstep(w-width,w+width,abs(d));
}
float disk(float d,float w){return 1.-smoothstep(w-.003,w+.003,d);}
float flake(vec2 v) {
    vec3 h=fract(vec3(v.xyx)*vec3(.1031,.103,.0973));
    h+=dot(h,h.yzx+33.33);
    return fract((h.x+h.y)*h.z);
}
void fragment(){
    vec2 q=p.xz-vec2(.0,.22);
    float r=length(q);
    float a=atan(q.y,q.x+.000001);
    float k=a*12.+r*3.0;
    float lobe=cos(k);
    float arch=pow(max(.0, .5+.5*lobe),.45);
    vec3 deep=vec3(.018,.063,.095);
    vec3 ink=vec3(.022,.106,.15);
    vec3 jade=vec3(.061,.26,.268);
    vec3 sea=vec3(.115,.395,.363);
    vec3 cream=vec3(.72,.53,.315);
    vec3 shell=vec3(.56,.239,.203);
    vec3 pale=vec3(.46,.63,.536);
    float scallop=.76+.47*arch;
    float leaf=.51+.494*arch;
    float band=smoothstep(.405,.51,r)*(1.-smoothstep(1.15,1.28,r));
    vec3 c=mix(ink,deep,smoothstep(.3,1.36,r));
    c=mix(c,mix(jade,sea,.35+.29*lobe),disk(r,scallop)*band);
    c=mix(c,mix(deep,ink,arch),disk(r,leaf)*band*.87);
    c=mix(c,pale,stroke(r-scallop,.012)*.85);
    c=mix(c,cream,stroke(r-leaf,.009)*band);
    c=mix(c,sea,stroke(sin(k*.5)*r,.016)*band*disk(r,.882));
    c=mix(c,shell,disk(length(vec2(r-1.107,sin(k*.5)*.35)),.049));
    c=mix(c,pale,disk(length(vec2(r-1.107,sin(k*.5)*.35)),.018));
    c=mix(c,shell,stroke(r-1.31,.024));
    c=mix(c,cream,stroke(r-1.274,.009)+stroke(r-1.346,.008));
    if(r>1.384) {
        c=mix(ink,jade,.52+.28*cos(48.*a));
        c=mix(c,cream,stroke(r-1.48-.029*cos(48.*a),.011));
        c=mix(c,sea,stroke(r-1.48+.029*cos(48.*a),.010));
        c=mix(c,deep,smoothstep(1.525,1.585,r));
        c=mix(c,pale,stroke(r-1.569,.013));
        c=mix(c,shell,stroke(r-1.638,.016));
        c=mix(c,cream,stroke(r-1.665,.009));
    }
    if (r<.415){
        c=mix(jade,deep,smoothstep(.10,.42,r));
        float star=.202+.103*cos(8.*a);
        c=mix(c,sea,disk(r,star));
        c=mix(c,pale,stroke(r-star,.009));
        c=mix(c,shell,disk(r,.110));
        c=mix(c,cream,stroke(r-.109,.010)+stroke(r-.356,.013));
        c=mix(c,pale,disk(r,.046));
    }
    vec2 uv=q*vec2(219.,175.);
    float atten=1.-smoothstep(.22,.75,max(fwidth(uv.x),fwidth(uv.y)));
    float fibre=.108*(flake(floor(q*117.))-.5)*(1.-smoothstep(.55,1.45,length(fwidth(q*117.))));
    float twill=.034*(sin(uv.x*3.14)*sin(uv.y*3.14))*atten;
    c*=.96+fibre+twill+.038*sin(r*92.+sin(k)*2.);
    ALBEDO=c;
    ROUGHNESS=.925;
    SPECULAR=.17;
    EMISSION=c*vec3(.19,.161,.143);
}
