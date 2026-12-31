shader_type spatial;

render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;

	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);

	vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_pos.xyz /= view_pos.w;

	float linear_depth = -view_pos.z;
	ALBEDO = vec3(min(linear_depth / 140.0, 1.0));
	//float test_value = 0.12345 + float(int(SCREEN_UV.x * 100.0)) * 0.0001;
	//ALBEDO = vec3(test_value);
	
	
	//ALBEDO = vec3(linear_depth / 200.0);
}
