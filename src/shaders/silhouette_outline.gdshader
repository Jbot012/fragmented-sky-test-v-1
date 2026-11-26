shader_type canvas_item;
render_mode unshaded;

// Flat black potion silhouette with a crisp white rim.
// The source art is only used for its alpha, so the bottle's original colours
// never leak through. The rim is sampled in source-texture pixels, which keeps
// it stable when the option scales on hover.

uniform vec4 fill_color : source_color = vec4(0.026, 0.018, 0.038, 1.0);
uniform vec4 outline_color : source_color = vec4(0.949, 0.933, 0.906, 1.0);
uniform float outline_px = 10.0;
uniform float cutoff = 0.3;

void fragment() {
	vec4 result = vec4(0.0);
	if (texture(TEXTURE, UV).a > cutoff) {
		result = fill_color;
	} else {
		vec2 step_uv = TEXTURE_PIXEL_SIZE * outline_px;
		float ring = 0.0;
		for (int i = 0; i < 12; i++) {
			float angle = float(i) * 0.5235988;
			vec2 offset = vec2(cos(angle), sin(angle)) * step_uv;
			ring = max(ring, texture(TEXTURE, UV + offset).a);
			ring = max(ring, texture(TEXTURE, UV + offset * 0.55).a);
		}
		if (ring > cutoff) {
			result = outline_color;
		}
	}
	COLOR = result;
}
