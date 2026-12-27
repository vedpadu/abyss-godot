extends MeshInstance2D

@onready var physics_handler = get_parent()
@onready var sim_manager = get_tree().get_first_node_in_group("simManager")
@export var flipper_resolution : int
@export var flipper_height_curve : Curve
@export var flipper_max_height : float
@export var flipper_shape_top : Curve
@export var flipper_shape_bottom : Curve
@export var flipper_center_offset : Curve
@export var flipper_top_color : Color
@export var flipper_bottom_color : Color
@export var flipper_left_color : Color
@export var flipper_right_color : Color
var flipper_meshes = []
var flipper_draw_orders := PackedInt32Array()


var flipper_verts := PackedVector2Array()
var flipper_indices := PackedInt32Array()
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	await physics_handler.ready
	initialize_flipper_mesh()
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _physics_process(delta: float) -> void:
	update_flipper_mesh()
	
func run_flipper_calculations(init_pass: bool):
	# in one flipper surface, there are flipper_resolution * 2 vertices
	# in the middle band, there are flipper_resolution * 4 vertices
	var num_flippers = physics_handler.flipper_targets.size()
	var num_verts_one_flipper = 2 * (flipper_resolution * 2)
	var num_inds_one_flipper = 2 * ((flipper_resolution - 1) * 6) + 2 * ((flipper_resolution - 1) * 6) + 6
	if init_pass:
		flipper_verts.resize(num_flippers * num_verts_one_flipper)
		flipper_indices.resize(num_flippers * num_inds_one_flipper)
		flipper_draw_orders.resize(num_flippers * 4)
	var flipper_dists = [physics_handler.flipper_dist_1, physics_handler.flipper_dist_2]
	for i in range(physics_handler.flipper_targets.size()):
		#if i > 0 and i < 3:
		#	continue
		var ex_screen = (sim_manager.positions[physics_handler.flipper_target_parents[i * 2 + 1]] - sim_manager.positions[physics_handler.flipper_target_parents[i * 2]]).normalized()
		# Convert the basis to mathematical coordinates
		var ex = Vector2(ex_screen.x, -ex_screen.y)
		var ey = Vector2(-ex.y, ex.x)
		var ex_3d = Vector3(ex_screen.x, -ex_screen.y, 0)
		var ey_3d = Vector3(-ex_3d.y, ex_3d.x, 0)
		var ez_3d = Vector3(0, 0, 1)
		var ind = flipper_dists[i / 2] * (physics_handler.num_body_nodes - 1)
		var ind_parent = int(ind)
		
		var alpha = physics_handler.body_rolls[ind_parent]
		
		#if i % 2 == 1:
		#	ez_3d = Vector3(0, 0, -1)
			#alpha = alpha + physics_handler.flipper_attachment_0_angle[i] - physics_handler.flipper_attachment_0_angle[i - 1]
			#alpha = -alpha
		var u_3d = cos(alpha) * ey_3d + sin(alpha) * ez_3d
		var v_3d = -sin(alpha) * ey_3d + cos(alpha) * ez_3d
		if i % 2 == 1:
			v_3d = -v_3d
		var pos_2d_raw = sim_manager.positions[physics_handler.flipper_particles[i * 2 + 1]] - sim_manager.positions[physics_handler.flipper_particles[i * 2]]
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
		if i % 2 == 1:
			#reference_up = -u_3d
			roll = -roll
		var right = forward.cross(reference_up).normalized()
		var up = right.cross(forward).normalized()
		
		if right.length_squared() < 1e-6:
			right = Vector3.RIGHT
		else:
			right = right.normalized()
		#var up = right.cross(forward).normalized()


		var right_local = n0.cross(Vector3.UP).normalized()
		var up_local = right_local.cross(n0).normalized()
		#var roll_dir = cos(roll) * up + sin(roll) * right
		var roll_dir = cos(physics_handler.flipper_rolls[i]) * up_local + sin(physics_handler.flipper_rolls[i]) * right_local
		var other_dir = roll_dir.cross(n0)
		
		#if i % 2 == 1:
		#	roll = -roll
		var roll_dir_world =  cos(roll) * up + sin(roll) * right
		
		var other_dir_world = roll_dir_world.cross(forward)
		#if i == 3:
		#	print("roll: ", physics_handler.flipper_rolls[i])
		#	print("Roll Dir: ", roll_dir_world)
		#	print("Other Dir: ", other_dir_world)
		#print("i: ", i)
		#print("ROLL DIR: ", roll_dir_world.dot(Vector3(0, 0, 1)))
		var draw_order_offset = 0
		if flipper_z > 0:
			draw_order_offset = 4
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
			var left_pt_top = p * sample_pt + roll_dir * h + other_dir * (o + -flipper_shape_bottom.sample(sample_pt) * physics_handler.flipper_outer_radius)
			var right_pt_top = p * sample_pt + roll_dir * h + other_dir * (o + flipper_shape_top.sample(sample_pt) * physics_handler.flipper_outer_radius)
			var left_pt_bot = p * sample_pt + roll_dir * -h + other_dir * (o + -flipper_shape_bottom.sample(sample_pt) * physics_handler.flipper_outer_radius)
			var right_pt_bot = p * sample_pt + roll_dir * -h + other_dir * (o + flipper_shape_top.sample(sample_pt) * physics_handler.flipper_outer_radius)
			
			left_pt_top = ex_3d * left_pt_top.x + u_3d * left_pt_top.y + v_3d * left_pt_top.z
			right_pt_top = ex_3d * right_pt_top.x + u_3d * right_pt_top.y + v_3d * right_pt_top.z
			left_pt_bot = ex_3d * left_pt_bot.x + u_3d * left_pt_bot.y + v_3d * left_pt_bot.z
			right_pt_bot = ex_3d * right_pt_bot.x + u_3d * right_pt_bot.y + v_3d * right_pt_bot.z
			var currentLeft = i * num_verts_one_flipper + j * 2
			var currentRight = i * num_verts_one_flipper + j * 2 + 1
			flipper_verts[currentLeft] = Vector2(left_pt_top.x, -left_pt_top.y) + sim_manager.positions[physics_handler.flipper_particles[i * 2]] - global_position
			flipper_verts[currentRight] = Vector2(right_pt_top.x, -right_pt_top.y) + sim_manager.positions[physics_handler.flipper_particles[i * 2]] - global_position
			flipper_verts[currentLeft + flipper_resolution * 2] = Vector2(left_pt_bot.x, -left_pt_bot.y) + sim_manager.positions[physics_handler.flipper_particles[i * 2]] - global_position
			flipper_verts[currentRight + flipper_resolution * 2] = Vector2(right_pt_bot.x, -right_pt_bot.y) + sim_manager.positions[physics_handler.flipper_particles[i * 2]] - global_position
			
			#flipper_verts[currentLeft] = ex_screen * left_pt_top.x + Vector2(-ex_screen.y, ex_screen.x) * -left_pt_top.y + sim_manager.positions[physics_handler.flipper_particles[i * 2]] - global_position
			#flipper_verts[currentRight] = ex_screen * right_pt_top.x + Vector2(-ex_screen.y, ex_screen.x) * -right_pt_top.y + sim_manager.positions[physics_handler.flipper_particles[i * 2]] - global_position
			#flipper_verts[currentLeft + flipper_resolution * 2] = ex_screen * left_pt_bot.x + Vector2(-ex_screen.y, ex_screen.x) * -left_pt_bot.y + sim_manager.positions[physics_handler.flipper_particles[i * 2]] - global_position
			#flipper_verts[currentRight + flipper_resolution * 2] = ex_screen * right_pt_bot.x + Vector2(-ex_screen.y, ex_screen.x) * -right_pt_bot.y + sim_manager.positions[physics_handler.flipper_particles[i * 2]] - global_position
			
			
			if init_pass and j > 0:
				var start_top_tris = i * num_inds_one_flipper + (j - 1) * 6
				var start_bot_tris = i * num_inds_one_flipper + ((flipper_resolution - 1) * 6) + (j - 1) * 6
				var start_left_band = i * num_inds_one_flipper + 2 * ((flipper_resolution - 1) * 6) + (j - 1) * 6
				var start_right_band = i * num_inds_one_flipper + 3 * ((flipper_resolution - 1) * 6) + (j - 1) * 6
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
			flipper_indices[i * num_inds_one_flipper + 4 * ((flipper_resolution - 1) * 6)] = (flipper_resolution - 1) * 2
			flipper_indices[i * num_inds_one_flipper + 4 * ((flipper_resolution - 1) * 6) + 1] = (flipper_resolution - 1) * 2 + 1
			flipper_indices[i * num_inds_one_flipper + 4 * ((flipper_resolution - 1) * 6) + 2] = (flipper_resolution - 1) * 2 + 1 + flipper_resolution * 2
			
			flipper_indices[i * num_inds_one_flipper + 4 * ((flipper_resolution - 1) * 6) + 3] = (flipper_resolution - 1) * 2
			flipper_indices[i * num_inds_one_flipper + 4 * ((flipper_resolution - 1) * 6) + 4] = (flipper_resolution - 1) * 2 + 1 + flipper_resolution * 2
			flipper_indices[i * num_inds_one_flipper + 4 * ((flipper_resolution - 1) * 6) + 5] = (flipper_resolution - 1) * 2 + flipper_resolution * 2
	
