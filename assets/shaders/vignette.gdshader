shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec3 hurt_color : source_color = vec3(0.55, 0.02, 0.04);

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float d = dot(uv, uv);
	float vig = smoothstep(0.35, 1.25, d) * intensity;
	COLOR = vec4(hurt_color, vig);
}
