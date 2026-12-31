extends MeshInstance2D

@onready var physics_handler = get_parent()
@onready var sim_manager = get_tree().get_first_node_in_group("simManager")
@onready var sillhouette_camera = get_tree().get_first_node_in_group("creature_sillhouette_camera")
@export var flipper_resolution : int
@export var body_resolution : int
@export var flipper_height_curve : Curve
@export var flipper_max_height : float
@export var flipper_shape_top : Curve
@export var flipper_shape_bottom : Curve
@export var flipper_center_offset : Curve
@export var flipper_top_color : Color
@export var flipper_bottom_color : Color
@export var flipper_left_color : Color
@export var flipper_right_color : Color
@export var body_color : Color
@export var body_bottom_color : Color
@export var flipper_roll_response_curve : Curve
var flipper_meshes = []
var flipper_draw_orders := PackedInt32Array()


var flipper_verts := PackedVector2Array()
var flipper_verts_3d := PackedVector3Array()
var flipper_indices := PackedInt32Array()
var flipper_depths := PackedFloat32Array()

var body_verts := PackedVector2Array()
var body_verts_3d := PackedVector3Array()
var body_indices := PackedInt32Array()
var body_colors := PackedColorArray()
var body_attributes := PackedByteArray()
var body_uvs := PackedVector2Array()
var body_rolls := PackedFloat32Array()

var sillhouette_mesh : MeshInstance3D
var flipper_meshes_3d = []
var start_time : float
var done_print : bool
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	await physics_handler.ready
	await sillhouette_camera.ready
	start_time = Time.get_ticks_msec() / 1000.0
	initialize_flipper_mesh()
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if Time.get_ticks_msec() / 1000.0 - start_time > 3 and not done_print:
		done_print = true
		var texture: ViewportTexture = sillhouette_camera.get_parent().get_texture()
		var image: Image = texture.get_image()
		print(image.get_format())
		var i = 0
		#for y in range(image.get_height()):
		#	for x in range(image.get_width()):
		#		i = i + 1
		#		var pixel: Color = image.get_pixel(x, y)
		#		if pixel.a > 0 and pixel.r > 0:
		#			
		#			#if pixel.r < 1.0:
		#			print("x: %d, y: %d: %.9f" % [x, y, pixel.r])
		#			#print("(", x, ", ", y, "): ", pixel)
	pass

func _physics_process(delta: float) -> void:
	#await RenderingServer.frame_post_draw
	update_flipper_mesh()
	
func run_body_calculations(init_pass: bool):
	var physics_nodes = physics_handler.bodyNodeIndices
	
	if init_pass:
		body_verts.resize((body_resolution) * 2) # extra set of vertices to cut off color regions
		body_verts_3d.resize((body_resolution) * 2)
		body_colors.resize((body_resolution) * 2)
		body_rolls.resize((body_resolution) * 2)
		body_attributes.resize((body_resolution) * 2 * 12)
		body_indices.resize((body_resolution - 1) * 6)
		body_uvs.resize((body_resolution) * 2)
		
	for i in range(body_resolution):
		# corresponding index in the physics nodes
		var physics_ind: float = (float(i) / (body_resolution - 1)) * (physics_nodes.size() - 1)
		var roll : float
		var p : Vector2
		var tangent: Vector2
		if int(physics_ind) == physics_nodes.size() - 1: # ending node
			p = sim_manager.get_position_2d(physics_nodes[physics_nodes.size() - 1])
			tangent = p - sim_manager.get_position_2d(physics_nodes[physics_nodes.size() - 2])
			roll = physics_handler.body_rolls[physics_nodes.size() - 1]
		elif i == 0: # starting node
			p = sim_manager.get_position_2d(physics_nodes[0]) 
			tangent = sim_manager.get_position_2d(physics_nodes[1]) - p
			roll = physics_handler.body_rolls[0]
		else:
			var prev = int(physics_ind)
			var next = prev + 1
			var interp = float(physics_ind - prev)
			var prev_p = sim_manager.get_position_2d(physics_nodes[prev])
			var next_p = sim_manager.get_position_2d(physics_nodes[next])
			p = prev_p + interp * (next_p - prev_p)
			tangent = next_p - prev_p
			roll = physics_handler.body_rolls[prev] + interp * (physics_handler.body_rolls[next] - physics_handler.body_rolls[prev])
		tangent = tangent.normalized()
		var normal = Vector2(-tangent.y, tangent.x)
		var rad = physics_handler.body_node_radius * physics_handler.body_radius_curve.sample(float(i) / float(body_resolution - 1))
	
		var left = p + rad * normal
		var right = p - rad * normal
		var current_left = i * 2
		var current_right = i * 2 + 1
		body_verts[current_left] = to_local(left)
		body_verts[current_right] = to_local(right)
		body_verts_3d[current_left] = Vector3(body_verts[current_left].x, -body_verts[current_left].y, 0)
		body_verts_3d[current_right] = Vector3(body_verts[current_right].x, -body_verts[current_right].y, 0)
		body_colors[current_left] = body_color
		body_colors[current_right] = body_color
		var distUV = rad / float(physics_handler.body_units_length)
		body_uvs[current_left] = Vector2(0.5 - distUV, float(i) / (body_resolution - 1))
		body_uvs[current_right] = Vector2(0.5 + distUV, float(i) / (body_resolution - 1))
		body_rolls[current_left] = roll
		body_rolls[current_right] = roll
		body_attributes.encode_float(current_left * 12, body_uvs[current_left].x)
		body_attributes.encode_float(current_left * 12 + 4, body_uvs[current_left].y)
		#body_attributes.encode_float(current_left * 12 + 8, (1.0 + sin((Time.get_ticks_msec() / 1000.0 - start_time))) / 2)
		body_attributes.encode_float(current_left * 12 + 8, roll)
		
		body_attributes.encode_float(current_right * 12, body_uvs[current_right].x)
		body_attributes.encode_float(current_right * 12 + 4, body_uvs[current_right].y)
		body_attributes.encode_float(current_right * 12 + 8, roll)
		if init_pass and i > 0:
			body_indices[6 * (i - 1)] = (current_left)
			body_indices[6 * (i - 1) + 1] = (current_left - 2)
			body_indices[6 * (i - 1) + 2] = (current_right - 2)
			
			body_indices[6 * (i - 1) + 3] = (current_left)
			body_indices[6 * (i - 1) + 4] = (current_right - 2)
			body_indices[6 * (i - 1) + 5] = (current_right)
			
