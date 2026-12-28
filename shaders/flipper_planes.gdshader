shader_type canvas_item;
render_mode unshaded;

//uniform vec4 mantle_color : source_color = vec4(0.65, 0.85, 0.9, 0.35);
uniform vec4 fin_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);

uniform sampler2D silhouette_texture : filter_nearest;

varying vec4 custom_data;

void fragment() {
	vec2 mask_uv = (SCREEN_UV);
	//vec4 a = texture(silhouette_texture, UV);
	//	//COLOR.rgba = mix(COLOR, brown_noise_color, noise(uv_cylinder.xy * perlin_noise_scale));
	//COLOR.rgba = a;
	vec2 uv = vec2(SCREEN_UV.x, SCREEN_UV.y);
	vec4 mask = texture(silhouette_texture, uv);
	
	//COLOR = vec4(mask.r, mask.g, mask.b, 1.0);
	COLOR = vec4((custom_data.r / 100.0) + 0.5, 0.0, 0.0, 1.0);
	float alpha_mult = 1.0;
	if (custom_data.r < 0.0)
	{
		
		if (mask.a > 0.0)
		{
			alpha_mult = 0.0;
		}
	}
	COLOR = vec4(fin_color.r, fin_color.g, fin_color.b, fin_color.a * alpha_mult);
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
