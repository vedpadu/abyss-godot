shader_type canvas_item;
render_mode unshaded;

//uniform vec4 mantle_color : source_color = vec4(0.65, 0.85, 0.9, 0.35);
uniform vec4 fin_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);

uniform sampler2D silhouette_texture : filter_nearest;

varying vec4 custom_data;

uniform vec4 silhouette_color;

void fragment() {
	vec2 mask_uv = (SCREEN_UV);
	//vec4 a = texture(silhouette_texture, UV);
	//	//COLOR.rgba = mix(COLOR, brown_noise_color, noise(uv_cylinder.xy * perlin_noise_scale));
	//COLOR.rgba = a;
	vec2 uv = vec2(SCREEN_UV.x, SCREEN_UV.y);
	vec4 mask = texture(silhouette_texture, uv);
	float silhouette_z = 70.0 - (mask.r * 140.0);
	float flipper_z = custom_data.r;
	
	float id = (silhouette_color.r * 255.0);
	float actual = (mask.r * 255.0);
	//COLOR = vec4(mask.r, mask.g, mask.b, 1.0);
	if (abs(actual - id) < (1.0))
	{
		COLOR = vec4(fin_color.rgb, 1.0);
	}
	else
	{
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	}
	//COLOR = vec4(silhouette_color.rgb, 1.0);
	//COLOR = vec4(
	//	clamp((silhouette_z + 100.0) / 200.0, 0.0, 1.0),
	//	clamp((flipper_z + 100.0) / 200.0, 0.0, 1.0),
	//	0.0,
	//	1.0
	//);
	//COLOR = vec4(mask.r, mask.g, mask.b, 1.0);
	//if (mask.r < 0.5)
	//{
	//	COLOR = vec4(0.0, 0.0, 1.0, 1.0);
	//}
	//float diff = flipper_z - silhouette_z;
//
	float diff = flipper_z - silhouette_z;

	// Neutral gray = exact match
	// Red = flipper is behind
	// Green = flipper is in front
	//COLOR = vec4(
	//	clamp(diff * 0.5 + 0.5, 0.0, 1.0),
	//	clamp(-diff * 0.5 + 0.5, 0.0, 1.0),
	//	0.0,
	//	1.0
	//);
	//if (flipper_z < silhouette_z - 5.0) {
	//	COLOR = vec4(0.0, 0.0, 1.0, 0.0);
	//} else {
	//	COLOR = vec4(fin_color.rgb, 1.0);
	//}
	//COLOR = vec4(silhouette_z / 100.0, 0.0, 0.0, 1.0);
	//if (flipper_z > 0.0) {
	//	COLOR = vec4(0.0, 0.0, 1.0, 1.0);
	//} else {
	//	COLOR = vec4(fin_color.rgb, 1.0);
	//}
	
	//if (abs(silhouette_z) < 1.0)
	//{
	//	COLOR = vec4(0.0, 1.0, 0.0, 1.0);
	//}
	//if ((flipper_z - silhouette_z) < 0.0)
	//{
	//	COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	//}
	//else
	//{
	//	COLOR = vec4(fin_color.r, fin_color.g, fin_color.b, 1.0);
	//}
	//float depth = 200.0 - (custom_data.r + 100.0);
	
	//depth = depth - mask.r * 200.0;
	//depth = depth / 200.0;
	//COLOR = vec4(mask.r, mask.g, mask.b, 0.0);
	//if (mask.r <= 0.5)
	//{
	//	COLOR = vec4(1.0, 0.0, 0.0, 1.0);
	//}
	//if (abs((mask.r * 200.0) - 100.0) < 1.0)
	//{
	//	COLOR = vec4(0.0, 0.0, 1.0, 1.0);
	//}
	//else
	//{
	//	COLOR = vec4(depth, depth, depth, 1.0);
	//}
	//float depth = -(mask.r * 200.0) + 100.0;
	//
	//if (depth > custom_data.r)
	//{
	//	COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	//}
	//else
	//{
	//	COLOR = vec4(0.0, 0.0, 1.0, 1.0);
	//}
	//COLOR = vec4((depth - custom_data.r) / 100.0, 0.0, 0.0, 1.0);
	//float alpha_mult = 1.0;
	//if (custom_data.r < 0.0)
	//{
	//	
	//	if (mask.a > 0.0)
	//	{
	//		alpha_mult = 0.0;
	//	}
	//}
	//COLOR = vec4(fin_color.r, fin_color.g, fin_color.b, fin_color.a * alpha_mult);
	//COLOR = vec4(0.0, 1.0, alpha_mult, 1.0);
	//COLOR = vec4(SCREEN_UV.x, SCREEN_UV.y, 0.0, 1.0);
	//COLOR.rgba = vec4(mask_uv.x, mask_uv.y, 0, 1.0);
	
	//COLOR.rgba = mix(COLOR.rgba, brown_noise_color, noise);
	//COLOR.rgba = vec4(noise, 0, 0, 1);
	
}

void vertex() {
	custom_data = CUSTOM0;
	// Called for every vertex the material is visible on.
}

//void light() {
//	// Called for every pixel for every light affecting the CanvasItem.
//	// Uncomment to replace the default light processing function with this one.
//}