func run_flipper_calculations(init_pass: bool):
	# in one flipper surface, there are flipper_resolution * 2 vertices
	# in the middle band, there are flipper_resolution * 4 vertices
	var num_flippers = physics_handler.flipper_targets.size()
	var num_verts_one_flipper = 2 * (flipper_resolution * 2)
	var num_inds_one_flipper = 2 * ((flipper_resolution - 1) * 6) + 2 * ((flipper_resolution - 1) * 6) + 6 + 6
	#var num_inds_one_flipper = 2 * ((flipper_resolution - 1) * 6) + 2 * ((flipper_resolution - 1) * 6) + 6
	if init_pass:
		flipper_verts.resize(num_flippers * num_verts_one_flipper)
		flipper_verts_3d.resize(num_flippers * num_verts_one_flipper)
		flipper_indices.resize(num_flippers * num_inds_one_flipper)
		flipper_depths.resize(num_flippers * num_verts_one_flipper)
		flipper_draw_orders.resize(num_flippers * 4)
	var flipper_dists = [physics_handler.flipper_dist_1, physics_handler.flipper_dist_2]
	for i in range(physics_handler.flipper_targets.size()):
		#if i > 0 and i < 3:
		#	continue
		var ex_screen = (sim_manager.get_position_2d(physics_handler.flipper_target_parents[i * 2 + 1]) - sim_manager.get_position_2d(physics_handler.flipper_target_parents[i * 2])).normalized()
		# Convert the basis to mathematical coordinates
		var ex = Vector2(ex_screen.x, -ex_screen.y)
		var ey = Vector2(-ex.y, ex.x)
		var ex_3d = Vector3(ex_screen.x, -ex_screen.y, 0)
		var ey_3d = Vector3(-ex_3d.y, ex_3d.x, 0)
		var ez_3d = Vector3(0, 0, 1)
		var ind = flipper_dists[i / 2] * (physics_handler.num_body_nodes - 1)
		var ind_parent = int(ind)
		
		var alpha = physics_handler.body_rolls[ind_parent] + physics_handler.body_roll
		
		#if i % 2 == 1:
		#	ez_3d = Vector3(0, 0, -1)
			#alpha = alpha + physics_handler.flipper_attachment_0_angle[i] - physics_handler.flipper_attachment_0_angle[i - 1]
			#alpha = -alpha
		var u_3d = cos(alpha) * ey_3d + sin(alpha) * ez_3d
		var v_3d = -sin(alpha) * ey_3d + cos(alpha) * ez_3d
		if i % 2 == 1:
			v_3d = -v_3d
		var pos_2d_raw = sim_manager.get_position_2d(physics_handler.flipper_particles[i * 2 + 1]) - sim_manager.get_position_2d(physics_handler.flipper_particles[i * 2])
		pos_2d_raw = Vector2(pos_2d_raw.x, -pos_2d_raw.y)
		var pos_2d = Vector2(pos_2d_raw.dot(ex), pos_2d_raw.dot(ey))
		#pos_2d = Vector2(Vector3(pos_2d_raw.x, pos_2d_raw.y, 0).dot(ex_3d), Vector3(pos_2d_raw.x, pos_2d_raw.y, 0).dot(u_3d))
		#var x = pos_2d.x
		#var y = pos_2d.y
		#
		#
		#
		var R = physics_handler.flipper_radius
		#
		#
		#var p = Vector3(x, y, sqrt(R * R - x * x - y * y))
		var c = cos(alpha)
		var s = sin(alpha)
		var dx = pos_2d.x
		var dy = pos_2d.y
		var q2 = R * R - dx * dx - dy * dy
		var w = sqrt(max(0.0, q2))

		var p1 = Vector3(
			dx,
			dy * c + w * s,
			-dy * s + w * c
		)

		var p2 = Vector3(
			dx,
			dy * c - w * s,
			-dy * s - w * c
		)
		#var p = p1
		#if p1.z < 0:
		#	p = p2
			
		var p = physics_handler.flipper_previous_ps[i]
		#var pos_2d_raw = sim_manager.positions[physics_handler.flipper_particles[i * 2 + 1]] - sim_manager.positions[physics_handler.flipper_particles[i * 2]]
