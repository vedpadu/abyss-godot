extends Node2D

@onready var sim_manager = get_tree().get_first_node_in_group("simManager") 
@export var num_body_nodes: int
@export var body_node_radius: float
@export var body_node_mass: float
@export var body_node_dist: float
@export var drawColorDebug: Color
@export var drawColorCol: Color
@export var mouseDirForce: float
@export var body_distance_compliance: float
@export var body_node_damping: float
@export var self_collision: bool
@export var body_radius_curve: Curve
@export var body_angle_bound: float
@export var flipper_kinematic_radius : float
@export var flipper_outer_radius : float
@export var flipper_radius : float
@export var flipper_node_mass : float
@export var flipper_node_damping : float

@export var flipper_I : float
@export var flipper_damping_roll : float
@export var flipper_Kp_roll : float

@export_range(0.0, 1, 0.01, "or_greater", "or_less") var flipper_dist_1 : float
@export_range(0.0, 1, 0.01, "or_greater", "or_less") var flipper_dist_2 : float
@export_range(0.0, 0.1, 0.000001, "or_greater", "or_less") var body_angle_compliance: float = 0.0001
@export_range(0.0, 0.1, 0.000001, "or_greater", "or_less") var body_collision_compliance: float = 0.0001

@export var target_phis : Array[float]
@export var target_thetas : Array[float]
@export var target_rolls : Array[float]
var current_cycle_index = 0
@export var upstroke_target_phi : float
@export var upstroke_target_theta : float
@export var upstroke_target_roll : float

@export var flipper_Kp : float
@export var max_force : float

var body_units_length : float
var bodyNodeIndices : Array[int] = []

var flipper_particles : Array[int] = []
var flipper_targets : Array[Vector2] = []
var flipper_target_vels : Array[Vector2] = []
var flipper_target_accels : Array[Vector2] = []

var flipper_target_parents : Array[int] = []
var flipper_center_pos : Array[Vector2] = []
var flipper_prev_pos : Array[Vector2] = []
var flipper_prev_pos_world : Array[Vector2] = []
var flipper_prev_exs : Array[Vector2] = []
var flipper_forces_debug : Array[Vector2] = []
var flipper_tracking_metrics : Array[float] = []
var flipper_travel_dirs : Array[Vector2] = []
var flipper_attachment_0_angle : Array[float] = []
var flipper_previous_ps : Array[Vector3] = []
var flipper_prev_ds : Array[Vector3] = []
var flipper_prev_vs : Array[Vector3] = []
var flipper_prev_as : Array[Vector3] = []
var flipper_prev_rights : Array[Vector3] = []
var flipper_prev_ups : Array[Vector3] = []
var body_rolls : Array[float] = []
var body_roll_vels : Array[float] = []
var prev_omega : Array[float] = []
var creatureId : int
var ready_for_next : bool
var new_target_acquired : bool


var flipper_rolls : Array[float] = []
var flipper_omegas : Array[float] = []
var ideal_dirs : Array[Vector3] = []

@export var arrow_length := 100.0
@export var arrow_color := Color.RED
@export var arrow_width := 3.0
@export var arrow_head_size := 12.0

@export var state_switch_times : Array[float] = []
var state_switch_timer : float

# temp variable!
@export var body_roll : float
@export var curvature_roll_factor : float
@export var body_roll_kp : float
@export var body_roll_kd : float
@export_range(0.0, 0.1, 0.000001, "or_greater", "or_less") var flipper_distance_compliance : float

