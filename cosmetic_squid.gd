extends MeshInstance2D

@onready var physics_handler = get_parent()
@onready var sim_manager = get_tree().get_first_node_in_group("simManager")

@export var body_resolution: int
@export_range(0.0, 1, 0.01, "or_greater", "or_less") var head_cutoff: float

@export var tentacle_resolution: int

@export var mantle_color: Color
@export var body_color: Color
@export var mantle_noise_color : Color
@export var mantle_secondary_color: Color
@export var mantle_dot_color: Color
@export var fin_color: Color
@export var tentacle_tip_color: Color
@export var min_mantle_alpha: float
@export var mantle_perlin_noise_scale: float
@export var mantle_blur_strength: float
@export var tentacle_color_noise_scale: float

@export var crown_shape: Curve
@export var max_crown_height: float
@export var crown_resolution: int

@export var fin_uv_alpha_curve: Curve

@export var body_in_mantle_shape: Curve
@export_range(0.0, 1, 0.01, "or_greater", "or_less") var body_in_mantle_start: float

@export_range(0.0, 1, 0.01, "or_greater", "or_less") var fin_start: float
@export_range(0.0, 1, 0.01, "or_greater", "or_less") var fin_end: float
@export var fin_amplitude: float
@export var fin_frequency: float
@export var fin_response_curve: Curve
@export var fin_total_offset_time: float
@export var fin_lowest_point: float

var body_verts := PackedVector2Array()
var body_indices := PackedInt32Array()
var body_colors := PackedColorArray()
var body_uvs := PackedVector2Array()

var mantle_verts := PackedVector2Array()
var mantle_indices := PackedInt32Array()
var mantle_colors := PackedColorArray()
var mantle_uvs := PackedVector2Array()

var tentacle_verts := PackedVector2Array()
var tentacle_indices := PackedInt32Array()
var tentacle_colors := PackedColorArray()
var tentacle_uvs := PackedVector2Array()

var fin_verts := PackedVector2Array()
var fin_indices := PackedInt32Array()
var fin_uvs := PackedVector2Array()

var tentacle_meshes = []
var mantle_mesh: MeshInstance2D
var fin_mesh: MeshInstance2D
var body_radius_curve: Curve
var body_node_max_radius: float
var tentacle_radius_curve: Curve
var tentacle_node_max_radius: float
var do_head: bool

var body_out_of_mantle_rad: float
var mantle_units_length: float
var body_units_length: float
var fin_start_time: float

var backbuffer: BackBufferCopy

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	await physics_handler.ready
	body_radius_curve = physics_handler.body_radius_curve
	body_node_max_radius = physics_handler.body_node_radius
	tentacle_node_max_radius = physics_handler.tentacle_ball_radius
	tentacle_radius_curve = physics_handler.tentacle_radius_curve
	fin_start_time = Time.get_ticks_msec() / 1000.0
	initialize_body_mesh()
	pass # Replace with function body.


func _process(delta: float) -> void:
	pass
	
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	update_body_mesh_verts()
	pass
	
func run_crown_calculations(init_pass: bool):
	if do_head:
		var head_index = int(head_cutoff * (body_resolution - 1))
		if init_pass:
			mantle_verts.resize(mantle_verts.size() + crown_resolution + 3)
			mantle_colors.resize(mantle_colors.size() + crown_resolution + 3)
			mantle_uvs.resize(mantle_uvs.size() + crown_resolution + 3)
		var head_vert_left = head_index * 2
		var head_vert_right = head_index * 2 + 1
		var init_index = mantle_verts.size() - (crown_resolution + 3)
		mantle_verts[init_index] = mantle_verts[head_vert_right]
		mantle_verts[init_index + 2] = mantle_verts[head_vert_left]
		mantle_verts[init_index + 1] = (mantle_verts[init_index] + mantle_verts[init_index + 2]) / 2
		mantle_colors[init_index + 0] = mantle_color
		mantle_colors[init_index + 1] = mantle_color
		mantle_colors[init_index + 2] = mantle_color
		mantle_uvs[init_index + 0] = mantle_uvs[head_vert_right]
		mantle_uvs[init_index + 1] = (mantle_uvs[head_vert_left] + mantle_uvs[head_vert_right]) / 2.0
		mantle_uvs[init_index + 2] = mantle_uvs[head_vert_left]
		var tangent = (mantle_verts[init_index + 2] - mantle_verts[init_index]).normalized()
		var normal = Vector2(tangent.y, -tangent.x)
		for i in range(crown_resolution):
			var interp = float(i + 1) / float(crown_resolution + 1)
			var h = crown_shape.sample(interp) * max_crown_height
			var p = mantle_verts[init_index] + interp * (mantle_verts[init_index + 2] - mantle_verts[init_index]) + h * normal
			mantle_verts[init_index + i + 3] = p
			mantle_uvs[init_index + i + 3] = mantle_uvs[init_index] + interp * (mantle_uvs[init_index + 2] - mantle_uvs[init_index])
			var h_total = mantle_units_length - max_crown_height + h
			mantle_uvs[init_index + i + 3] = Vector2(mantle_uvs[init_index + i + 3].x, float(h_total)/mantle_units_length)
			mantle_colors[init_index + i + 3] = mantle_color
		
		if init_pass:
			var indices = Geometry2D.triangulate_delaunay(mantle_verts.slice(init_index, mantle_verts.size()))
			var init_size = mantle_indices.size()
			mantle_indices.resize(mantle_indices.size() + indices.size())
			for i in range(indices.size()):
				mantle_indices[init_size + i] = indices[i] + init_index
	
