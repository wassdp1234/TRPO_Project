shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// Average the projected footprint of a pixel in the offscreen puppet viewport.
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 x = dFdx(UV) * 0.25;
	vec2 y = dFdy(UV) * 0.25;
	vec4 paper = (texture(TEXTURE, UV - x - y) + texture(TEXTURE, UV + x - y)
		+ texture(TEXTURE, UV - x + y) + texture(TEXTURE, UV + x + y)) * 0.25;
	COLOR = paper * vec4(tint.rgb * tint.a, tint.a);
}