@export var flipper_attachment_inward : float
@export var flipper_y : float
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	sim_manager.liopleurodon_temp = self
	creatureId = sim_manager.registerCreature(self_collision)
	for i in range(num_body_nodes):
		var pos = position + Vector2(-i * body_node_dist, 0)
		var compliance = body_collision_compliance
		var radius = body_node_radius * body_radius_curve.sample(i / float(num_body_nodes - 1))
		bodyNodeIndices.append(sim_manager.addParticle(pos, body_node_mass, radius, body_node_damping, compliance, creatureId))
		if (i > 0):
			sim_manager.addDistanceConstraint(bodyNodeIndices[bodyNodeIndices.size() - 1], bodyNodeIndices[bodyNodeIndices.size() - 2], body_node_dist, body_distance_compliance, 1)
		if (i > 1):
			sim_manager.addAngleConstraint(bodyNodeIndices[bodyNodeIndices.size() - 1], bodyNodeIndices[bodyNodeIndices.size() - 2], bodyNodeIndices[bodyNodeIndices.size() - 3], 180.0, body_angle_compliance, body_angle_bound)
			body_units_length += body_node_dist
		body_rolls.append(0)
		body_roll_vels.append(0)
	var flipper_dists = [flipper_dist_1, flipper_dist_2]
	for i in range(2):
		var ind = flipper_dists[i] * (num_body_nodes - 1)
		var ind_low = int(ind)
		var ind_high = ind_low + 1
		var diff = ind - float(ind_low)
		if ind_low > 0:
			ind_high = ind_low - 1
		var offset_y = 25
		if i == 0:
			offset_y = 25
			
		for j in range(2):
			var ind_start = (i * 2 + j) * 2
			var x0 = flipper_radius * cos(target_phis[current_cycle_index] - PI / 2) * cos(target_thetas[current_cycle_index])
			var y0 = flipper_radius * cos(target_phis[current_cycle_index] - PI / 2) * sin(target_thetas[current_cycle_index])
			var z0 = flipper_radius * sin(target_phis[i] - PI / 2)
			var body_radius = body_radius_curve.sample(flipper_dists[i]) * body_node_radius
			print(body_radius)
			if j == 0:
				flipper_attachment_0_angle.append(asin(offset_y / (body_radius)))
			else:
				flipper_attachment_0_angle.append(PI - asin(offset_y / body_radius))
			print("Flipper Attach: ", flipper_attachment_0_angle[i])
			flipper_particles.append(sim_manager.addKinematicParticle(sim_manager.get_position_2d(bodyNodeIndices[ind_low]) + Vector2(-diff * body_node_dist, offset_y), flipper_kinematic_radius, bodyNodeIndices[ind_low], bodyNodeIndices[ind_high], body_collision_compliance, creatureId))
			flipper_particles.append(sim_manager.addParticle(sim_manager.get_position_2d(bodyNodeIndices[ind_low]) + Vector2(-diff * body_node_dist + x0, -y0), flipper_node_mass, flipper_outer_radius, flipper_node_damping, body_collision_compliance, creatureId))
			sim_manager.addDistanceConstraint(flipper_particles[flipper_particles.size() - 1], flipper_particles[flipper_particles.size() - 2], flipper_radius - 2, flipper_distance_compliance, 1, 1)
			flipper_previous_ps.append(Vector3(x0, y0, sqrt(flipper_radius * flipper_radius - x0 * x0- y0 * y0)))
			flipper_target_parents.append(bodyNodeIndices[ind_low])
			flipper_target_parents.append(bodyNodeIndices[ind_high])
			flipper_prev_ds.append(Vector3())
			flipper_prev_vs.append(Vector3())
			flipper_prev_as.append(Vector3())
			
			var reference = Vector3.UP
			var n0 = Vector3(x0, y0, z0).normalized()
			if abs(n0.dot(reference)) > 0.99:
				reference = Vector3.RIGHT

			var up_local = (reference - n0 * n0.dot(reference)).normalized()
			var right_local = n0.cross(up_local).normalized()
			flipper_prev_rights.append(right_local)
			flipper_prev_ups.append(up_local)
			
			
			
			
			var xf = flipper_radius * cos(target_phis[current_cycle_index + 1] - PI / 2) * cos(target_thetas[current_cycle_index + 1])
			var yf = flipper_radius * cos(target_phis[current_cycle_index + 1] - PI / 2) * sin(target_thetas[current_cycle_index + 1])
			var ex = (sim_manager.get_position_2d(flipper_target_parents[ind_start + 1]) - sim_manager.get_position_2d(flipper_target_parents[ind_start])).normalized()
			ex = Vector2(ex.x, -ex.y)
			var ey = Vector2(-ex.y, ex.x)
			var flip_pos = sim_manager.get_position_2d(flipper_particles[ind_start + 1]) - sim_manager.get_position_2d(flipper_particles[ind_start])
			flipper_prev_pos.append(Vector2(flip_pos.dot(ex), -flip_pos.dot(ey)))
			flipper_prev_pos_world.append(sim_manager.get_position_2d(flipper_particles[ind_start + 1]))
			flipper_prev_exs.append(ex)
			flipper_tracking_metrics.append(0)
			prev_omega.append(0)
			flipper_forces_debug.append(Vector2())
			
			
			var p_target = sim_manager.get_position_2d(flipper_particles[ind_start]) + ex * xf + ey * -yf
			flipper_targets.append(p_target)
			flipper_target_vels.append(Vector2())
			flipper_target_accels.append(Vector2())
			flipper_rolls.append(target_rolls[current_cycle_index])
			flipper_omegas.append(0)
			flipper_center_pos.append(sim_manager.get_position_2d(flipper_particles[ind_start]))
			flipper_travel_dirs.append(flipper_targets[i] - sim_manager.get_position_2d(flipper_particles[ind_start + 1]))
	for i in range(target_phis.size()):
		
		var x0 = flipper_radius * cos(target_phis[i] - PI / 2) * cos(target_thetas[i])
		var y0 = flipper_radius * cos(target_phis[i] - PI / 2) * sin(target_thetas[i])
		var z0 = flipper_radius * sin(target_phis[i] - PI / 2)
		var target_ind = i + 1
		if target_ind >= target_phis.size():
			target_ind = 0
		var xf = flipper_radius * cos(target_phis[target_ind] - PI / 2) * cos(target_thetas[target_ind])
		var yf = flipper_radius * cos(target_phis[target_ind] - PI / 2) * sin(target_thetas[target_ind])
		var zf = flipper_radius * sin(target_phis[target_ind] - PI / 2)
		
		var n0 = Vector3(x0, y0, z0).normalized()
		var nf = Vector3(xf, yf, zf).normalized()
		var tangent = nf - n0.dot(nf) * n0

		
		
		ideal_dirs.append(tangent.normalized())
		
	print("KIN OFFSET: ", sim_manager.kinematic_offsets[flipper_particles[0]])
	pass # Replace with function body.
	
