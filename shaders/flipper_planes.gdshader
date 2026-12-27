shader_type canvas_item;
render_mode unshaded;

//uniform vec4 mantle_color : source_color = vec4(0.65, 0.85, 0.9, 0.35);
uniform vec4 fin_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);


void fragment() {
	
		//COLOR.rgba = mix(COLOR, brown_noise_color, noise(uv_cylinder.xy * perlin_noise_scale));
	COLOR.rgba = fin_color;
	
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