func initialize_flipper_mesh():
	run_flipper_calculations(true)
	
	var num_flippers = physics_handler.flipper_targets.size()
	var num_verts_one_flipper = 2 * (flipper_resolution * 2)
	var num_inds_one_flipper = 2 * ((flipper_resolution - 1) * 6) + 2 * ((flipper_resolution - 1) * 6) + 6
	for i in range(num_flippers):
		for j in range(4):
			var mesh_t = MeshInstance2D.new()
			add_child(mesh_t)
			mesh_t.position = Vector2(0, 0)
			flipper_meshes.append(mesh_t)
		var arrays_flip_top := []
		arrays_flip_top.resize(Mesh.ARRAY_MAX)
		arrays_flip_top[Mesh.ARRAY_VERTEX] = flipper_verts.slice(i * num_verts_one_flipper, i * num_verts_one_flipper + (flipper_resolution * 2))
		arrays_flip_top[Mesh.ARRAY_INDEX] = flipper_indices.slice(i * num_inds_one_flipper, i * num_inds_one_flipper + ((flipper_resolution - 1) * 6))
		
		var arrays_flip_bot := []
		arrays_flip_bot.resize(Mesh.ARRAY_MAX)
		arrays_flip_bot[Mesh.ARRAY_VERTEX] = flipper_verts.slice(i * num_verts_one_flipper + (flipper_resolution * 2), i * num_verts_one_flipper + 2 * (flipper_resolution * 2))
		arrays_flip_bot[Mesh.ARRAY_INDEX] = flipper_indices.slice(i * num_inds_one_flipper + ((flipper_resolution - 1) * 6), i * num_inds_one_flipper + 2 * ((flipper_resolution - 1) * 6))
		
		var arrays_flip_left := []
		arrays_flip_left.resize(Mesh.ARRAY_MAX)
		arrays_flip_left[Mesh.ARRAY_VERTEX] = flipper_verts.slice(i * num_verts_one_flipper, (i + 1) * num_verts_one_flipper)
		arrays_flip_left[Mesh.ARRAY_INDEX] = flipper_indices.slice(i * num_inds_one_flipper + 2 * ((flipper_resolution - 1) * 6), i * num_inds_one_flipper + 3 * ((flipper_resolution - 1) * 6))
		
		var arrays_flip_right := []
		arrays_flip_right.resize(Mesh.ARRAY_MAX)
		arrays_flip_right[Mesh.ARRAY_VERTEX] = flipper_verts.slice(i * num_verts_one_flipper, (i + 1) * num_verts_one_flipper)
		arrays_flip_right[Mesh.ARRAY_INDEX] = flipper_indices.slice(i * num_inds_one_flipper + 3 * ((flipper_resolution - 1) * 6), (i + 1) * num_inds_one_flipper)
		
		#var arrays_flip_right := []
		#arrays_flip_right.resize(Mesh.ARRAY_MAX)
		#arrays_flip_right[Mesh.ARRAY_VERTEX] = flipper_verts
		#arrays_flip_right[Mesh.ARRAY_INDEX] = flipper_indices.slice(i * num_inds_one_flipper + 3 * ((flipper_resolution - 1) * 6), i * num_inds_one_flipper + 4 * ((flipper_resolution - 1) * 6) + 6)
		#
		var flip_top_material = ShaderMaterial.new()
		flip_top_material.shader = load("res://shaders/flipper_planes.gdshader")
		flip_top_material.set_shader_parameter("fin_color", flipper_top_color)
		var top_arr_mesh := ArrayMesh.new()
		top_arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays_flip_top)
		flipper_meshes[i * 4].mesh = top_arr_mesh
		flipper_meshes[i * 4].z_index = flipper_draw_orders[i * 4]
		flipper_meshes[i * 4].material = flip_top_material
		
		var flip_bot_material = ShaderMaterial.new()
		flip_bot_material.shader = load("res://shaders/flipper_planes.gdshader")
		flip_bot_material.set_shader_parameter("fin_color", flipper_bottom_color)
		var bot_arr_mesh := ArrayMesh.new()
		bot_arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays_flip_bot)
		flipper_meshes[i * 4 + 1].mesh = bot_arr_mesh
		flipper_meshes[i * 4 + 1].z_index = flipper_draw_orders[i * 4 + 1]
		flipper_meshes[i * 4 + 1].material = flip_bot_material
		
		var flip_left_material = ShaderMaterial.new()
		flip_left_material.shader = load("res://shaders/flipper_planes.gdshader")
		flip_left_material.set_shader_parameter("fin_color", flipper_left_color)
		var left_arr_mesh := ArrayMesh.new()
		left_arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays_flip_left)
		flipper_meshes[i * 4 + 2].mesh = left_arr_mesh
		flipper_meshes[i * 4 + 2].z_index = flipper_draw_orders[i * 4 + 2]
		flipper_meshes[i * 4 + 2].material = flip_left_material
		
		var flip_right_material = ShaderMaterial.new()
		flip_right_material.shader = load("res://shaders/flipper_planes.gdshader")
		flip_right_material.set_shader_parameter("fin_color", flipper_right_color)
		var right_arr_mesh := ArrayMesh.new()
		right_arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays_flip_right)
		flipper_meshes[i * 4 + 3].mesh = right_arr_mesh
		flipper_meshes[i * 4 + 3].z_index = flipper_draw_orders[i * 4 + 3]
		flipper_meshes[i * 4 + 3].material = flip_right_material
		
		print("ARR SIZE: ", right_arr_mesh.surface_get_array_len(0))

