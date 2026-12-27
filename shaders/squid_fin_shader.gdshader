shader_type canvas_item;

uniform float blur_amount : hint_range(0.0, 10.0) = 2.0;

#define num_points 32
uniform vec2 alpha_uv_curve[num_points];
uniform vec4 fin_color : source_color;

void vertex() {
	// Called for every vertex the material is visible on.
}

uniform sampler2D screen_texture : 
	hint_screen_texture, 
	repeat_disable, 
	filter_linear;
	
float sample_fin_alpha_curve(float y) {
	int ind_low = int(y * (float(num_points) - 1.0));
	float interp = y * (float(num_points) - 1.0) - float(ind_low);
	
	if (ind_low == num_points - 1) {
		return alpha_uv_curve[num_points - 1].y;
	}
	int ind_high = ind_low + 1;
	return alpha_uv_curve[ind_low].y + interp * (alpha_uv_curve[ind_high].y - alpha_uv_curve[ind_low].y);
}

void fragment() {
	COLOR = vec4(UV.x, UV.y, 0.0, 1.0);
	
	vec2 uv = SCREEN_UV;
	vec2 offset = SCREEN_PIXEL_SIZE * blur_amount;

	vec4 blurred = vec4(0.0);

	blurred += texture(screen_texture, uv + vec2(-offset.x, -offset.y));
	blurred += texture(screen_texture, uv + vec2( offset.x, -offset.y));
	blurred += texture(screen_texture, uv + vec2(-offset.x,  offset.y));
	blurred += texture(screen_texture, uv + vec2( offset.x,  offset.y));
	blurred += texture(screen_texture, uv);

	blurred /= 5.0;
	
	float alpha = sample_fin_alpha_curve(UV.x);
	COLOR = vec4(fin_color.r, fin_color.g, fin_color.b, alpha);
	COLOR.rgb = mix(blurred.rgb, COLOR.rgb, COLOR.a);
	COLOR.a = 1.0;
	// Called for every pixel the material is visible on.
}

//void light() {
//	// Called for every pixel for every light affecting the CanvasItem.
//	// Uncomment to replace the default light processing function with this one.
//}