func run_body_mesh_calculations(init_pass: bool):
	var physics_nodes = physics_handler.bodyNodeIndices
	if physics_nodes.size() < 2:
		return
	
	var head_index = int(head_cutoff * (body_resolution - 1))
	var body_start_ind = int(body_in_mantle_start * head_index)
	body_out_of_mantle_rad = body_node_max_radius * body_radius_curve.sample(float(head_index) / float(body_resolution - 1))
	mantle_units_length = max_crown_height + physics_handler.body_node_dist * (float(head_index) / (body_resolution - 1)) * (physics_nodes.size() - 1)
	body_units_length = physics_handler.total_length_units - mantle_units_length + max_crown_height
	if init_pass:
		if head_index > 0 and head_index < body_resolution - 1:
			do_head = true
			body_verts.resize((body_resolution - body_start_ind) * 2) # extra set of vertices to cut off color regions
			body_colors.resize((body_resolution - body_start_ind) * 2)
			body_indices.resize((body_resolution - body_start_ind - 1) * 6)
			body_uvs.resize((body_resolution - body_start_ind) * 2)
			mantle_verts.resize((head_index + 1) * 2)
			mantle_colors.resize((head_index + 1) * 2)
			mantle_indices.resize((head_index) * 6)
			mantle_uvs.resize((head_index + 1) * 2)
		else:
			do_head = false
			body_verts.resize(body_resolution * 2)
			body_colors.resize(body_resolution * 2)
			body_indices.resize((body_resolution - 1) * 6)
	for i in range(body_resolution):
		# corresponding index in the physics nodes
		var physics_ind: float = (float(i) / (body_resolution - 1)) * (physics_nodes.size() - 1)
		
		var p : Vector2
		var tangent: Vector2
		if int(physics_ind) == physics_nodes.size() - 1: # ending node
			p = sim_manager.get_position_2d(physics_nodes[physics_nodes.size() - 1])
			tangent = p - sim_manager.get_position_2d(physics_nodes[physics_nodes.size() - 2])
		elif i == 0: # starting node
			p = sim_manager.get_position_2d(physics_nodes[0]) 
			tangent = sim_manager.get_position_2d(physics_nodes[1]) - p
		else:
			var prev = int(physics_ind)
			var next = prev + 1
			var interp = float(physics_ind - prev)
			var prev_p = sim_manager.get_position_2d(physics_nodes[prev])
			var next_p = sim_manager.get_position_2d(physics_nodes[next])
			p = prev_p + interp * (next_p - prev_p)
			tangent = next_p - prev_p
		tangent = tangent.normalized()
		var normal = Vector2(-tangent.y, tangent.x)
		var rad = body_node_max_radius * body_radius_curve.sample(float(i) / float(body_resolution - 1))
		if i >= body_start_ind:
			var body_rad: float
			if i >= head_index:
				body_rad = rad
			else:
				body_rad = body_out_of_mantle_rad * body_in_mantle_shape.sample(float(i - body_start_ind) / float(head_index - body_start_ind))
			var left = p + body_rad * normal
			var right = p - body_rad * normal
			
			var current_left = (i - body_start_ind) * 2
			var current_right = (i - body_start_ind) * 2 + 1
			body_verts[current_left] = to_local(left)
			body_verts[current_right] = to_local(right)
			body_colors[current_left] = body_color
			body_colors[current_right] = body_color
			if i >= head_index and init_pass:
				body_uvs[current_left] = Vector2((-body_rad / body_units_length) + 0.5, (body_verts[(head_index - body_start_ind) * 2] - body_verts[current_left]).x / body_units_length)
				body_uvs[current_right] = Vector2((body_rad / body_units_length) + 0.5, (body_verts[(head_index - body_start_ind) * 2] - body_verts[current_right]).x / body_units_length)
			if init_pass and (i - body_start_ind) > 0:
				var start_ind = 6 * (i - body_start_ind - 1)
				body_indices[start_ind] = current_left
				body_indices[start_ind + 1] = (current_left - 2)
				body_indices[start_ind + 2] = (current_right - 2)
				
				body_indices[start_ind + 3] = (current_left)
				body_indices[start_ind + 4] = (current_right - 2)
				body_indices[start_ind + 5] = (current_right)
		if i <= head_index:
			var left = p + rad * normal
			var right = p - rad * normal
			var current_left = i * 2
			var current_right = i * 2 + 1
			mantle_verts[current_left] = to_local(left)
			mantle_verts[current_right] = to_local(right)
			mantle_colors[current_left] = mantle_color
			mantle_colors[current_right] = mantle_color
			var distUV = rad / float(mantle_units_length)
			mantle_uvs[current_left] = Vector2(0.5 - distUV, float(i) / head_index)
			mantle_uvs[current_right] = Vector2(0.5 + distUV, float(i) / head_index)
			if init_pass and i > 0:
				mantle_indices[6 * (i - 1)] = (current_left)
				mantle_indices[6 * (i - 1) + 1] = (current_left - 2)
				mantle_indices[6 * (i - 1) + 2] = (current_right - 2)
				
				mantle_indices[6 * (i - 1) + 3] = (current_left)
				mantle_indices[6 * (i - 1) + 4] = (current_right - 2)
				mantle_indices[6 * (i - 1) + 5] = (current_right)
				
