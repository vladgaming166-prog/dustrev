shader_type canvas_item;

uniform float radius_px = 280.0;
uniform vec2 center_px = vec2(960.0, 540.0);

void fragment() {
	float d = distance(FRAGCOORD.xy, center_px);
	float edge = smoothstep(radius_px - 2.0, radius_px + 18.0, d);
	float ring = smoothstep(2.0, 0.0, abs(d - radius_px));
	vec3 line = vec3(0.75, 1.0, 0.85) * ring;
	COLOR = vec4(line, max(edge * 0.94, ring));
}