#
		#pos_2d_raw = Vector2(pos_2d_raw.x, -pos_2d_raw.y)
#
		#var dx = pos_2d_raw.dot(ex)
		#var dy = pos_2d_raw.dot(ey)
#
		#var R = physics_handler.flipper_radius
		#var alpha = physics_handler.body_roll
#
		#var root = sqrt(max(0.0, R * R - dx * dx - dy * dy))
#
		#var y1 = dy * cos(alpha) + sin(alpha) * root
		#var y2 = dy * cos(alpha) - sin(alpha) * root
#
		#var y = y1 if y1 < 0.0 else y2
		#var z = sqrt(max(0.0, R * R - dx * dx - y * y))
#
		#var p = Vector3(dx, y, z)
		var body_radius = physics_handler.body_radius_curve.sample(flipper_dists[i / 2]) * physics_handler.body_node_radius
		
		var flipper_z = (body_radius * cos(alpha + physics_handler.flipper_attachment_0_angle[i]))
		var n0 = p / R
		
		
		var forward = ex_3d * n0.x + u_3d * n0.y + v_3d * n0.z
		var roll = physics_handler.flipper_rolls[i]
		var reference_up = u_3d
		#if i % 2 == 1:
		#	#reference_up = -u_3d
		#	roll = -roll
		var right = forward.cross(reference_up).normalized()
		var up = right.cross(forward).normalized()
		
		if right.length_squared() < 1e-6:
			right = Vector3.RIGHT
		else:
			right = right.normalized()
		#var up = right.cross(forward).normalized()

		#var q = Quaternion(physics_handler.flipper_previous_ps[i].normalized(), n0)

		#var right_local = physics_handler.flipper_prev_rights[i]
		#var up_local = physics_handler.flipper_prev_ups[i]


		#var right_local = n0.cross(Vector3.UP).normalized()
		##if i % 2 == 1:
		##	right_local = n0.cross(Vector3.UP).normalized()
		#var up_local = right_local.cross(n0).normalized()
		
		var right_local = n0.cross(physics_handler.flipper_prev_ups[i])
		var up_local = physics_handler.flipper_prev_ups[i]
		#var roll_dir = cos(roll) * up + sin(roll) * right
		var roll_dir = cos(roll) * up_local + sin(roll) * right_local
		var other_dir = roll_dir.cross(n0)
		
		#if i % 2 == 1:
		#	roll = -roll
		#var roll_dir_world =  cos(roll) * up + sin(roll) * right
		
		var roll_dir_world = ex_3d * roll_dir.x + u_3d * roll_dir.y + v_3d * roll_dir.z
		
		var other_dir_world = ex_3d * other_dir.x + u_3d * other_dir.y + v_3d * other_dir.z
		#var other_dir_world = roll_dir_world.cross(forward)
		#if i == 3:
		#	print("roll: ", physics_handler.flipper_rolls[i])
		#	print("Roll Dir: ", roll_dir_world)
		#	print("Other Dir: ", other_dir_world)
		#print("i: ", i)
		#print("ROLL DIR: ", roll_dir_world.dot(Vector3(0, 0, 1)))
		var draw_order_offset = -4
		if flipper_z > 0:
			draw_order_offset = 9
		var ref_vector = Vector3(0, 0, 1)
		#if i % 2 == 1:
		#	ref_vector = Vector3(0, 0, -1)
		if roll_dir_world.dot(Vector3(0, 0, 1)) > 0:
			flipper_draw_orders[i * 4] = 3 + draw_order_offset
			flipper_draw_orders[i * 4 + 1] = 0 + draw_order_offset
			#flipper_draw_orders[i * 3 + 3] = 1
		else:
			flipper_draw_orders[i * 4] = 0 + draw_order_offset
			flipper_draw_orders[i * 4 + 1] = 3 + draw_order_offset
		if other_dir_world.dot(Vector3(0, 0, 1)) > 0:
			flipper_draw_orders[i * 4 + 2] = 1 + draw_order_offset # left band
			flipper_draw_orders[i * 4 + 3] = 2 + draw_order_offset
			if i % 2 == 1:
				flipper_draw_orders[i * 4 + 2] = 2 + draw_order_offset # left band
				flipper_draw_orders[i * 4 + 3] = 1 + draw_order_offset
		else:
			flipper_draw_orders[i * 4 + 2] = 2 + draw_order_offset
			flipper_draw_orders[i * 4 + 3] = 1 + draw_order_offset
			if i % 2 == 1:
				flipper_draw_orders[i * 4 + 2] = 1 + draw_order_offset # left band
				flipper_draw_orders[i * 4 + 3] = 2 + draw_order_offset
		
		
		for j in range(flipper_resolution):
			var sample_pt = float(j) / (flipper_resolution - 1)
			var o = flipper_center_offset.sample(sample_pt)
			var h = flipper_height_curve.sample(sample_pt) * flipper_max_height
			var forward_dir = Vector3(0, 0, R)
			var raw_dir = Vector3(0, 1, 0)
			var raw_other_dir = Vector3(1, 0, 0)
			var lerp_val = flipper_roll_response_curve.sample(sample_pt)
			#if i == 0 and j == 2:
			#	print(forward_dir)
			#	print(p)
			#	print(lerp_val)
			#forward_dir = p
			var left_pt_top = p * 2 * sample_pt + roll_dir * h + other_dir * (o + -flipper_shape_bottom.sample(sample_pt) * physics_handler.flipper_outer_radius)
			var right_pt_top = p * 2 * sample_pt + roll_dir * h + other_dir * (o + flipper_shape_top.sample(sample_pt) * physics_handler.flipper_outer_radius)
			var left_pt_bot = p * 2 * sample_pt + roll_dir * -h + other_dir * (o + -flipper_shape_bottom.sample(sample_pt) * physics_handler.flipper_outer_radius)
			var right_pt_bot = p * 2 * sample_pt + roll_dir * -h + other_dir * (o + flipper_shape_top.sample(sample_pt) * physics_handler.flipper_outer_radius)
			
			var r_left_pt_top = forward_dir * 2 * sample_pt + raw_dir * h + raw_other_dir * (o + -flipper_shape_bottom.sample(sample_pt) * physics_handler.flipper_outer_radius)
			var r_right_pt_top = forward_dir * 2 * sample_pt + raw_dir * h + raw_other_dir * (o + flipper_shape_top.sample(sample_pt) * physics_handler.flipper_outer_radius)
			var r_left_pt_bot = forward_dir * 2 * sample_pt + raw_dir * -h + raw_other_dir * (o + -flipper_shape_bottom.sample(sample_pt) * physics_handler.flipper_outer_radius)
			var r_right_pt_bot = forward_dir * 2 * sample_pt + raw_dir * -h + raw_other_dir * (o + flipper_shape_top.sample(sample_pt) * physics_handler.flipper_outer_radius)
			
			left_pt_top = r_left_pt_top.lerp(left_pt_top, lerp_val)
			right_pt_top = r_right_pt_top.lerp(right_pt_top, lerp_val)
			left_pt_bot = r_left_pt_bot.lerp(left_pt_bot, lerp_val)
			right_pt_bot = r_right_pt_bot.lerp(right_pt_bot, lerp_val)
			left_pt_top = ex_3d * left_pt_top.x + u_3d * left_pt_top.y + v_3d * left_pt_top.z
			right_pt_top = ex_3d * right_pt_top.x + u_3d * right_pt_top.y + v_3d * right_pt_top.z
			left_pt_bot = ex_3d * left_pt_bot.x + u_3d * left_pt_bot.y + v_3d * left_pt_bot.z
			right_pt_bot = ex_3d * right_pt_bot.x + u_3d * right_pt_bot.y + v_3d * right_pt_bot.z
			var p_world = ex_3d * p.x + u_3d * p.y + v_3d * p.z
			#left_pt_top = left_pt_top - 0 * p_world
			#right_pt_top = right_pt_top - 0 * p_world
			#left_pt_bot = left_pt_bot - 0 * p_world
			#right_pt_bot = right_pt_bot - 0 * p_world
			#left_pt_top = left_pt_top - 0.3 * left_pt_top
			#right_pt_top = right_pt_top - 0.3 * right_pt_top
			#left_pt_bot = left_pt_bot - 0.3 * left_pt_bot
			#right_pt_bot = right_pt_bot - 0.3 * right_pt_bot
			var currentLeft = i * num_verts_one_flipper + j * 2
			var currentRight = i * num_verts_one_flipper + j * 2 + 1
			flipper_verts_3d[currentLeft] = Vector3(left_pt_top.x, -left_pt_top.y, left_pt_top.z + flipper_z) + sim_manager.positions[physics_handler.flipper_particles[i * 2]] - Vector3(global_position.x, global_position.y, 0.0)
			flipper_verts_3d[currentRight] = Vector3(right_pt_top.x, -right_pt_top.y, right_pt_top.z + flipper_z) + sim_manager.positions[physics_handler.flipper_particles[i * 2]] - Vector3(global_position.x, global_position.y, 0.0)
			flipper_verts_3d[currentLeft + flipper_resolution * 2] = Vector3(left_pt_bot.x, -left_pt_bot.y, left_pt_bot.z + flipper_z) + sim_manager.positions[physics_handler.flipper_particles[i * 2]] - Vector3(global_position.x, global_position.y, 0.0)
			flipper_verts_3d[currentRight + flipper_resolution * 2] = Vector3(right_pt_bot.x, -right_pt_bot.y, right_pt_bot.z + flipper_z) + sim_manager.positions[physics_handler.flipper_particles[i * 2]] - Vector3(global_position.x, global_position.y, 0.0)
			
			flipper_verts[currentLeft] = Vector2(flipper_verts_3d[currentLeft].x, flipper_verts_3d[currentLeft].y)
			flipper_verts[currentRight] = Vector2(flipper_verts_3d[currentRight].x, flipper_verts_3d[currentRight].y)
			flipper_verts[currentLeft + flipper_resolution * 2] = Vector2(flipper_verts_3d[currentLeft + flipper_resolution * 2].x, flipper_verts_3d[currentLeft + flipper_resolution * 2].y)
			flipper_verts[currentRight + flipper_resolution * 2] = Vector2(flipper_verts_3d[currentRight + flipper_resolution * 2].x, flipper_verts_3d[currentRight + flipper_resolution * 2].y)
			
			flipper_verts_3d[currentLeft] = Vector3(flipper_verts_3d[currentLeft].x, -flipper_verts_3d[currentLeft].y, flipper_verts_3d[currentLeft].z)
			flipper_verts_3d[currentRight] = Vector3(flipper_verts_3d[currentRight].x, -flipper_verts_3d[currentRight].y, flipper_verts_3d[currentRight].z)
			flipper_verts_3d[currentLeft + flipper_resolution * 2] = Vector3(flipper_verts_3d[currentLeft + flipper_resolution * 2].x, -flipper_verts_3d[currentLeft + flipper_resolution * 2].y, flipper_verts_3d[currentLeft + flipper_resolution * 2].z)
			flipper_verts_3d[currentRight + flipper_resolution * 2] = Vector3(flipper_verts_3d[currentRight + flipper_resolution * 2].x, -flipper_verts_3d[currentRight + flipper_resolution * 2].y, flipper_verts_3d[currentRight + flipper_resolution * 2].z)
			
			#flipper_verts[currentLeft] = Vector2(left_pt_top.x, -left_pt_top.y) + sim_manager.get_position_2d(physics_handler.flipper_particles[i * 2]) - global_position
			#flipper_verts[currentRight] = Vector2(right_pt_top.x, -right_pt_top.y) + sim_manager.get_position_2d(physics_handler.flipper_particles[i * 2]) - global_position
			#flipper_verts[currentLeft + flipper_resolution * 2] = Vector2(left_pt_bot.x, -left_pt_bot.y) + sim_manager.get_position_2d(physics_handler.flipper_particles[i * 2]) - global_position
			#flipper_verts[currentRight + flipper_resolution * 2] = Vector2(right_pt_bot.x, -right_pt_bot.y) + sim_manager.get_position_2d(physics_handler.flipper_particles[i * 2]) - global_position
			
			flipper_depths[currentLeft] = flipper_verts_3d[currentLeft].z
			flipper_depths[currentRight] = flipper_verts_3d[currentRight].z
			flipper_depths[currentLeft + flipper_resolution * 2] = flipper_verts_3d[currentLeft + flipper_resolution * 2].z
			flipper_depths[currentRight + flipper_resolution * 2] = flipper_verts_3d[currentRight + flipper_resolution * 2].z
			
			#flipper_depths[currentLeft] = left_pt_top.z + flipper_z
			#flipper_depths[currentRight] = right_pt_top.z + flipper_z
			#flipper_depths[currentLeft + flipper_resolution * 2] = left_pt_bot.z + flipper_z
			#flipper_depths[currentRight + flipper_resolution * 2] = right_pt_bot.z + flipper_z
			
			
			if init_pass and j > 0:
				var start_top_tris = i * num_inds_one_flipper + (j - 1) * 6
				var start_bot_tris = i * num_inds_one_flipper + ((flipper_resolution - 1) * 6) + (j - 1) * 6
				var start_left_band = i * num_inds_one_flipper + 2 * ((flipper_resolution - 1) * 6) + (j - 1) * 6
				#var start_right_band = i * num_inds_one_flipper + 3 * ((flipper_resolution - 1) * 6) + (j - 1) * 6
				var start_right_band = i * num_inds_one_flipper + 3 * ((flipper_resolution - 1) * 6) + (j - 1) * 6 + 6
				#TODO: band triangles
				flipper_indices[start_top_tris] = j * 2 - 2
				flipper_indices[start_top_tris + 1] = j * 2 + 1 - 2
				flipper_indices[start_top_tris + 2] = j * 2 + 1
				
				flipper_indices[start_top_tris + 3] = j * 2 - 2
				flipper_indices[start_top_tris + 4] = j * 2 + 1
				flipper_indices[start_top_tris + 5] = j * 2
				
				flipper_indices[start_bot_tris] = j * 2 - 2
				flipper_indices[start_bot_tris + 1] = j * 2 + 1 - 2
				flipper_indices[start_bot_tris + 2] = j * 2 + 1
				
				flipper_indices[start_bot_tris + 3] = j * 2 - 2
				flipper_indices[start_bot_tris + 4] = j * 2 + 1
				flipper_indices[start_bot_tris + 5] = j * 2
				
				flipper_indices[start_left_band] = j * 2 - 2
				flipper_indices[start_left_band + 1] = j * 2
				flipper_indices[start_left_band + 2] = j * 2 + flipper_resolution * 2
				
				flipper_indices[start_left_band + 3] = j * 2 - 2
				flipper_indices[start_left_band + 4] = j * 2 + flipper_resolution * 2
				flipper_indices[start_left_band + 5] = j * 2 - 2 + flipper_resolution * 2
				
				flipper_indices[start_right_band] = (j * 2 + 1) - 2
				flipper_indices[start_right_band + 1] = (j * 2 + 1)
				flipper_indices[start_right_band + 2] = (j * 2 + 1) + flipper_resolution * 2
				
				flipper_indices[start_right_band + 3] = (j * 2 + 1) - 2
				flipper_indices[start_right_band + 4] = (j * 2 + 1) + flipper_resolution * 2
				flipper_indices[start_right_band + 5] = (j * 2 + 1) - 2 + flipper_resolution * 2
		
		if init_pass:
			flipper_indices[6 + i * num_inds_one_flipper + 4 * ((flipper_resolution - 1) * 6)] = (flipper_resolution - 1) * 2
			flipper_indices[6 + i * num_inds_one_flipper + 4 * ((flipper_resolution - 1) * 6) + 1] = (flipper_resolution - 1) * 2 + 1
			flipper_indices[6 + i * num_inds_one_flipper + 4 * ((flipper_resolution - 1) * 6) + 2] = (flipper_resolution - 1) * 2 + 1 + flipper_resolution * 2
			
			flipper_indices[6 + i * num_inds_one_flipper + 4 * ((flipper_resolution - 1) * 6) + 3] = (flipper_resolution - 1) * 2
			flipper_indices[6 + i * num_inds_one_flipper + 4 * ((flipper_resolution - 1) * 6) + 4] = (flipper_resolution - 1) * 2 + 1 + flipper_resolution * 2
			flipper_indices[6 + i * num_inds_one_flipper + 4 * ((flipper_resolution - 1) * 6) + 5] = (flipper_resolution - 1) * 2 + flipper_resolution * 2
			
			flipper_indices[i * num_inds_one_flipper + 3 * ((flipper_resolution - 1) * 6)] = (0) * 2
			flipper_indices[i * num_inds_one_flipper + 3 * ((flipper_resolution - 1) * 6) + 1] = (0) * 2 + 1
			flipper_indices[i * num_inds_one_flipper + 3 * ((flipper_resolution - 1) * 6) + 2] = (0) * 2 + 1 + flipper_resolution * 2
			
			flipper_indices[i * num_inds_one_flipper + 3 * ((flipper_resolution - 1) * 6) + 3] = (0) * 2
			flipper_indices[i * num_inds_one_flipper + 3 * ((flipper_resolution - 1) * 6) + 4] = (0) * 2 + 1 + flipper_resolution * 2
			flipper_indices[i * num_inds_one_flipper + 3 * ((flipper_resolution - 1) * 6) + 5] = (0) * 2 + flipper_resolution * 2
	
