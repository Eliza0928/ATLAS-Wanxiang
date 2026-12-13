// Adapted from paddy-exe/Godot-RealTimeCaustics (ba43a1fe7204b22bb22392e6bc6ba6402997d53f).
// Copyright (c) 2022 Patrick Exner and contributors. MIT, see abyss_caustics_LICENSE.txt.
// Original technique by Alex Ameye. Forward+ variant for the panoramic Abyss room.
shader_type spatial;
// Additive blending to mix multiple lights.
// Front face culling so we can be inside the bounding box.
// Disable depth testing so the caustics always draw.
// Disable ambient lighting, so the ambient light does not affect the color twice.
render_mode blend_add, cull_front, depth_test_disabled, depth_draw_never, ambient_light_disabled, fog_disabled, shadows_disabled;

uniform sampler2D caustics_noise: filter_linear_mipmap, repeat_enable;

uniform sampler2D scene_normals : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform float seconds = 0.0;
uniform vec3 key_color = vec3(0.12, 0.74, 1.0);
uniform vec3 box_size = vec3(4.0);

// Caustics Parameters
uniform float caustics_scale = 4.0;
uniform float caustics_speed = 0.1;
uniform float caustics_strength: hint_range(0.0, 4.0) = 1.0;
uniform float caustics_power: hint_range(0.25, 8.0) = 2.0;
uniform float caustics_fade_radius = 2.0;
uniform float caustics_fade_strength: hint_range(0.0,1.0) = 0.5;
uniform float caustics_luminance_mask_strength: hint_range(-2.0, 2.0) = 0.2;
uniform float chroma_split: hint_range(0.0, .02) = 0.002;
uniform sampler2D luma_gradient : hint_default_white;

// Screen Textures
uniform sampler2D DEPTH_TEXTURE: hint_depth_texture;
uniform sampler2D SCREEN_TEXTURE: hint_screen_texture;



float insideBox3D(vec3 v, vec3 bottomLeft, vec3 topRight) {
	vec3 s = step(bottomLeft, v) - step(topRight, v);
	return s.x * s.y * s.z;
}

float check_encompass_point(vec3 p, mat4 world_matrix){
	// p should be in world space
	vec3 hs = box_size / 2.0;

	vec3 bl = -hs + world_matrix[3].xyz;
	vec3 tr = hs + world_matrix[3].xyz;

	return insideBox3D(p, bl, tr);
}

vec2 panner(vec2 uv, float speed, float tiling){
	return (vec2(1.0, 0.21) * seconds * speed) + (uv * tiling);
}

vec3 aberration_sample(sampler2D _CausticsTexture, vec2 uv, float split){
	vec2 uv1 = uv + vec2(split, split);
	vec2 uv2 = uv + vec2(split, -split);
	vec2 uv3 = uv + vec2(-split, -split);

	float r = texture(_CausticsTexture, uv1).r;
	float g = texture(_CausticsTexture, uv2).r;
	float b = texture(_CausticsTexture, uv3).r;

	return vec3(r, g, b);
}

float luminance(vec3 color){
	return (0.299*color.r + 0.587*color.g + 0.114*color.b);
}

varying vec3 positionWS;
varying vec3 positionOS;
varying vec3 screen_color;
varying float bbox_mask;
varying vec3 surface_normal;

void fragment(){
	float depth = texture(DEPTH_TEXTURE, SCREEN_UV).x;
	vec3 ndc;
	if (OUTPUT_IS_SRGB){
		 // Compatibility. Uses OpenGL NDC space: [-1,1] for NDC.xy, [-1,1] for NDC.z
		 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
	} else {
		// Forward+ or Mobile. Uses Vulkan NDC space: [-1,1] for NDC.xy, [0,1] for NDC.z
		ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
	}
	vec4 world = INV_VIEW_MATRIX * INV_PROJECTION_MATRIX * vec4(ndc, 1.0);

	positionWS = world.xyz / world.w;
	positionOS = positionWS - MODEL_MATRIX[3].xyz;
	bbox_mask = check_encompass_point(positionWS, MODEL_MATRIX);

	screen_color = texture(SCREEN_TEXTURE, SCREEN_UV).rgb;
	surface_normal = texture(scene_normals, SCREEN_UV).xyz * 2.0 - 1.0;

	// The caustics are processed in the light() function, so we can support
	// multiple lights. Set the albedo to 1.0 and use additive blending.
	ALBEDO = vec3(1.0);

	// These are the implicit default values, anyway.
	METALLIC = 0.0;
	ROUGHNESS = 1.0;
	// ALPHA is set in light(), so no need to set it here.
}

