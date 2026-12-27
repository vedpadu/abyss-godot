shader_type canvas_item;
render_mode unshaded;

//uniform vec4 mantle_color : source_color = vec4(0.65, 0.85, 0.9, 0.35);
uniform vec4 mantle_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);
uniform vec4 brown_noise_color: source_color;
uniform vec4 mantle_secondary_color: source_color;
uniform vec4 dot_color: source_color;

uniform float blur_amount : hint_range(0.0, 10.0) = 2.0;
uniform float min_mantle_alpha : hint_range(0.0, 1.0);
uniform float perlin_noise_scale;
uniform float pixel_size = 0.05;


uniform int octaves = 5;
uniform float frequency = 4.0;
uniform float amplitude = 0.5;
uniform float lacunarity = 2.0; // Frequency multiplier per octave
uniform float gain = 0.5;       // Amplitude multiplier per octave

// if change length have to change in script as well
#define num_points 32
uniform vec2 mantle_radius_curve_points[num_points];

uniform float input_max_rad_x;
#define PI        3.14159265358979323846

uniform float grid_density = 10.0;
uniform float dot_radius = 0.1;
uniform float randomness = 1.0;
uniform float noise_seed = 0.0;

uniform sampler2D screen_texture : 
	hint_screen_texture, 
	repeat_disable, 
	filter_linear;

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


float random_brown(vec2 uv) {
	return fract(sin(dot(uv.xy, vec2(12.9898, 78.233))) * 43758.5453123);
}

float value_noise(vec2 uv) {
	vec2 i = floor(uv);
	vec2 f = fract(uv);
	
	// Smooth interpolation (Hermite curve)
	vec2 u = f * f * (3.0 - 2.0 * f);
	
	float a = random_brown(i);
	float b = random_brown(i + vec2(1.0, 0.0));
	float c = random_brown(i + vec2(0.0, 1.0));
	float d = random_brown(i + vec2(1.0, 1.0));
	
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 uv) {
	float value = 0.0;
	float amp = amplitude;
	float freq = frequency;
	
	for (int i = 0; i < octaves; i++) {
		value += amp * value_noise(uv * freq);
		freq *= lacunarity;
		amp *= gain;
	}
	return value;
}

	
float sample_mantle_radius_curve(float y) {
	int ind_low = int(y * (float(num_points) - 1.0));
	float interp = y * (float(num_points) - 1.0) - float(ind_low);
	
	if (ind_low == num_points - 1) {
		return mantle_radius_curve_points[num_points - 1].y;
	}
	int ind_high = ind_low + 1;
	return mantle_radius_curve_points[ind_low].y + interp * (mantle_radius_curve_points[ind_high].y - mantle_radius_curve_points[ind_low].y);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	return vec2(
		hash12(p),
		hash12(p + 17.17)
	);
}

void fragment() {
	vec2 pixel_uv = floor(UV / pixel_size) * pixel_size;

	vec2 uv = SCREEN_UV;
	vec2 offset = SCREEN_PIXEL_SIZE * blur_amount;

	vec4 blurred = vec4(0.0);

	blurred += texture(screen_texture, uv + vec2(-offset.x, -offset.y));
	blurred += texture(screen_texture, uv + vec2( offset.x, -offset.y));
	blurred += texture(screen_texture, uv + vec2(-offset.x,  offset.y));
	blurred += texture(screen_texture, uv + vec2( offset.x,  offset.y));
	blurred += texture(screen_texture, uv);

	blurred /= 5.0;

	float r = sample_mantle_radius_curve(UV.y);
	float x = (UV.x - 0.5) / input_max_rad_x;
	float see_height = sqrt(r * r - x * x);
	
	
	COLOR.rgba = mix(mantle_secondary_color, mantle_color, see_height);
	COLOR.rgb = mix(blurred.rgb, COLOR.rgb, COLOR.a);
	COLOR.a = 1.0;
	
	float theta = asin(sign(x / r) * pow(abs(clamp(x / r, -1.0, 1.0)), 1.0));
	float u_cylindrical = (((1.0 / PI) * theta * 2.0 * input_max_rad_x) + 0.5);
	vec2 uv_cylinder = vec2(u_cylindrical, UV.y);
	

	vec2 grid_pos = uv_cylinder * grid_density;

	vec2 cell = floor(grid_pos);
	vec2 local_pos = fract(grid_pos);

	float min_dist = 100.0;

	// Check the surrounding 3x3 cells.
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {

			vec2 neighbor = vec2(float(x), float(y));
			vec2 neighbor_cell = cell + neighbor;

			// Random point inside this cell.
			vec2 random_offset = hash22(neighbor_cell);

			// Keep points away from cell boundaries.
			random_offset = mix(vec2(0.5), random_offset, randomness);

			vec2 diff = neighbor + random_offset - local_pos;
			float dist = length(diff);

			min_dist = min(min_dist, dist);
		}
	}

	float dot_mask = 1.0 - smoothstep(
		dot_radius - 0.015,
		dot_radius + 0.015,
		min_dist
	);
	
	//COLOR = mix(COLOR, dot_color, dot_mask);
	//
	vec2 seed = uv_cylinder + vec2(noise_seed, 0.0);
	if (noise(seed.xy * perlin_noise_scale) > 0.6 || noise(seed.xy * perlin_noise_scale) > 0.5 && fbm(uv_cylinder.xy * perlin_noise_scale) > 0.3)
	{
		//COLOR.rgba = mix(COLOR, brown_noise_color, noise(uv_cylinder.xy * perlin_noise_scale));
		COLOR.rgba = brown_noise_color;
	}
	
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
