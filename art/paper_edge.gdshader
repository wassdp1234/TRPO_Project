shader_type canvas_item;

// Width is measured in artwork texels, with transparent padding around each cutout.
uniform float edge_width : hint_range(0.0, 10.0) = 4.0;
uniform float edge_roughness : hint_range(0.0, 1.0) = 0.48;
uniform float thickness : hint_range(0.0, 8.0) = 3.0;
uniform float grain_strength : hint_range(0.0, 0.25) = 0.16;
uniform float fiber_strength : hint_range(0.0, 0.2) = 0.11;
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.44;
uniform float matte_strength : hint_range(0.0, 0.5) = 0.18;
uniform float shadow_offset : hint_range(0.0, 10.0) = 4.0;
uniform float shadow_softness : hint_range(0.0, 5.0) = 2.0;
uniform float grain_scale : hint_range(0.5, 6.0) = 2.0;
uniform vec4 paper_color : source_color = vec4(0.99, 0.95, 0.87, 1.0);
uniform vec4 core_color : source_color = vec4(0.76, 0.65, 0.53, 1.0);
uniform sampler2D paper_fibers : repeat_enable, filter_linear;
varying vec4 tint;

float alpha_at(sampler2D source, vec2 uv) {
	return texture(source, uv).a;
}

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 pixel = TEXTURE_PIXEL_SIZE;
	vec2 coord = UV / pixel;
	// One tiled texture lookup supplies stable grain, elongated pulp fibres and edge variation.
	vec3 paper = texture(paper_fibers, coord / (128.0 * grain_scale)).rgb;
	float grain = paper.r;
	float fiber = paper.g;
	float cut = max(0.0, edge_width + (paper.b - 0.5) * 3.5 * edge_roughness);
	vec4 ink = texture(TEXTURE, UV);
	vec2 d = pixel * cut;
	float rim = ink.a;
	if (edge_width > 0.01) {
		rim = max(rim, alpha_at(TEXTURE, UV + vec2(d.x, 0.0)));
		rim = max(rim, alpha_at(TEXTURE, UV - vec2(d.x, 0.0)));
		rim = max(rim, alpha_at(TEXTURE, UV + vec2(0.0, d.y)));
		rim = max(rim, alpha_at(TEXTURE, UV - vec2(0.0, d.y)));
		rim = max(rim, alpha_at(TEXTURE, UV + d * 0.707));
		rim = max(rim, alpha_at(TEXTURE, UV - d * 0.707));
		rim = max(rim, alpha_at(TEXTURE, UV + d * vec2(0.707, -0.707)));
		rim = max(rim, alpha_at(TEXTURE, UV + d * vec2(-0.707, 0.707)));
	}
	float core = alpha_at(TEXTURE, UV - pixel * vec2(thickness * 0.42, thickness + cut));
	vec2 shadow_uv = UV - pixel * vec2(shadow_offset * 0.65, cut + thickness + shadow_offset);
	vec2 blur = pixel * shadow_softness;
	float shadow = 0.4 * alpha_at(TEXTURE, shadow_uv);
	shadow += 0.15 * (alpha_at(TEXTURE, shadow_uv + vec2(blur.x, 0.0))
		+ alpha_at(TEXTURE, shadow_uv - vec2(blur.x, 0.0))
		+ alpha_at(TEXTURE, shadow_uv + vec2(0.0, blur.y))
		+ alpha_at(TEXTURE, shadow_uv - vec2(0.0, blur.y)));
	float texture_value = 1.0 + (grain - 0.5) * grain_strength + (fiber - 0.5) * fiber_strength;
	// Darken the lower edge of the printed surface to suggest raised card.
	float bevel = max(0.0, ink.a - alpha_at(TEXTURE, UV + pixel * vec2(0.0, 1.5)));
	vec3 paint = mix(ink.rgb, vec3(dot(ink.rgb, vec3(0.299, 0.587, 0.114))), matte_strength);
	paint = mix(paint, vec3(0.70, 0.63, 0.57), matte_strength * 0.15);
	paint *= texture_value * (1.0 - 0.13 * bevel);
	float a = shadow * shadow_strength;
	vec3 rgb = vec3(0.12, 0.075, 0.09) * a;
	rgb = core_color.rgb * core + rgb * (1.0 - core);
	a = core + a * (1.0 - core);
	rgb = paper_color.rgb * texture_value * rim + rgb * (1.0 - rim);
	a = rim + a * (1.0 - rim);
	rgb = paint * ink.a + rgb * (1.0 - ink.a);
	a = ink.a + a * (1.0 - ink.a);
	COLOR = vec4(rgb / max(a, 0.0001), a) * tint;
}