// World-space projection basis, as in the upstream implementation.
mat3 makeRotationDir(vec3 direction, vec3 up){
	mat3 rm;

	vec3 xaxis = cross(up, direction);
	xaxis = normalize(xaxis);

	vec3 yaxis = cross(direction, xaxis);
	yaxis = normalize(yaxis);

	rm[0].x = xaxis.x;
	rm[0].y = yaxis.x;
	rm[0].z = direction.x;

	rm[1].x = xaxis.y;
	rm[1].y = yaxis.y;
	rm[1].z = direction.y;

	rm[2].x = xaxis.z;
	rm[2].y = yaxis.z;
	rm[2].z = direction.z;

	return rm;
}

void light(){
	if (LIGHT_IS_DIRECTIONAL)
	{
		// Mapping texture
		// Transform LIGHT from view space to world space.
		vec3 world_light = (INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz;

		mat3 lrm = makeRotationDir(world_light, vec3(0.0, 1.0, 0.0));
		mat4 t = mat4(lrm);

		vec2 uv = (t * vec4(positionWS, 1.0)).xy;
		// Bend both independent flows with the same slowly moving wave front.
		vec2 ripple = vec2(sin(uv.y*3.1+seconds*.55)+cos(uv.x*2.37-seconds*.46),
		                   cos(uv.x*3.75-seconds*.40)+sin(uv.y*1.70+seconds*.44));
		uv += ripple * .063;
		vec2 uv1 = panner(uv, 0.75 * caustics_speed, 1.0 / caustics_scale);
		vec2 uv2 = panner(uv.yx + .038 * ripple, caustics_speed, -1.06 / caustics_scale);

		vec3 caus1 = aberration_sample(caustics_noise, uv1, chroma_split);
		vec3 caus2 = aberration_sample(caustics_noise, uv2, chroma_split);
		caus1.rgb = pow(caus1.rgb, vec3(caustics_power));
		caus2.rgb = pow(caus2.rgb, vec3(caustics_power));

		vec3 c = mix(min(caus1.rgb, caus2.rgb), caus1.rgb * (.48 + .52 * caus2.rgb), .49) * caustics_strength;

		// Luminance Fade
		float scene_luma = luminance(screen_color);
		scene_luma = texture(luma_gradient, vec2(scene_luma)).r;
		float luminanceMask = mix(1.0, scene_luma, caustics_luminance_mask_strength);

		// Fade the light toward the entrance and upper hull. Do not light back faces.
		float incidence = smoothstep(.04, .79, dot(surface_normal, LIGHT));
		float reach = 1.0 - smoothstep(-2.7, 4.4, positionOS.z);
		float height = 1.0 - smoothstep(-.6, 2.55, positionOS.y);
		float radial = 1.0 - smoothstep(caustics_fade_radius,
			caustics_fade_radius + max(.05, 1.0 - caustics_fade_strength), length(positionOS));
		float beam_x = positionOS.x - .42 * positionOS.z + .20 * positionOS.y;
		float pulse = .72 + .20 * sin(2.34 * beam_x - seconds*.42)
		                  + .08 * cos(4.21 * beam_x + seconds*.27);
		float mask = bbox_mask * luminanceMask * radial * incidence * height * pulse;
		mask *= (.19 + .81 * reach) * (1.0-smoothstep(.54,1.25,luminance(screen_color)));
		DIFFUSE_LIGHT += c * key_color * mask;
		ALPHA = smoothstep(.00008,.00055,DIFFUSE_LIGHT.g);
	}
}