func projected_dynamics(p: Vector3, v: Vector3, F: Vector3, m:float, R: float) -> Vector3:
	var normal_accel = (
		F.dot(p) / m + v.length_squared()
	) / (R * R)

	var ax = F.x / m - normal_accel * p.x
	var ay = F.y / m - normal_accel * p.y
	var az = F.z / m - normal_accel * p.z

	return Vector3(ax, ay, az)
	
func get_spherical_rotation(phi: float, theta: float) -> Quaternion:
	var q_theta = Quaternion(
		Vector3(0, 0, 1),
		theta
	)

	var q_phi = Quaternion(
		Vector3(0, 1, 0),
		(phi - PI / 2.0)
	)

	return q_theta * q_phi

func get_canonical_frame(phi: float, theta: float):
	var q = get_spherical_rotation(phi, theta)

	var n = q * Vector3(1, 0, 0)
	var up = q * Vector3(0, 1, 0)
	var right = q * Vector3(0, 0, 1)

	return [n, up, right]

func _physics_process(delta: float) -> void:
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
		#target = Vector2(1, 0)
		if current_cycle_index == 1:
			sim_manager.applyForce(bodyNodeIndices[i],target * mouseDirForce)
		else:
			sim_manager.applyForce(bodyNodeIndices[i],target * mouseDirForce / 1.2)
		
		var v0 = sim_manager.get_position_2d(bodyNodeIndices[0]) - sim_manager.get_prev_position_2d(bodyNodeIndices[0])
		var roll_target = 0
		if v0.x < 0:
			roll_target = PI
		if i > 0 and i < num_body_nodes - 1:
			var v1 = sim_manager.get_position_2d(bodyNodeIndices[i - 1]) - sim_manager.get_position_2d(bodyNodeIndices[i])
			var v2 = sim_manager.get_position_2d(bodyNodeIndices[i + 1]) - sim_manager.get_position_2d(bodyNodeIndices[i])
			var curvature = atan2(v1.x * v2.y - v1.y * v2.x, v1.dot(v2))
			
			
			roll_target += curvature * curvature_roll_factor
		var error = wrapf(roll_target - body_rolls[i], -PI, PI)
		body_roll_vels[i] += (body_roll_kp * error - body_roll_kd * body_roll_vels[i]) * delta
		body_rolls[i] += body_roll_vels[i] * delta
	#print(body_rolls[4])
	#print((body_rolls[4] + PI))
		
	
	state_switch_timer += delta
	if state_switch_timer > state_switch_times[current_cycle_index]:
		state_switch_timer = 0
		current_cycle_index += 1
				
		if current_cycle_index >= target_phis.size():
			current_cycle_index = 0
		new_target_acquired = true
		ready_for_next = false
	run_flipper_control_temp(delta)
		
		
	if new_target_acquired:
		new_target_acquired = false
	queue_redraw()

