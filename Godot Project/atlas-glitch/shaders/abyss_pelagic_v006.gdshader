// Refracted skylight, depth absorption and surface wave normals. The water is
// reconstructed in world space exclusively through the aquarium opening.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float seconds;
uniform float violet = 1.0;
uniform sampler2D ripple : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wp;
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
float sq(float x){return x*x;}
float value(float x){
	return fract(sin(x*137.51+2.3)*9392.47);
}
float band(float x){
	float f=fract(x);
	return mix(value(floor(x)),value(floor(x)+1.),f*f*(3.-2.*f));
}
vec2 slope(vec2 st){
	return texture(ripple,st).rg*2.-1.;
}
void fragment(){
	vec3 d=normalize(wp-CAMERA_POSITION_WORLD);
	float tick=seconds;
	float elevation=clamp((d.y+.18)*1.55,0.,1.);
	vec2 surf=CAMERA_POSITION_WORLD.xz+d.xz*((8.2-CAMERA_POSITION_WORLD.y)/max(.065,d.y));
	vec2 drift=vec2(tick*.013,-tick*.007);
	vec2 swell=slope(surf*.044+drift);
	vec2 crest=slope(surf.yx*.090-drift*.76+swell*.022);
	vec2 grain=slope(surf*.178+drift*1.61+crest*.012);
	vec2 n=swell*.77+crest*.41+grain*.21;
	// Wavelets at different scales form a soft, broken ceiling near the sun.
	float ceiling=smoothstep(.148,.430,d.y+.050*n.x+.062*n.y);
	float pool=exp(-sq((d.x+.145)*3.55)-sq((d.y-.416)*4.92));
	float glint=smoothstep(.018,.29,n.x*.45+n.y+.065*grain.x);
	float facet=pow(clamp(.35+.86*n.x+1.37*n.y,0.,1.),3.);
	float halo=exp(-sq((d.x+.165+n.x*.089)*6.15)-sq((d.y-.45+n.y*.15)*8.9));
	vec3 abyss=mix(vec3(.001,.014,.041),vec3(.004,.007,.054),violet);
	vec3 blue=mix(vec3(.003,.107,.183),vec3(.007,.061,.20),violet);
	vec3 ice=mix(vec3(.038,.59,.62),vec3(.012,.267,.505),violet);
	vec3 water=mix(abyss,blue,smoothstep(-.23,.185,d.y));
	water=mix(water,ice,.54*smoothstep(-.045,.36,d.y));
	water+=vec3(.065,.016,.18)*violet*exp(-sq((d.x-.24)*3.7)-sq((d.y-.002)*7.3));
	water+=vec3(.004,.058,.047)*exp(-sq((d.x+.51)*3.6)-sq((d.y-.12)*5.4));
	vec3 top=mix(vec3(.006,.106,.22),vec3(.029,.39,.53),.44+clamp(n.y*1.52,-.43,.54));
	top+=vec3(.032,.206,.356)*glint+vec3(.145,.33,.44)*facet;
	water=mix(water,top,ceiling*.79);
	water+=vec3(.016,.151,.242)*pool*(.7+.90*glint);
	water+=vec3(.237,.50,.535)*halo*(.22+.78*glint+.98*facet);
	// Coherent, drifting columns sampled on planes at different depths.
	float axis=(wp.x-.39*wp.y+1.34)/(1.+.026*max(0.,10.-wp.y));
	float x=axis+.115*sin(axis*1.1+tick*.28)+.16*sin(tick*.19+wp.y*.21);
	float sweep=band(.56*x-.067*tick);
	float shafts=.40*pow(band(x*.96+.066*tick),3.)+.16*pow(band(2.6*x-.104*tick),4.);
	shafts+=.066*pow(band(x*6.8+tick*.137),5.);
	shafts*=.61+.39*band(x*5.1-tick*.12);
	float fan=exp(-sq((axis+2.8)/6.2));
	float filter_depth=smoothstep(-.215,.238,d.y)*(1.-.72*ceiling);
	water+=vec3(.075,.39,.545)*filter_depth*(.22+fan*1.21)*(.09+.17*sweep+shafts*2.12);
	water+=vec3(.012,.047,.078)*exp(-sq((d.y-.075)*6.2))*(.5+.5*sweep);
	float edges=.57+.43*exp(-sq(d.x*1.72));
	float rim=exp(-sq((d.x+.155)*2.78)-sq((d.y-.30)*3.75));
	// Keep the horizon cool and the sunlit break well off centre.
	water*=mix(vec3(.70,.63,.79),vec3(.93,.97,1.0),rim);
	water+=vec3(.035,.004,.075)*violet*exp(-sq((d.x-.18)*2.9)-sq((d.y-.035)*5.46));
	ALBEDO=water*edges;
}
