shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform int finish = 0;
uniform vec4 base_color : source_color = vec4(1.0);
uniform float base_roughness = 0.65;
uniform float base_metallic = 0.0;
uniform float embroidery : hint_range(0.0, 2.0) = 1.0;
uniform float pearl_lustre : hint_range(0.0, 2.0) = 1.0;
uniform float weave_strength : hint_range(0.0, 2.0) = 1.0;

varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

// Resolve a narrow line in metres and preserve its coverage as it recedes.
float thread(float d, float radius) {
	float px = max(fwidth(d), 0.0001);
	return (1.0 - smoothstep(max(radius - 0.5*px, 0.0), radius + 0.65*px, abs(d)))
		* min(1.0, 2.0*radius / px);
}

float woven(float phase) {
	return sin(phase) * (1.0 - smoothstep(1.0, 3.05, fwidth(phase)));
}

void fragment() {
	vec3 p = local_pos;
	vec3 n = normalize(local_normal);
	vec3 nv = normalize(NORMAL);
	if (!FRONT_FACING) { nv = -nv; }
	float fresnel = pow(1.0 - clamp(dot(nv, VIEW), 0.0, 1.0), 2.6);
	vec3 tint = base_color.rgb;
	float rough = base_roughness;
	float metal = base_metallic;
	float coat = 0.0;
	vec3 reflected = vec3(0.0);
	float relief = 0.0;

	if (finish <= 1) {
		// Continuous yarn on the top and down the rounded sides. Only the
		// main Lagoon blanket gets the embroidered, overlapping scallops.
		vec2 uv = vec2(p.x - 0.68*p.y, p.z + 0.82*p.y);
		float warp = woven(uv.x * 1160.0 + 0.72*sin(uv.y * 70.0));
		float weft = woven(uv.y * 980.0 + 0.66*sin(uv.x * 58.0));
		float yarn = (warp + weft + 0.5*warp*weft) * weave_strength;
		float pile = sin(31.0*uv.x + 4.0*sin(9.0*uv.y)) * sin(13.0*uv.y + 2.0*uv.x);
		tint *= 1.04 + 0.055*yarn + 0.048*pile;
		rough = clamp(rough - 0.06 + 0.032*yarn + 0.035*pile, 0.5, 0.9);
		relief = 0.000060*yarn + 0.00045*pile;
		reflected = vec3(0.012,0.028,0.052) * fresnel;
		if (finish == 0) {
			// The bed's long axis is local X. Reserve a quiet hem at the foot.
			vec2 q = vec2(p.z, p.x) + vec2(0.36,-0.42)*(p.y-0.8);
			float wave = cos(q.x*15.708);
			float flow = q.y + 0.062*wave + 0.008*cos(q.x*31.416);
			float rib = sin(flow*16.535);
			float crest = asin(clamp(rib,-0.999,0.999))/16.535;
			float field = smoothstep(-0.26,-0.14,q.y) * (1.0-smoothstep(0.86,0.92,q.y));
			field *= 1.0-smoothstep(0.84,0.99,abs(p.z));
			float arch = thread(crest,0.0046) + 0.42*thread(crest+0.019,0.0028);
			float satin = (0.5 + 0.5*cos(flow*33.07)) * field;
			float border = thread(p.x-0.907,0.005) + 0.6*thread(p.x-0.877,0.0028);
			float stitch = 0.64 + 0.36*woven(q.x*285.0);
			float seam = (arch*field*0.55 + border*stitch) * embroidery;
			tint *= 1.0 + 0.15*satin - 0.085*field;
			tint += vec3(0.18,0.33,0.27)*seam;
			reflected += vec3(0.025,0.048,0.056)*seam + vec3(0.001,0.005,0.008)*satin;
			rough -= 0.17*seam + 0.055*satin;
			relief += 0.0014*seam + 0.0018*satin;
		}
	} else if (finish == 4) {
		float grain = woven(1340.0*(p.y + 0.23*p.x + 0.03*p.z));
		tint *= 1.04 + 0.045*grain;
		rough = 0.245 + 0.037*grain;
		metal = 0.67;
		coat = 0.22;
		reflected = vec3(0.021,0.011,0.004) * (0.30 + fresnel);
	} else {
		// Soft nacre strata. Long wavelengths remain visible across the room.
		float axis = p.y + 0.18*p.z + 0.12*p.x + 0.033*sin(7.3*p.z + 3.6*p.x);
		float layer = sin(41.0*axis + 0.65*sin(11.0*p.x)) + 0.32*woven(127.0*axis);
		float sheen = 0.5 + 0.5*sin(12.5*axis + 5.8*fresnel + 0.6*layer);
		vec3 iridescence = mix(vec3(1.07,0.92,1.04),vec3(0.85,1.08,1.13),sheen);
		tint *= mix(vec3(1.0),iridescence*(1.0 + 0.044*layer),pearl_lustre);
		rough = clamp(rough + 0.033*layer,0.18,0.42);
		coat = 0.39;
		reflected = vec3(0.020,0.039,0.058) * fresnel * pearl_lustre;
		relief = 0.00017*layer;
		if (finish == 3) {
			// Six drawer faces at z = -0.61, 0, +0.61 m. Trim stays on
			// the flat centres, away from the handles and the top slab.
			float z = p.z - 0.61*round(p.z/0.61);
			float y = p.y - (p.y < 0.485 ? 0.334 : 0.636);
			vec2 box = abs(vec2(z,y)) - vec2(0.224,0.072);
			float contour = length(max(box,vec2(0.0))) + min(max(box.x,box.y),0.0) - 0.034;
			float front = smoothstep(0.33,0.373,p.x) * smoothstep(0.72,0.97,n.x);
			float line = thread(contour,0.0038) * front;
			tint = mix(tint,vec3(0.92,0.56,0.24),0.78*line);
			metal = mix(metal,0.62,line);
			reflected += vec3(0.056,0.031,0.010)*line;
			relief += 0.0009*line;
		}
	}

	// Screen derivatives reconstruct a small surface gradient without UVs.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 s = cross(dy,nv);
	vec3 t = cross(nv,dx);
	float det = dot(dx,s);
	vec3 gradient = (dFdx(relief)*s + dFdy(relief)*t) * sign(det) / max(abs(det),1e-9);
	NORMAL = normalize(nv-gradient*min(1.0,0.22/max(length(gradient),0.0001)));
	ALBEDO = clamp(tint, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(rough,0.16,0.9);
	METALLIC = metal;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = 0.29;
	EMISSION = reflected;
}