func run_flipper_control_temp(delta: float):
	var flipper_dists = [flipper_dist_1, flipper_dist_2]
	for i in range(flipper_targets.size()):
		var ind = flipper_dists[i / 2] * (num_body_nodes - 1)
		var ind_parent = int(ind)
		var body_radius = body_radius_curve.sample(flipper_dists[i / 2]) * body_node_radius
		var alpha = body_rolls[ind_parent] + body_roll
		sim_manager.kinematic_offsets[flipper_particles[i * 2]] = Vector3(sim_manager.kinematic_offsets[flipper_particles[i * 2]].x, (body_radius * sin(alpha + flipper_attachment_0_angle[i])), 0)
		var ex_screen = (sim_manager.get_position_2d(flipper_target_parents[i * 2 + 1]) - sim_manager.get_position_2d(flipper_target_parents[i * 2])).normalized()
		var target_ind = current_cycle_index + 1
		if target_ind >= target_phis.size():
			target_ind = target_ind - target_phis.size()
		# Convert the basis to mathematical coordinates
		var ex_3d = Vector3(ex_screen.x, -ex_screen.y, 0)
		var ey_3d = Vector3(-ex_3d.y, ex_3d.x, 0)
		var ez_3d = Vector3(0, 0, 1)
		
		var xf = flipper_radius * cos(target_phis[target_ind] - PI / 2) * cos(target_thetas[target_ind])
		var yf = flipper_radius * cos(target_phis[target_ind] - PI / 2) * sin(target_thetas[target_ind])
		var zf = flipper_radius * sin(target_phis[target_ind] - PI / 2)
		
		
		var u_3d = cos(alpha) * ey_3d + sin(alpha) * ez_3d
		var v_3d = -sin(alpha) * ey_3d + cos(alpha) * ez_3d
		var ex = Vector2(ex_screen.x, -ex_screen.y)
		var ey = Vector2(-ex.y, ex.x)
		var roll_target = target_rolls[target_ind]
		if i % 2 == 1:
			v_3d = -v_3d
		
		var new_target_3d = ex_3d * xf + u_3d * yf + v_3d * zf

		var new_target = sim_manager.get_position_2d(flipper_particles[i * 2]) + Vector2(new_target_3d.x, -new_target_3d.y)
		var new_center_pos = sim_manager.get_position_2d(flipper_particles[i * 2])
		var target_vel = (new_center_pos - flipper_center_pos[i]) / delta
		var target_accel = (target_vel - flipper_target_vels[i]) / delta
		flipper_center_pos[i] = new_center_pos
		flipper_targets[i] = new_target
		flipper_target_vels[i] = target_vel
		flipper_target_accels[i] = target_accel
		
		var pos_3d_raw = sim_manager.positions[flipper_particles[i * 2 + 1]] - sim_manager.positions[flipper_particles[i * 2]]
		pos_3d_raw = Vector3(pos_3d_raw.x, -pos_3d_raw.y, pos_3d_raw.z)
		var pos_3d = Vector3(Vector2(pos_3d_raw.x, pos_3d_raw.y).dot(ex), Vector2(pos_3d_raw.x, pos_3d_raw.y).dot(ey), pos_3d_raw.z)
		if i % 2 == 0:
			pos_3d = Vector3(pos_3d.x, cos(alpha) * pos_3d.y + sin(alpha) * pos_3d.z, -sin(alpha) * pos_3d.y +cos(alpha) * pos_3d.z)
		else:
			pos_3d = Vector3(pos_3d.x, cos(alpha) * pos_3d.y + sin(alpha) * pos_3d.z, sin(alpha) * pos_3d.y - cos(alpha) * pos_3d.z)
		
		var pos_2d_raw = sim_manager.get_position_2d(flipper_particles[i * 2 + 1]) - sim_manager.get_position_2d(flipper_particles[i * 2])
		pos_2d_raw = Vector2(pos_2d_raw.x, -pos_2d_raw.y)
		var pos_2d = Vector2(pos_2d_raw.dot(ex), pos_2d_raw.dot(ey))
		
		var v = (sim_manager.positions[flipper_particles[i * 2 + 1]] - sim_manager.prev_positions[flipper_particles[i * 2]]) / delta

		var R = flipper_radius
		

		var p = pos_3d
		
		
		
		pos_2d = Vector2(p.x, p.y)
		var n0 = p.normalized()
		
		var p_target = Vector3(xf, yf, sqrt(R * R - xf * xf - yf * yf))
		var n_target = p_target.normalized()
		
		
		#var forward = n0
		var forward = ex_3d * n0.x + u_3d * n0.y + v_3d * n0.z
		#var forward = n0
		var reference_up = u_3d
		#var reference_up = Vector3.UP

		var right = forward.cross(reference_up).normalized()
		var up = right.cross(forward).normalized()

		#var up = right.cross(forward).normalized()
		#var q = Quaternion(flipper_previous_ps[i].normalized(), n0)
