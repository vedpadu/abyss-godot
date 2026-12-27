extends Node2D

@onready var sim_manager = get_tree().get_first_node_in_group("simManager") 
@export var num_body_nodes: int
@export var body_node_radius: float
@export var body_node_mass: float
@export var body_node_dist: float
@export var drawColorDebug: Color
@export var drawColorCol: Color
@export var mouseDirForce: float
@export var bodyNodeCompliance: float
@export var body_node_damping: float
@export var self_collision: bool
@export var body_radius_curve: Curve
@export var body_angle_bound: float
@export_range(0.0, 0.1, 0.000001, "or_greater", "or_less") var body_angle_compliance: float = 0.0001




@export_range(0.0, 0.1, 0.000001, "or_greater", "or_less") var body_collision_compliance: float = 0.0001
@export var num_tentacles: int = 4
@export var tentacle_start_radius: float
@export var tentacle_start_offset: float
@export var tentacle_ball_radius: float
@export var tentacle_start_arc_deg: float
@export var tentacle_length: int
@export var tentacle_separation: float
@export var tentacle_node_mass: float
@export var tentacle_draw_color_debug: Color
@export var tentacle_longitudinal_force: float
@export var tentacle_lateral_force_amplitude: float
@export var tentacle_lateral_force_freq: float
@export var tentacle_lateral_force_point_offset: float

@export var tentacle_force_lerp_dir: float
@export var tentacle_damping: float

@export_range(0.0, 0.1, 0.000001, "or_greater", "or_less") var body_angle_constraint_compliance: float
@export var tentacle_angle_constraint_bounds: float

@export var tentacle_radius_curve: Curve
@export var tentacle_separation_curve:Curve
var bodyNodeIndices: Array[int] = []
var tentacleIndices = []
var currentTentacleDir = []
var tentaclePhases = []
var creatureId: int
var tentacle_start_time: float
var total_length_units: float
var midpoint : Vector2