func initialize_flipper_mesh():
	run_body_calculations(true)
	# Shift the custom format enum into the CUSTOM0 bit slot
	var flags: int = Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	
	var arrays_body := []
	arrays_body.resize(Mesh.ARRAY_MAX)
	arrays_body[Mesh.ARRAY_VERTEX] = body_verts
	arrays_body[Mesh.ARRAY_INDEX] = body_indices
	arrays_body[Mesh.ARRAY_TEX_UV] = body_uvs
	arrays_body[Mesh.ARRAY_CUSTOM0] = body_rolls
	
	var body_arr_mesh := ArrayMesh.new()
	body_arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays_body, [], {}, flags)
	mesh = body_arr_mesh
	z_index = 0
	
	var body_material = ShaderMaterial.new()
	body_material.shader = load("res://shaders/liopleurodon_body.gdshader")
	body_material.set_shader_parameter("body_color", body_color)
	body_material.set_shader_parameter("body_length", physics_handler.body_units_length)
	body_material.set_shader_parameter("body_bottom_color", body_bottom_color)
	body_material.set_shader_parameter("silhouette_texture", sillhouette_camera.get_parent().get_texture())
			
	
	var curve_points := PackedVector2Array()
	# if change here have to change in shader as well
	var num_points = 32
	curve_points.resize(num_points)
	for i in range(num_points):
		var sample_point = (float(i) / (num_points - 1))
		curve_points[i] = Vector2(float(i) / (num_points - 1), physics_handler.body_node_radius * physics_handler.body_radius_curve.sample(sample_point))
	body_material.set_shader_parameter("body_radius_curve_points", curve_points)
	
	material = body_material
	
	var arrays_sil := []
	arrays_sil.resize(Mesh.ARRAY_MAX)
	arrays_sil[Mesh.ARRAY_VERTEX] = body_verts_3d
	arrays_sil[Mesh.ARRAY_INDEX] = body_indices
	
	var sil_arr_mesh := ArrayMesh.new()
	sil_arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays_sil)
	sillhouette_mesh = MeshInstance3D.new()
	sillhouette_camera.add_child(sillhouette_mesh)
	sillhouette_mesh.global_position = Vector3(global_position.x, -global_position.y, 0.0)
	sillhouette_mesh.mesh = sil_arr_mesh
	var sil_color = sillhouette_camera.add_mesh()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = sil_color
	#mat.albedo_color = Color(0.5, 0.5, 0.5, 1.0)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.vertex_color_use_as_albedo = false
	mat.disable_receive_shadows = true
	mat.disable_fog = true


	sillhouette_mesh.material_override = mat
	#sillhouette_mesh.visibility_layer = 2
	
	run_flipper_calculations(true)
	print(flipper_depths)
	
	var num_flippers = physics_handler.flipper_targets.size()
	var num_verts_one_flipper = 2 * (flipper_resolution * 2)
	var num_inds_one_flipper = 2 * ((flipper_resolution - 1) * 6) + 2 * ((flipper_resolution - 1) * 6) + 6 + 6
	for i in range(num_flippers):
		# top bottom left right
		var flipper_vert_starts = [i * num_verts_one_flipper, \
		i * num_verts_one_flipper + (flipper_resolution * 2), \
		i * num_verts_one_flipper, \
		i * num_verts_one_flipper]
		var flipper_vert_ends = [i * num_verts_one_flipper + (flipper_resolution * 2), \
		 i * num_verts_one_flipper + 2 * (flipper_resolution * 2),  \
		(i + 1) * num_verts_one_flipper, \
		(i + 1) * num_verts_one_flipper]
		var flipper_ind_starts = [i * num_inds_one_flipper, \
		i * num_inds_one_flipper + ((flipper_resolution - 1) * 6), \
		i * num_inds_one_flipper + 2 * ((flipper_resolution - 1) * 6), \
		i * num_inds_one_flipper + 3 * ((flipper_resolution - 1) * 6) + 6]
		var flipper_ind_ends = [i * num_inds_one_flipper + ((flipper_resolution - 1) * 6),  \
		i * num_inds_one_flipper + 2 * ((flipper_resolution - 1) * 6), \
		i * num_inds_one_flipper + 3 * ((flipper_resolution - 1) * 6) + 6, \
		(i + 1) * num_inds_one_flipper]
		var flipper_colors = [flipper_top_color, flipper_bottom_color, flipper_left_color, flipper_right_color]
		for j in range(4):
			var mesh_t = MeshInstance2D.new()
			add_child(mesh_t)
			mesh_t.position = Vector2(0, 0)
			flipper_meshes.append(mesh_t)
			
			var mesh_sil = MeshInstance3D.new()
			sillhouette_camera.add_child(mesh_sil)
			mesh_sil.global_position = Vector3(global_position.x, -global_position.y, 0)
			flipper_meshes_3d.append(mesh_sil)
			var sil_color_fin = sillhouette_camera.add_mesh()
			
			var arrays_flip := []
			arrays_flip.resize(Mesh.ARRAY_MAX)
			arrays_flip[Mesh.ARRAY_VERTEX] = flipper_verts.slice(flipper_vert_starts[j], flipper_vert_ends[j])
			arrays_flip[Mesh.ARRAY_INDEX] = flipper_indices.slice(flipper_ind_starts[j], flipper_ind_ends[j])
			arrays_flip[Mesh.ARRAY_CUSTOM0] = flipper_depths.slice(flipper_vert_starts[j], flipper_vert_ends[j])
			
			var flip_material = ShaderMaterial.new()
			flip_material.shader = load("res://shaders/flipper_planes.gdshader")
			flip_material.set_shader_parameter("fin_color", flipper_colors[j])
			flip_material.set_shader_parameter("silhouette_texture", sillhouette_camera.get_parent().get_texture())
			flip_material.set_shader_parameter("silhouette_color", sil_color_fin)
			var flip_arr_mesh := ArrayMesh.new()
			flip_arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays_flip, [], {}, flags)
			flipper_meshes[i * 4 + j].mesh = flip_arr_mesh
			flipper_meshes[i * 4 + j].z_index = flipper_draw_orders[i * 4 + j]
			flipper_meshes[i * 4 + j].material = flip_material
			
			var arrays_sil_flip := []
			arrays_sil_flip.resize(Mesh.ARRAY_MAX)
			arrays_sil_flip[Mesh.ARRAY_VERTEX] = flipper_verts_3d.slice(flipper_vert_starts[j], flipper_vert_ends[j])
			arrays_sil_flip[Mesh.ARRAY_INDEX] = flipper_indices.slice(flipper_ind_starts[j], flipper_ind_ends[j])
			
			var flip_sil_arr_mesh := ArrayMesh.new()
			flip_sil_arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays_sil_flip)
			mesh_sil.mesh = flip_sil_arr_mesh
			var flip_mat := StandardMaterial3D.new()
			flip_mat.albedo_color = sil_color_fin
			flip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flip_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			flip_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			flip_mat.vertex_color_use_as_albedo = false
			flip_mat.disable_receive_shadows = true
			flip_mat.disable_fog = true


			mesh_sil.material_override = flip_mat

