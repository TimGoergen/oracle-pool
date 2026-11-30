shader_type canvas_item;

uniform vec4 u_tint : source_color = vec4(0.31, 0.94, 0.78, 0.92);
uniform float u_scroll_speed = 2.8;
uniform float u_dash_frequency = 14.0;

void fragment() {
	// UV.x runs along the ribbon length [0..1]; UV.y runs across thickness [0..1]
	float across = abs(UV.y - 0.5) * 2.0;
	float core = 1.0 - smoothstep(0.35, 1.0, across);

	// Animated flowing energy pulses along trajectory
	float wave = sin((UV.x * u_dash_frequency - TIME * u_scroll_speed) * 6.2831853);
	float pulse = mix(0.55, 1.0, smoothstep(-0.2, 0.6, wave));

	// Gentle fade toward the far end of the foresight line
	float dist_fade = 1.0 - smoothstep(0.65, 1.0, UV.x);

	vec3 rgb = mix(u_tint.rgb, vec3(1.0), core * 0.35);
	float alpha = u_tint.a * core * pulse * dist_fade;
	COLOR = vec4(rgb, alpha);
}