func run_fin_mesh_calculations(init_pass: bool):
	var physics_nodes = physics_handler.bodyNodeIndices
	if physics_nodes.size() < 2:
		return
	
	var start_ind = int(fin_start * (body_resolution - 1))
	var end_ind = int(fin_end * (body_resolution - 1))
	var length = (end_ind - start_ind) + 1
	var t = (Time.get_ticks_msec() / 1000.0) - fin_start_time
	if init_pass:
		fin_verts.resize(2 * 2 * (length))
		fin_indices.resize(2 * (length - 1) * 6)
		fin_uvs.resize(2 * 2 * length)
	
	for i in range(start_ind, end_ind + 1):
		# corresponding index in the physics nodes
		var physics_ind: float = (float(i) / (body_resolution - 1)) * (physics_nodes.size() - 1)
		
		var p : Vector2
		var tangent: Vector2
		if int(physics_ind) == physics_nodes.size() - 1: # ending node
			p = sim_manager.get_position_2d(physics_nodes[physics_nodes.size() - 1])
			tangent = p - sim_manager.get_position_2d(physics_nodes[physics_nodes.size() - 2])
		elif i == 0: # starting node
			p = sim_manager.get_position_2d(physics_nodes[0])
			tangent = sim_manager.get_position_2d(physics_nodes[1]) - p
		else:
			var prev = int(physics_ind)
			var next = prev + 1
			var interp = float(physics_ind - prev)
			var prev_p = sim_manager.get_position_2d(physics_nodes[prev])
			var next_p = sim_manager.get_position_2d(physics_nodes[next])
			p = prev_p + interp * (next_p - prev_p)
			tangent = next_p - prev_p
		tangent = tangent.normalized()
		var normal = Vector2(-tangent.y, tangent.x)
		var rad = body_node_max_radius * body_radius_curve.sample(float(i) / float(body_resolution - 1))
		var left = p + rad * normal
		var right = p - rad * normal
		var j = i - start_ind
		var current_left = (j) * 2
		var current_right = (j) * 2 + 1
		var current_left_2 = current_left + 2 * length
		var current_right_2 = current_right + 2 * length
		var s = fin_lowest_point + fin_amplitude * ((sin(fin_frequency * t + j * (fin_total_offset_time / length)) + 1) / 2.0)
		var h = fin_response_curve.sample((j / float(length - 1))) * s
		fin_verts[current_right] = to_local(left)
		fin_verts[current_left] = to_local(left + normal * h)
		fin_verts[current_left_2] = to_local(right)
		fin_verts[current_right_2] = to_local(right - normal * h)
		fin_uvs[current_right] = Vector2(0.0, (j / float(length - 1)))
		fin_uvs[current_left] = Vector2(1.0, (j / float(length - 1)))
		fin_uvs[current_left_2] = Vector2(0.0, (j / float(length - 1)))
		fin_uvs[current_right_2] = Vector2(1.0, (j / float(length - 1)))
		
		if init_pass and j > 0:
			var start_ind_other = (length - 1) * 6
			fin_indices[6 * (j - 1)] = (current_left)
			fin_indices[6 * (j - 1) + 1] = (current_left - 2)
			fin_indices[6 * (j - 1) + 2] = (current_right - 2)
			
			fin_indices[6 * (j - 1) + 3] = (current_left)
			fin_indices[6 * (j - 1) + 4] = (current_right - 2)
			fin_indices[6 * (j - 1) + 5] = (current_right)
			
			fin_indices[6 * (j - 1) + start_ind_other] = (current_left_2)
			fin_indices[6 * (j - 1) + 1 + start_ind_other] = (current_left_2 - 2)
			fin_indices[6 * (j - 1) + 2 + start_ind_other] = (current_right_2 - 2)
			
			fin_indices[6 * (j - 1) + 3 + start_ind_other] = (current_left_2)
			fin_indices[6 * (j - 1) + 4 + start_ind_other] = (current_right_2 - 2)
			fin_indices[6 * (j - 1) + 5 + start_ind_other] = (current_right_2)
			
			
		
			