var end_ind_tent: int
var end_ind_node: int
var creature_phase: float
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	tentacle_start_time = (Time.get_ticks_msec() / 1000.0)
	creatureId = sim_manager.registerCreature(self_collision)
	var end_pos = Vector2(INF, 0)
	for i in range(num_body_nodes):
		var pos = position + Vector2(-i * body_node_dist, 0)
		var compliance = body_collision_compliance
		var radius = body_node_radius * body_radius_curve.sample(i / float(num_body_nodes - 1))
		bodyNodeIndices.append(sim_manager.addParticle(pos, body_node_mass, radius, body_node_damping, compliance, creatureId))
		if (i > 0):
			sim_manager.addDistanceConstraint(bodyNodeIndices[bodyNodeIndices.size() - 1], bodyNodeIndices[bodyNodeIndices.size() - 2], body_node_dist, bodyNodeCompliance, 1)
		if (i > 1):
			sim_manager.addAngleConstraint(bodyNodeIndices[bodyNodeIndices.size() - 1], bodyNodeIndices[bodyNodeIndices.size() - 2], bodyNodeIndices[bodyNodeIndices.size() - 3], 180.0, body_angle_compliance, body_angle_bound)
	var parent_a = bodyNodeIndices[bodyNodeIndices.size() - 1]
	var parent_b = bodyNodeIndices[bodyNodeIndices.size() - 2]
	for i in range(num_tentacles):
		var current_tentacle = []
		# start particle
		var angle = -tentacle_start_arc_deg / 2
		if i > 0:
			angle = -tentacle_start_arc_deg / 2 + i * tentacle_start_arc_deg / (num_tentacles - 1)
		angle = angle * PI / 180.0
		var offset = tentacle_start_radius * Vector2(-cos(angle), sin(angle)) + Vector2(tentacle_start_offset, 0)
		current_tentacle.append(sim_manager.addKinematicParticle(sim_manager.get_position_2d(parent_a) + offset + Vector2(tentacle_separation, 0), tentacle_ball_radius, parent_a, parent_b, body_collision_compliance, creatureId))
		current_tentacle.append(sim_manager.addKinematicParticle(sim_manager.get_position_2d(parent_a) + offset, tentacle_ball_radius, parent_a, parent_b, body_collision_compliance, creatureId))

		for j in range(tentacle_length):
			var curve_pos = j / float(tentacle_length)
			var scaling_factor = tentacle_radius_curve.sample(curve_pos)
			var separation_scaling = tentacle_separation_curve.sample(curve_pos)
			var pos = sim_manager.get_position_2d(current_tentacle[1 + j]) + Vector2(-tentacle_separation * separation_scaling, 0)
			current_tentacle.append(sim_manager.addParticle(pos, tentacle_node_mass, tentacle_ball_radius * scaling_factor, tentacle_damping, body_collision_compliance, creatureId))
			sim_manager.addDistanceConstraint(current_tentacle[current_tentacle.size() - 1], current_tentacle[current_tentacle.size() - 2],tentacle_separation * separation_scaling, bodyNodeCompliance, 1)
			if j == 0:
				sim_manager.addAngleConstraint(current_tentacle[current_tentacle.size() - 1], current_tentacle[current_tentacle.size() - 2], current_tentacle[current_tentacle.size() - 3], 180.0, body_angle_constraint_compliance +  body_angle_constraint_compliance * j * 0.25, tentacle_angle_constraint_bounds)
			if j == tentacle_length - 1:
				if pos.x < end_pos.x:
					end_pos = pos
					end_ind_tent = i
					end_ind_node = j
		tentacleIndices.append(current_tentacle)
		if i == 0 or i == 2:
			tentaclePhases.append(randf() * 1.0)
		else:
			tentaclePhases.append(1.3 + randf() * 1.0)
			
	
		
	total_length_units = sim_manager.positions[bodyNodeIndices[0]].x - end_pos.x
	creature_phase = randf() * 20000.0
	print(creature_phase)
	#for i in range(num_tentacles):
	#	var current_dirs = []
	#	current_dirs.append(Vector2(0, 0))
	#	for j in range(1, tentacleIndices[i].size() - 1):
	#		var target = -(sim_manager.positions[tentacleIndices[i][j + 1]] - sim_manager.positions[tentacleIndices[i][j]]).normalized()
	#		current_dirs.append(target)
	#	current_dirs.append(Vector2(0, 0))
	#	currentTentacleDir.append(current_dirs)
				

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _physics_process(delta: float) -> void:
	var start_time := Time.get_ticks_usec()
	for i in range(num_body_nodes):
		var target = Vector2(0, 0)
		if i == 0:
			var mouse_pos = get_global_mouse_position()
			var p_head = sim_manager.get_position_2d(bodyNodeIndices[0])
			target = (mouse_pos - p_head).normalized()
		else:
			var p_tar = sim_manager.get_position_2d(bodyNodeIndices[i - 1])
			var p_node = sim_manager.get_position_2d(bodyNodeIndices[i])
			target = (p_tar - p_node).normalized()
		sim_manager.applyForce(bodyNodeIndices[i],target * mouseDirForce / 10)
		
	var current_time = Time.get_ticks_msec() / 1000.0 - tentacle_start_time
	for i in range(num_tentacles):
		for j in range(tentacleIndices[i].size()):
			if j > 0:
				var target = (sim_manager.get_position_2d(tentacleIndices[i][j - 1]) - sim_manager.get_position_2d(tentacleIndices[i][j])).normalized()
				var long_force = target * tentacle_longitudinal_force
				var lat_dir = Vector2(-target.y, target.x)
				if i >= num_tentacles / 2:
					lat_dir = Vector2(target.y, -target.x)
				var lateral_force = tentacle_lateral_force_amplitude * sin(tentacle_lateral_force_freq * current_time - j * tentacle_lateral_force_point_offset + tentaclePhases[i] + creature_phase)
				sim_manager.applyForce(tentacleIndices[i][j], lateral_force * lat_dir + long_force)
				
	midpoint = (sim_manager.get_position_2d(bodyNodeIndices[0]) + sim_manager.get_position_2d(tentacleIndices[end_ind_tent][end_ind_node])) / 2
	#queue_redraw()
	#print("Applying Forces: %.3f ms" % [(Time.get_ticks_usec() - start_time) / 1000.0])
	

func _on_draw() -> void:
	pass
	#var start_time := Time.get_ticks_usec()
	#for i in range(bodyNodeIndices.size()):
	#	var ind: int = bodyNodeIndices[i]
	#	var color = drawColorDebug
	#	#if sim_manager.isColliding[ind]:
	#	#	color = drawColorCo
	#	draw_arc(sim_manager.positions[ind] - position, sim_manager.invMassRadiiDamping[ind].y, 0, 2 * PI, 30, color, -1.0, false)
	#
	#for i in range(tentacleIndices.size()):
	#	for j in range(tentacleIndices[i].size()):
	#		var ind: int = tentacleIndices[i][j]
	#		var color = tentacle_draw_color_debug
	#		if sim_manager.isColliding[ind]:
	#			color = drawColorCol
	#		draw_arc(sim_manager.positions[ind] - position, sim_manager.invMassRadiiDamping[ind].y, 0, 2 * PI, 30, color, -1.0, false)
	#print("Redraw: %.3f ms" % [(Time.get_ticks_usec() - start_time) / 1000.0])
