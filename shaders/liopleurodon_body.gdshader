shader_type canvas_item;
render_mode unshaded;

//uniform vec4 mantle_color : source_color = vec4(0.65, 0.85, 0.9, 0.35);
uniform vec4 body_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);
uniform vec4 body_bottom_color : source_color;
varying vec4 roll;

// if change length have to change in script as well
#define num_points 32
uniform vec2 body_radius_curve_points[num_points];
uniform float body_length;

uniform sampler2D silhouette_texture : filter_nearest;

float sample_body_radius_curve(float y) {
	int ind_low = int(y * (float(num_points) - 1.0));
	float interp = y * (float(num_points) - 1.0) - float(ind_low);
	
	if (ind_low == num_points - 1) {
		return body_radius_curve_points[num_points - 1].y;
	}
	int ind_high = ind_low + 1;
	return body_radius_curve_points[ind_low].y + interp * (body_radius_curve_points[ind_high].y - body_radius_curve_points[ind_low].y);
}

void fragment() {
	//float roll_n = mod(roll.x + PI, 2.0 * PI) - PI;
	////roll_n = (roll_n / (2.0 * PI)) + 0.5;
	//float rad = sample_body_radius_curve(UV.y);
	//float y = (UV.x - 0.5) * rad;
	//float true_y = y - rad * sin(roll.x);
	float roll_n = roll.x;
	
	float rad = sample_body_radius_curve(UV.y);
	float y = -(UV.x - 0.5) * body_length;
	float orig_x = sqrt(rad * rad - y * y);
	

	float true_y = y * cos(roll_n) + orig_x * sin(roll_n);

	COLOR = true_y < (-25.0) ? body_bottom_color : body_color;
	
	vec2 uv = vec2(SCREEN_UV.x, SCREEN_UV.y);
	vec4 mask = texture(silhouette_texture, uv);
	//COLOR = vec4(mask.r, mask.g, mask.b, 1.0);
	
}

void vertex() {
	roll = CUSTOM0;
	// Called for every vertex the material is visible on.
}

//void light() {
//	// Called for every pixel for every light affecting the CanvasItem.
//	// Uncomment to replace the default light processing function with this one.
//}
