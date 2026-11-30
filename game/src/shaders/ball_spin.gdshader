shader_type canvas_item;

uniform vec4 u_quaternion = vec4(0.0, 0.0, 0.0, 1.0); // (x, y, z, w)
uniform sampler2D u_albedo_atlas : filter_linear, repeat_enable;
uniform vec2 u_uv_offset = vec2(0.0);
uniform vec2 u_uv_scale = vec2(1.0);

// Rotate 3D vector by unit Quaternion (conjugate rotation for world -> local ball space)
vec3 rotate_vector_by_quat(vec3 v, vec4 q) {
	vec3 qv = -q.xyz; // Inverse rotation to sample sphere surface in ball-local coordinates
	vec3 t = 2.0 * cross(qv, v);
	return v + q.w * t + cross(qv, t);
}

void fragment() {
	// Center UV coordinates to [-1.0, 1.0]
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r2 = dot(p, p);

	// Soft anti-aliased circular silhouette
	if (r2 > 1.0) {
		discard;
	}

	float edge_alpha = 1.0 - smoothstep(0.92, 1.0, r2);

	// Calculate Z height on sphere surface (camera looks down +Z; top of ball is -Z)
	float z = sqrt(max(0.0, 1.0 - r2));
	vec3 sphere_normal = vec3(p.x, p.y, -z);

	// Rotate sphere surface vector using physical orientation quaternion
	vec3 rotated_normal = rotate_vector_by_quat(sphere_normal, u_quaternion);

	// Equirectangular mapping to 2D Texture
	float u = 0.5 + atan(rotated_normal.x, -rotated_normal.z) / (2.0 * 3.14159265359);
	float v = 0.5 + asin(clamp(rotated_normal.y, -1.0, 1.0)) / 3.14159265359;

	vec2 final_uv = u_uv_offset + vec2(u, v) * u_uv_scale;
	vec4 tex_color = texture(u_albedo_atlas, final_uv);

	// Overhead table lamp lighting + glossy specular highlight
	vec3 light_dir = normalize(vec3(-0.25, -0.35, -0.9));
	float diffuse = max(0.32, dot(sphere_normal, light_dir));
	vec3 view_dir = vec3(0.0, 0.0, -1.0);
	vec3 half_vec = normalize(light_dir + view_dir);
	float spec = pow(max(0.0, dot(sphere_normal, half_vec)), 42.0) * 0.45;

	// Subtle ambient occlusion near the rim
	float rim_ao = mix(0.68, 1.0, z);

	vec3 lit_rgb = tex_color.rgb * diffuse * rim_ao + vec3(spec);
	COLOR = vec4(lit_rgb, tex_color.a * edge_alpha);
}
