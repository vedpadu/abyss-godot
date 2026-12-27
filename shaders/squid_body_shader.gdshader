shader_type canvas_item;
uniform vec4 body_color : source_color;
uniform vec4 tentacle_fade_color: source_color;
uniform float tentacle_color_noise_scale;

void vertex() {
	// Called for every vertex the material is visible on.
}

vec2 random(vec2 uv){
	uv = vec2( dot(uv, vec2(127.1,311.7) ),
			   dot(uv, vec2(269.5,183.3) ) );
	return -1.0 + 2.0 * fract(sin(uv) * 43758.5453123);
}

float noise(vec2 uv) {
	vec2 uv_index = floor(uv);
	vec2 uv_fract = fract(uv);

	vec2 blur = smoothstep(0.0, 1.0, uv_fract);

	return mix( mix( dot( random(uv_index + vec2(0.0,0.0) ), uv_fract - vec2(0.0,0.0) ),
					 dot( random(uv_index + vec2(1.0,0.0) ), uv_fract - vec2(1.0,0.0) ), blur.x),
				mix( dot( random(uv_index + vec2(0.0,1.0) ), uv_fract - vec2(0.0,1.0) ),
					 dot( random(uv_index + vec2(1.0,1.0) ), uv_fract - vec2(1.0,1.0) ), blur.x), blur.y) + 0.5;
}

void fragment() {
	
	if (noise(UV.xy * tentacle_color_noise_scale) + UV.y > 0.8)
	{
		COLOR = tentacle_fade_color;
	}
	else
	{
		COLOR = body_color;
	}
	//COLOR.rgba = vec4(noise(UV.xy * tentacle_color_noise_scale) + UV.y, 0, 0, 1);
	// Called for every pixel the material is visible on.
}

//void light() {
//	// Called for every pixel for every light affecting the CanvasItem.
//	// Uncomment to replace the default light processing function with this one.
//}