#
		#var right_local = (q * flipper_prev_rights[i]).normalized()
		#var up_local = right_local.cross(n0).normalized()
		#flipper_prev_rights[i] = right_local
		#var q = Quaternion(flipper_previous_ps[i].normalized(), n0)
#
		#var up_local = (q * flipper_prev_ups[i]).normalized()
		#var right_local = n0.cross(up_local).normalized()

		#prev_n0 = n0
		#flipper_prev_rights[i] = right_local
		#flipper_prev_ups[i] = up_local
		var q = Quaternion(flipper_previous_ps[i].normalized(), n0)
		flipper_prev_ups[i] = q * flipper_prev_ups[i]
		flipper_prev_ups[i] = (
			flipper_prev_ups[i] - n0 * flipper_prev_ups[i].dot(n0)
		).normalized()
		
		#var right_local = n0.cross(Vector3.UP).normalized()
		#var up_local = right_local.cross(n0).normalized()
		var cross_mag = n0.cross(n_target).length()
		var dot_val = clamp(n0.dot(n_target), -1.0, 1.0)

		var dist = R * atan2(cross_mag, dot_val)
	
		var tangent = n_target - n0.dot(n_target) * n0
		var tangent_mag = tangent.length()
		#var roll_dir = cos(flipper_rolls[i]) * up_local + sin(flipper_rolls[i]) * right_local
		var d_target = tangent.normalized()
		#var d_target = tangent.normalized() if tangent_mag > 1e-8 else roll_dir
		#if d_target.dot(ideal_dirs[current_cycle_index]) < 0:
		#	d_target = -d_target
		#if i == 0:
		#	print(flipper_rols[i])
		
		#var facing_distance = 2.0 # World-space distance
#
		#var n_dest = (
		#	n0 * cos(facing_distance / R)
		#	+ roll_dir * sin(facing_distance / R)
		#).normalized()

		#var tangent_facing = n_dest - n0.dot(n_dest) * n0
		#var d_facing = tangent_facing.normalized()
		## Favor current facing direction
		#var facing_weight = 0.0
		#
		#if d_facing.dot(d_target) < -d_facing.dot(d_target):
		#	d_facing = -d_facing
#
		#var d = (
		#	(1.0 - facing_weight) * d_target
		#	+ facing_weight * d_facing
		#).normalized()
		var d = d_target
		d -= d.dot(n0) * n0
	

		var target_frame = get_canonical_frame(target_phis[target_ind], target_thetas[target_ind])

		var target_n = target_frame[0]
		var target_up = target_frame[1]
		var target_right = target_frame[2]
		var target_roll_dir = (
			cos(roll_target) * target_up +
			sin(roll_target) * target_right
		)
		#var roll_target_dir = cos(roll_target) * up_local + sin(roll_target) * right_local

		#var blend = clamp(1.0 - dist / 0.5, 0.0, 1.0)
		#
		#if ready_for_next:
		#	blend = 1