func run_tentacle_mesh_calculations(init_pass: bool):
	var physics_nodes = physics_handler.tentacleIndices
	var num_tentacles = physics_nodes.size()
	for i in range(num_tentacles):
		if physics_nodes[i].size() < 2:
			return
		else:
			if init_pass:
				var mesh_t = MeshInstance2D.new()
				add_child(mesh_t)
				mesh_t.position = Vector2(0, 0)
				tentacle_meshes.append(mesh_t)
			
	var numVerts = 2 * physics_handler.num_tentacles * (tentacle_resolution)
	var numIndices =  (physics_handler.num_tentacles * (tentacle_resolution - 1) * 6)
	tentacle_verts.resize(numVerts)
	tentacle_indices.resize(numIndices)
	tentacle_colors.resize(numVerts)
	tentacle_uvs.resize(numVerts)
	
	for i in range(physics_nodes.size()):
		for j in range(0, tentacle_resolution):
			var physics_ind: float = (float(j) / (tentacle_resolution - 1)) * (physics_nodes[i].size() - 1)
			var p: Vector2
			var tangent: Vector2
			if int(physics_ind) == physics_nodes[i].size() - 1: # ending node
				p = sim_manager.get_position_2d(physics_nodes[i][physics_nodes[i].size() - 1])
				tangent = p - sim_manager.get_position_2d(physics_nodes[i][physics_nodes[i].size() - 2])
			elif j == 0: # starting node
				p = sim_manager.get_position_2d(physics_nodes[i][0])
				tangent = sim_manager.get_position_2d(physics_nodes[i][1]) - p
			else:
				var prev = int(physics_ind)
				var next = prev + 1
				var interp = float(physics_ind - prev)
				var prev_p = sim_manager.get_position_2d(physics_nodes[i][prev])
				var next_p = sim_manager.get_position_2d(physics_nodes[i][next])
				p = prev_p + interp * (next_p - prev_p)
				tangent = next_p - prev_p
			tangent = tangent.normalized()
			var normal = Vector2(-tangent.y, tangent.x)
			var rad = tentacle_node_max_radius * tentacle_radius_curve.sample(float(j) / float(tentacle_resolution - 1))
			var left = p + rad * normal
			var right = p - rad * normal
			var current_left = j * 2 + (2 * i * tentacle_resolution)
			var current_right = j * 2 + 1 + (2 * i * tentacle_resolution)
			tentacle_verts[current_left] = to_local(left)
			tentacle_verts[current_right] = to_local(right)
			
			if init_pass:
				tentacle_colors[current_left] = body_color
				tentacle_colors[current_right] = body_color
				var head_index = int(head_cutoff * (body_resolution - 1))
				var body_start_ind = int(body_in_mantle_start * head_index)
				var midpoint = (body_verts[(head_index - body_start_ind) * 2] + body_verts[(head_index - body_start_ind) * 2 + 1]) / 2
				tentacle_uvs[current_left] = Vector2(((tentacle_verts[current_left] - midpoint).y / body_units_length) + 0.5, (body_verts[(head_index - body_start_ind) * 2] - tentacle_verts[current_left]).x / body_units_length)
				tentacle_uvs[current_right] = Vector2(((tentacle_verts[current_right] - midpoint).y / body_units_length) + 0.5, (body_verts[(head_index - body_start_ind) * 2] - tentacle_verts[current_right]).x / body_units_length)
			
				if j > 0:
					# two triangles
					var start_ind = i * (tentacle_resolution - 1) * 6
					tentacle_indices[start_ind + 6 * (j - 1)] = (current_left) - (2 * i * tentacle_resolution)
					tentacle_indices[start_ind + 6 * (j - 1) + 1] = (current_left - 2) - (2 * i * tentacle_resolution)
					tentacle_indices[start_ind + 6 * (j - 1) + 2] = (current_right - 2) - (2 * i * tentacle_resolution)
					
					tentacle_indices[start_ind + 6 * (j - 1) + 3] = (current_left) - (2 * i * tentacle_resolution)
					tentacle_indices[start_ind + 6 * (j - 1) + 4] = (current_right - 2) - (2 * i * tentacle_resolution)
					tentacle_indices[start_ind + 6 * (j - 1) + 5] = (current_right) - (2 * i * tentacle_resolution)
			
