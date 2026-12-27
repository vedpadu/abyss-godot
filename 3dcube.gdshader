shader_type spatial;

uniform vec4 color_top : source_color = vec4(1.0, 0.0, 0.0, 1.0);    // +Y
uniform vec4 color_bottom : source_color = vec4(0.0, 1.0, 0.0, 1.0); // -Y
uniform vec4 color_right : source_color = vec4(0.0, 0.0, 1.0, 1.0);  // +X
uniform vec4 color_left : source_color = vec4(1.0, 1.0, 0.0, 1.0);   // -X
uniform vec4 color_front : source_color = vec4(0.0, 1.0, 1.0, 1.0);  // +Z
uniform vec4 color_back : source_color = vec4(1.0, 0.0, 1.0, 1.0);   // -Z

varying vec3 local_normal;

void vertex() {
	// Capture the local-space normal so colors stay locked to the cube when it rotates
	local_normal = NORMAL;
}

void fragment() {
	if (local_normal.y > 0.5) {
		ALBEDO = color_top.rgb;
	} else if (local_normal.y < -0.5) {
		ALBEDO = color_bottom.rgb;
	} else if (local_normal.x > 0.5) {
		ALBEDO = color_right.rgb;
	} else if (local_normal.x < -0.5) {
		ALBEDO = color_left.rgb;
	} else if (local_normal.z > 0.5) {
		ALBEDO = color_front.rgb;
	} else {
		ALBEDO = color_back.rgb;
	}
}
