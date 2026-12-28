shader_type canvas_item;
render_mode unshaded;

//uniform vec4 mantle_color : source_color = vec4(0.65, 0.85, 0.9, 0.35);
uniform vec4 body_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);


void fragment() {
	COLOR = vec4(UV.x, UV.y, 0.0, 1.0);
	
	//COLOR = vec4(0.0, 1.0, alpha_mult, 1.0);
	//COLOR = vec4(SCREEN_UV.x, SCREEN_UV.y, 0.0, 1.0);
	//COLOR.rgba = vec4(mask_uv.x, mask_uv.y, 0, 1.0);
	
	//COLOR.rgba = mix(COLOR.rgba, brown_noise_color, noise);
	//COLOR.rgba = vec4(noise, 0, 0, 1);
	
}

void vertex() {
	// Called for every vertex the material is visible on.
}

//void light() {
//	// Called for every pixel for every light affecting the CanvasItem.
//	// Uncomment to replace the default light processing function with this one.
//}