#
		#var desired_dir = (1.0 - blend) * d + blend * roll_target_dir
		#var desired_dir = roll_target_dir

		#desired_dir -= desired_dir.dot(n0) * n0

		
		
		#var alignment = clamp(roll_dir.dot(desired_dir), -1.0, 1.0)

		#var roll_error = atan2(
		#	n0.dot(roll_dir.cross(desired_dir)),
		#	alignment
		#)

		var target_roll_relative = atan2(
			target_roll_dir.dot(n0.cross(flipper_prev_ups[i])),
			target_roll_dir.dot(flipper_prev_ups[i])
		)
		var roll_error = wrapf(
			target_roll_relative - flipper_rolls[i],
			-PI,
			PI
		)
		
		
		if new_target_acquired:
			flipper_travel_dirs[i] = Vector2(d.x, d.y)
		

		var force_mag = flipper_Kp * min(dist, 40.0)
		var Ft = force_mag * d
		if (Ft.length() > max_force):
			Ft = max_force * Ft.normalized()
		
		

		var F = Ft
		F = F

		
		var F_apply_3d = (ex_3d * F.x + u_3d * F.y + v_3d * F.z)
		F_apply_3d = Vector3(F_apply_3d.x, -F_apply_3d.y, F_apply_3d.z) + Vector3((flipper_node_mass * flipper_target_accels[i]).x,(flipper_node_mass * flipper_target_accels[i]).y, 0)
		
		#if (v2.length() > 500.0):
		#	print(i)
		sim_manager.applyForce3d(flipper_particles[i * 2 + 1], F_apply_3d)
		var roll_accel = flipper_Kp_roll * roll_error - flipper_damping_roll * flipper_omegas[i]
		flipper_omegas[i] = flipper_omegas[i] + (roll_accel / flipper_I) * delta
		flipper_rolls[i] = flipper_rolls[i] + flipper_omegas[i] * delta
		#flipper_rolls[i] = target_roll_relative
		
		if ((p - n_target * R).length() < 3) and not ready_for_next:
			ready_for_next = true
			flipper_tracking_metrics[i] = 0
	

		
		
		
		flipper_prev_pos[i] = pos_2d
		flipper_previous_ps[i] = p
		flipper_prev_ds[i] = d
	
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
	
func _on_draw() -> void:
	pass
	var start_time := Time.get_ticks_usec()
	for i in range(bodyNodeIndices.size()):
		var ind: int = bodyNodeIndices[i]
		var color = drawColorDebug
		#if sim_manager.isColliding[ind]:
		#	color = drawColorCo
		#draw_arc(sim_manager.get_position_2d(ind) - position, sim_manager.invMassRadiiDamping[ind].y, 0, 2 * PI, 30, color, -1.0, false)
	
	for i in range(flipper_targets.size()):
		#if sim_manager.isColliding[ind]:
		#	color = drawColorCo
		
		#draw_arc(flipper_targets[i] - position,10, 0, 2 * PI, 30, drawColorCol, -1.0, false)
		var start_pos = sim_manager.get_position_2d(flipper_particles[i * 2 + 1])
		var start = Vector2(50 * (i + 1), 50 * (i + 1)) - position
		start = start_pos - position
		var end = start + flipper_forces_debug[i]

		# Main shaft
		draw_line(start, end, arrow_color, arrow_width)

		# Arrowhead
		var direction = (end - start).normalized()
		var perpendicular = Vector2(-direction.y, direction.x)

		draw_line(
			end,
			end - direction * arrow_head_size + perpendicular * arrow_head_size * 0.5,
			arrow_color,
			arrow_width
		)

		draw_line(
			end,
			end - direction * arrow_head_size - perpendicular * arrow_head_size * 0.5,
			arrow_color,
			arrow_width
		)

	#for i in range(flipper_particles.size()):
	#	var ind: int = flipper_particles[i]
	#	var color = drawColorDebug
	#	if sim_manager.isColliding[ind]:
	#		color = drawColorCol
	#	#if sim_manager.isColliding[ind]:
	#	#	color = drawColorCo
	#	draw_arc(sim_manager.get_position_2d(ind) - position, sim_manager.invMassRadiiDamping[ind].y, 0, 2 * PI, 30, color, -1.0, false)