func update_flipper_mesh():
	run_body_calculations(false)
	mesh.surface_update_vertex_region(
			0,
			0,
			body_verts.to_byte_array()
		)
	mesh.surface_update_attribute_region(
			0,
			0,
			body_attributes
		)
	
	sillhouette_mesh.mesh.surface_update_vertex_region(
			0,
			0,
			body_verts_3d.to_byte_array()
		)
	run_flipper_calculations(false)
	var num_flippers = physics_handler.flipper_targets.size()
	var num_verts_one_flipper = 2 * (flipper_resolution * 2)
	for i in range(num_flippers):
		var flipper_vert_starts = [i * num_verts_one_flipper, \
		i * num_verts_one_flipper + (flipper_resolution * 2), \
		i * num_verts_one_flipper, \
		i * num_verts_one_flipper]
		var flipper_vert_ends = [i * num_verts_one_flipper + (flipper_resolution * 2), \
		 i * num_verts_one_flipper + 2 * (flipper_resolution * 2),  \
		(i + 1) * num_verts_one_flipper, \
		(i + 1) * num_verts_one_flipper]
		for j in range(4):
			flipper_meshes[i * 4 + j].mesh.surface_update_vertex_region(
				0,
				0,
				flipper_verts.slice(flipper_vert_starts[j], flipper_vert_ends[j]).to_byte_array()
			)
			flipper_meshes_3d[i * 4 + j].mesh.surface_update_vertex_region(
				0,
				0,
				flipper_verts_3d.slice(flipper_vert_starts[j], flipper_vert_ends[j]).to_byte_array()
			)
			flipper_meshes[i * 4 + j].mesh.surface_update_attribute_region(
				0,
				0,
				flipper_depths.slice(flipper_vert_starts[j], flipper_vert_ends[j]).to_byte_array()
			)
			flipper_meshes[i * 4 + j].z_index = flipper_draw_orders[i * 4 + j]
			flipper_meshes[i * 4 + j].z_index = 10
		#flipper_meshes[i * 4].mesh.surface_update_vertex_region(
		#	0,
		#	0,
		#	flipper_verts.slice(i * num_verts_one_flipper, i * num_verts_one_flipper + (flipper_resolution * 2)).to_byte_array()
		#)