func initialize_body_mesh():
	run_body_mesh_calculations(true)
	
	var body_arrays := []
	body_arrays.resize(Mesh.ARRAY_MAX)
	body_arrays[Mesh.ARRAY_VERTEX] = body_verts
	body_arrays[Mesh.ARRAY_INDEX] = body_indices
	body_arrays[Mesh.ARRAY_COLOR] = body_colors
	body_arrays[Mesh.ARRAY_TEX_UV] = body_uvs
	
	var body_arr_mesh := ArrayMesh.new()
	body_arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body_arrays)
	
	run_crown_calculations(true)
	var mantle_arrays := []
	mantle_arrays.resize(Mesh.ARRAY_MAX)
	mantle_arrays[Mesh.ARRAY_VERTEX] = mantle_verts
	mantle_arrays[Mesh.ARRAY_INDEX] = mantle_indices
	mantle_arrays[Mesh.ARRAY_TEX_UV] = mantle_uvs
	var mantle_arr_mesh := ArrayMesh.new()
	mantle_arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mantle_arrays)
	
	var mantle_material = ShaderMaterial.new()
	mantle_material.shader = load("res://shaders/mantle_shader.gdshader")
	mantle_material.set_shader_parameter("mantle_color", mantle_color)
	
	var body_material = ShaderMaterial.new()
	body_material.shader = load("res://shaders/squid_body_shader.gdshader")
	
	body_material.set_shader_parameter("body_color", body_color)
	body_material.set_shader_parameter("tentacle_fade_color", tentacle_tip_color)
	body_material.set_shader_parameter("tentacle_color_noise_scale", tentacle_color_noise_scale)
	

	var head_index = int(head_cutoff * (body_resolution - 1))
	var max_sample = float(head_index) / (body_resolution - 1)
	var curve_points := PackedVector2Array()
	# if change here have to change in shader as well
	var num_points = 32
	curve_points.resize(num_points)
	for i in range(num_points):
		var sample_point = max_sample * (float(i) / (num_points - 1))
		curve_points[i] = Vector2(float(i) / (num_points - 1), body_radius_curve.sample(sample_point))
	mantle_material.set_shader_parameter("mantle_radius_curve_points", curve_points)
	mantle_material.set_shader_parameter("min_mantle_alpha", min_mantle_alpha)
	mantle_material.set_shader_parameter("perlin_noise_scale", mantle_perlin_noise_scale)
	mantle_material.set_shader_parameter("brown_noise_color", mantle_noise_color)
	mantle_material.set_shader_parameter("blur_amount", mantle_blur_strength)
	mantle_material.set_shader_parameter("input_max_rad_x", body_node_max_radius / mantle_units_length)
	mantle_material.set_shader_parameter("mantle_secondary_color", mantle_secondary_color)
	mantle_material.set_shader_parameter("dot_color", mantle_dot_color)
	mantle_material.set_shader_parameter("noise_seed", physics_handler.creature_phase)
	
	# TODO: can we improve this.. i think this is snapping too many flicks
	backbuffer = BackBufferCopy.new()
	backbuffer.name = "BackBufferCopy"
	backbuffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	#backbuffer.rect = Rect2(-1000, -1000, 1000, 1000)
	#backbuffer.rect = Rect2(-(physics_handler.total_length_units + 30) / 2, -(physics_handler.total_length_units + 30) / 2, (physics_handler.total_length_units + 30) / 2, (physics_handler.total_length_units + 30) / 2)
	
	add_child(backbuffer)
	backbuffer.z_index = 50
	backbuffer.z_as_relative = false
	mantle_mesh = MeshInstance2D.new()
	mantle_mesh.z_index = 100
	mantle_mesh.z_as_relative = false
	add_child(mantle_mesh)
	mantle_mesh.position = Vector2(0, 0)

	mesh = body_arr_mesh
	z_index = 0
	z_as_relative = false
	material = body_material
	mantle_mesh.mesh = mantle_arr_mesh
	mantle_mesh.material = mantle_material
	
	run_fin_mesh_calculations(true)
	
	var fin_arrays := []
	fin_arrays.resize(Mesh.ARRAY_MAX)
	fin_arrays[Mesh.ARRAY_VERTEX] = fin_verts
	fin_arrays[Mesh.ARRAY_INDEX] = fin_indices
	fin_arrays[Mesh.ARRAY_TEX_UV] = fin_uvs
	var fin_arr_mesh := ArrayMesh.new()
	fin_arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fin_arrays)
	
	fin_mesh = MeshInstance2D.new()
	add_child(fin_mesh)
	fin_mesh.position = Vector2(0, 0)
	fin_mesh.mesh = fin_arr_mesh
	
	var fin_material = ShaderMaterial.new()
	fin_material.shader = load("res://shaders/squid_fin_shader.gdshader")
	
	var uv_alpha_points := PackedVector2Array()
	# if change here have to change in shader as well
	var num_alpha_points = 32
	uv_alpha_points.resize(num_alpha_points)
	curve_points.resize(num_points)
	for i in range(num_points):
		var sample_point = (float(i) / (num_alpha_points - 1))
		uv_alpha_points[i] = Vector2(float(i) / (num_alpha_points - 1), fin_uv_alpha_curve.sample(sample_point))
	fin_material.set_shader_parameter("alpha_uv_curve", uv_alpha_points)
	fin_material.set_shader_parameter("fin_color", fin_color)
	fin_mesh.material = fin_material
	
	run_tentacle_mesh_calculations(true)
	
	for i in range(physics_handler.num_tentacles):
		var arrays_tent := []
		arrays_tent.resize(Mesh.ARRAY_MAX)
		arrays_tent[Mesh.ARRAY_VERTEX] = tentacle_verts.slice(2 * i * tentacle_resolution, (2 * (i + 1) * tentacle_resolution))
		arrays_tent[Mesh.ARRAY_INDEX] = tentacle_indices.slice(i * (tentacle_resolution - 1) * 6, (i + 1) * (tentacle_resolution - 1) * 6)
		arrays_tent[Mesh.ARRAY_COLOR] = tentacle_colors.slice(2 * i * tentacle_resolution, (2 * (i + 1) * tentacle_resolution))
		arrays_tent[Mesh.ARRAY_TEX_UV] = tentacle_uvs.slice(2 * i * tentacle_resolution, (2 * (i + 1) * tentacle_resolution))
		var tent_arr_mesh := ArrayMesh.new()
		tent_arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays_tent)
		tentacle_meshes[i].mesh = tent_arr_mesh
		tentacle_meshes[i].material = body_material
	
func update_body_mesh_verts():
	run_body_mesh_calculations(false)
	mesh.surface_update_vertex_region(
		0,
		0,
		body_verts.to_byte_array()
	)
	
	run_crown_calculations(false)
	mantle_mesh.mesh.surface_update_vertex_region(
		0,
		0,
		mantle_verts.to_byte_array()
	)
	
	run_fin_mesh_calculations(false)
	fin_mesh.mesh.surface_update_vertex_region(
		0,
		0,
		fin_verts.to_byte_array()
	)
	
	run_tentacle_mesh_calculations(false)
	
	#backbuffer.position = (physics_handler.midpoint)
	#print("MID:")
	#print(physics_handler.midpoint)
	#print("BUFF:")
	#print(backbuffer.position)
	#print(to_global(backbuffer.position))
	
	for i in range(physics_handler.num_tentacles):
		tentacle_meshes[i].mesh.surface_update_vertex_region(
			0,
			0,
			tentacle_verts.slice(2 * i * tentacle_resolution, (2 * (i + 1) * tentacle_resolution)).to_byte_array()
		)
			
	
