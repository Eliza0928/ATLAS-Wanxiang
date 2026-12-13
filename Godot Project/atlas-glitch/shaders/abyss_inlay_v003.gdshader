shader_type spatial;
uniform vec4 pigment : source_color;
varying vec3 p;
void vertex(){p=VERTEX;}
float line(float d,float w){
	float z=max(.00005,fwidth(d));
	return (1.-smoothstep(w-z*.43,w+z*.68,abs(d)))*min(1.,2.*w/z);
}
void fragment(){
	vec2 st=p.xz-vec2(.0,.22);
	float r=length(st);
	float phi=atan(st.y,st.x+.00001);
	float a=cos(phi*12.);
	float b=sin(phi*12.);
	float bead=min(1.,line(r-.257,.005)+line(r-1.263,.004)+line(r-1.288,.002));
	float petal=line(r-(.8+.421*a),.0038)*smoothstep(.45,.62,r);
	float rays=smoothstep(1.29,1.30,r)*(1.-smoothstep(1.325,1.346,r))*line(sin(48.*phi)*.025,.003);
	float star=line(r-.096-.052*cos(8.*phi),.0045)*(1.-smoothstep(.17,.20,r));
	float gold=clamp(bead+.48*petal+rays+star,0.,1.);
	float satin=sin(22.*r+cos(phi*12.)*3.)*.035+.042*b;
	ALBEDO=mix(pigment.rgb*(.87+satin),vec3(.69,.42,.23),gold);
	METALLIC=.18+gold*.53;
	ROUGHNESS=.51-.25*gold+satin;
	EMISSION=vec3(.09,.067,.027)*gold+vec3(.002,.008,.022)*(.5+.5*a);
}