#
		#flipper_meshes[i * 4].mesh.surface_update_attribute_region(
		#	0,
		#	0,
		#	flipper_depths.slice(i * num_verts_one_flipper, i * num_verts_one_flipper + (flipper_resolution * 2)).to_byte_array()
		#)
		#flipper_meshes[i * 4].z_index = flipper_draw_orders[i * 4]
		#
		#
		#flipper_meshes[i * 4 + 1].mesh.surface_update_vertex_region(
		#	0,
		#	0,
		#	flipper_verts.slice(i * num_verts_one_flipper + (flipper_resolution * 2), i * num_verts_one_flipper + 2 * (flipper_resolution * 2)).to_byte_array()
		#)
		#
		#flipper_meshes[i * 4 + 1].mesh.surface_update_attribute_region(
		#	0,
		#	0,
		#	flipper_depths.slice(i * num_verts_one_flipper + (flipper_resolution * 2), i * num_verts_one_flipper + 2 * (flipper_resolution * 2)).to_byte_array()
		#)
		#flipper_meshes[i * 4 + 1].z_index = flipper_draw_orders[i * 4 + 1]
		#flipper_meshes[i * 4 + 2].mesh.surface_update_vertex_region(
		#	0,
		#	0,
		#	flipper_verts.slice(i * num_verts_one_flipper, (i + 1) * num_verts_one_flipper).to_byte_array()
		#)
		#flipper_meshes[i * 4 + 2].mesh.surface_update_attribute_region(
		#	0,
		#	0,
		#	flipper_depths.slice(i * num_verts_one_flipper, (i + 1) * num_verts_one_flipper).to_byte_array()
		#)
		#flipper_meshes[i * 4 + 2].z_index = flipper_draw_orders[i * 4 + 2]
		#flipper_meshes[i * 4 + 3].mesh.surface_update_vertex_region(
		#	0,
		#	0,
		#	flipper_verts.slice(i * num_verts_one_flipper, (i + 1) * num_verts_one_flipper).to_byte_array()
		#)
		#flipper_meshes[i * 4 + 3].mesh.surface_update_attribute_region(
		#	0,
		#	0,
		#	flipper_depths.slice(i * num_verts_one_flipper, (i + 1) * num_verts_one_flipper).to_byte_array()
		#)
		#flipper_meshes[i * 4 + 3].z_index = flipper_draw_orders[i * 4 + 3]
		
		
			
			
