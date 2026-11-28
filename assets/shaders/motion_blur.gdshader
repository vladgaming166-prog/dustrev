shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 blur_dir = vec2(0.0, 0.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec4 col = texture(screen_tex, uv);
	if (strength > 0.001) {
		vec2 step = blur_dir * strength * 0.012;
		col = vec4(0.0);
		float weight = 0.0;
		for (int i = -5; i <= 5; i++) {
			float w = 1.0 - abs(float(i)) / 6.0;
			col += texture(screen_tex, uv + step * float(i)) * w;
			weight += w;
		}
		col /= weight;
	}
	COLOR = col;
}