func update_flipper_mesh():
	run_flipper_calculations(false)
	var num_flippers = physics_handler.flipper_targets.size()
	var num_verts_one_flipper = 2 * (flipper_resolution * 2)
	var num_inds_one_flipper = 2 * ((flipper_resolution - 1) * 6) + 2 * ((flipper_resolution - 1) * 6) + 6
	for i in range(num_flippers):
		flipper_meshes[i * 4].mesh.surface_update_vertex_region(
			0,
			0,
			flipper_verts.slice(i * num_verts_one_flipper, i * num_verts_one_flipper + (flipper_resolution * 2)).to_byte_array()
		)
		flipper_meshes[i * 4].z_index = flipper_draw_orders[i * 4]
		flipper_meshes[i * 4 + 1].mesh.surface_update_vertex_region(
			0,
			0,
			flipper_verts.slice(i * num_verts_one_flipper + (flipper_resolution * 2), i * num_verts_one_flipper + 2 * (flipper_resolution * 2)).to_byte_array()
		)
		flipper_meshes[i * 4 + 1].z_index = flipper_draw_orders[i * 4 + 1]
		flipper_meshes[i * 4 + 2].mesh.surface_update_vertex_region(
			0,
			0,
			flipper_verts.slice(i * num_verts_one_flipper, (i + 1) * num_verts_one_flipper).to_byte_array()
		)
		flipper_meshes[i * 4 + 2].z_index = flipper_draw_orders[i * 4 + 2]
		flipper_meshes[i * 4 + 3].mesh.surface_update_vertex_region(
			0,
			0,
			flipper_verts.slice(i * num_verts_one_flipper, (i + 1) * num_verts_one_flipper).to_byte_array()
		)
		flipper_meshes[i * 4 + 3].z_index = flipper_draw_orders[i * 4 + 3]
		
		
			
			
