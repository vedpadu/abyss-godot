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
var body_rolls : Array[float] = []
var body_roll_vels : Array[float] = []
var prev_omega : Array[float] = []
var creatureId : int
var ready_for_next : bool
var new_target_acquired : bool

var flipper_rolls : Array[float] = []
var flipper_omegas : Array[float] = []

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
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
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
		var offset_y = 20
		if i == 0:
			offset_y = 30
		for j in range(2):
			var ind_start = (i * 2 + j) * 2
			var x0 = flipper_radius * cos(target_phis[current_cycle_index] - PI / 2) * cos(target_thetas[current_cycle_index])
			var y0 = flipper_radius * cos(target_phis[current_cycle_index] - PI / 2) * sin(target_thetas[current_cycle_index])
			var body_radius = body_radius_curve.sample(flipper_dists[i]) * body_node_radius
			print(body_radius)
			if j == 0:
				flipper_attachment_0_angle.append(asin(offset_y / body_radius))
			else:
				flipper_attachment_0_angle.append(PI - asin(offset_y / body_radius))
			print("Flipper Attach: ", flipper_attachment_0_angle[i])
			flipper_particles.append(sim_manager.addKinematicParticle(sim_manager.positions[bodyNodeIndices[ind_low]] + Vector2(-diff * body_node_dist, offset_y), flipper_kinematic_radius, bodyNodeIndices[ind_low], bodyNodeIndices[ind_high], body_collision_compliance, creatureId))
			flipper_particles.append(sim_manager.addParticle(sim_manager.positions[bodyNodeIndices[ind_low]] + Vector2(-diff * body_node_dist + x0, -y0), flipper_node_mass, flipper_outer_radius, 0, body_collision_compliance, creatureId))
			sim_manager.addDistanceConstraint(flipper_particles[flipper_particles.size() - 1], flipper_particles[flipper_particles.size() - 2], flipper_radius - 2, body_distance_compliance, 0)
			flipper_previous_ps.append(Vector3(x0, y0, sqrt(flipper_radius * flipper_radius - x0 * x0- y0 * y0)))
			flipper_target_parents.append(bodyNodeIndices[ind_low])
			flipper_target_parents.append(bodyNodeIndices[ind_high])
			flipper_prev_ds.append(Vector3())
			flipper_prev_vs.append(Vector3())
			flipper_prev_as.append(Vector3())
			
			
			var xf = flipper_radius * cos(target_phis[current_cycle_index + 1] - PI / 2) * cos(target_thetas[current_cycle_index + 1])
			var yf = flipper_radius * cos(target_phis[current_cycle_index + 1] - PI / 2) * sin(target_thetas[current_cycle_index + 1])
			var ex = (sim_manager.positions[flipper_target_parents[ind_start + 1]] - sim_manager.positions[flipper_target_parents[ind_start]]).normalized()
			ex = Vector2(ex.x, -ex.y)
			var ey = Vector2(-ex.y, ex.x)
			var flip_pos = sim_manager.positions[flipper_particles[ind_start + 1]] - sim_manager.positions[flipper_particles[ind_start]]
			flipper_prev_pos.append(Vector2(flip_pos.dot(ex), -flip_pos.dot(ey)))
			flipper_prev_pos_world.append(sim_manager.positions[flipper_particles[ind_start + 1]])
			flipper_prev_exs.append(ex)
			flipper_tracking_metrics.append(0)
			prev_omega.append(0)
			flipper_forces_debug.append(Vector2())
			
			
			var p_target = sim_manager.positions[flipper_particles[ind_start]] + ex * xf + ey * -yf
			flipper_targets.append(p_target)
			flipper_target_vels.append(Vector2())
			flipper_target_accels.append(Vector2())
			flipper_rolls.append(target_rolls[current_cycle_index])
			flipper_omegas.append(0)
			flipper_center_pos.append(sim_manager.positions[flipper_particles[ind_start]])
			flipper_travel_dirs.append(flipper_targets[i] - sim_manager.positions[flipper_particles[ind_start + 1]])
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

func _physics_process(delta: float) -> void:
	for i in range(num_body_nodes):
		var target = Vector2(0, 0)
		if i == 0:
			var mouse_pos = get_global_mouse_position()
			var p_head = sim_manager.positions[bodyNodeIndices[0]]
			target = (mouse_pos - p_head).normalized()
		else:
			var p_tar = sim_manager.positions[bodyNodeIndices[i - 1]]
			var p_node = sim_manager.positions[bodyNodeIndices[i]]
			target = (p_tar - p_node).normalized()
		#target = Vector2(1, 0)
		if current_cycle_index == 1:
			sim_manager.applyForce(bodyNodeIndices[i],target * mouseDirForce)
		else:
			sim_manager.applyForce(bodyNodeIndices[i],target * mouseDirForce / 1.2)
		
		var v0 = sim_manager.positions[bodyNodeIndices[0]] - sim_manager.prev_positions[bodyNodeIndices[0]]
		if i > 0 and i < num_body_nodes - 1:
			var v1 = sim_manager.positions[bodyNodeIndices[i - 1]] - sim_manager.positions[bodyNodeIndices[i]] 
			var v2 = sim_manager.positions[bodyNodeIndices[i + 1]] - sim_manager.positions[bodyNodeIndices[i]]
			var curvature = atan2(v1.x * v2.y - v1.y * v2.x, v1.dot(v2))
			var roll_target = 0
			if v0.x < 0:
				roll_target = PI
			roll_target += curvature * curvature_roll_factor
			var error = wrapf(roll_target - body_rolls[i], -PI, PI)
			body_roll_vels[i] += (body_roll_kp * error - body_roll_kd * body_roll_vels[i]) * delta
			body_rolls[i] += body_roll_vels[i] * delta
		
	
	state_switch_timer += delta
	if state_switch_timer > state_switch_times[current_cycle_index]:
		state_switch_timer = 0
		current_cycle_index += 1
				
		if current_cycle_index >= target_phis.size():
			current_cycle_index = 0
		new_target_acquired = true
		ready_for_next = false
	var flipper_dists = [flipper_dist_1, flipper_dist_2]
	for i in range(flipper_targets.size()):
		var ind = flipper_dists[i / 2] * (num_body_nodes - 1)
		var ind_parent = int(ind)
		var body_radius = body_radius_curve.sample(flipper_dists[i / 2]) * body_node_radius
		#print( flipper_attachment_0_angle[i])
		#print(-(body_radius * sin(body_roll + flipper_attachment_0_angle[i])))
		var alpha = body_rolls[ind_parent]
		sim_manager.kinematic_offsets[flipper_particles[i * 2]] = Vector2(sim_manager.kinematic_offsets[flipper_particles[i * 2]].x, (body_radius * sin(alpha + flipper_attachment_0_angle[i])))
		var ex_screen = (sim_manager.positions[flipper_target_parents[i * 2 + 1]] - sim_manager.positions[flipper_target_parents[i * 2]]).normalized()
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
		
		#flipper_targets[i] =  sim_manager.positions[flipper_target_parents[i * 2]] + ex * xf + ey * -yf
		#var new_target = sim_manager.positions[flipper_particles[i * 2]] + ex_screen * xf + Vector2(-ex_screen.y, ex_screen.x) * -yf
		var new_target_3d = ex_3d * xf + u_3d * yf + v_3d * zf

		var new_target = sim_manager.positions[flipper_particles[i * 2]] + Vector2(new_target_3d.x, -new_target_3d.y)
		var new_center_pos = sim_manager.positions[flipper_particles[i * 2]]
		var target_vel = (new_center_pos - flipper_center_pos[i]) / delta
		var target_accel = (target_vel - flipper_target_vels[i]) / delta
		flipper_center_pos[i] = new_center_pos
		#prev_target_pos = target_pos
		#prev_target_vel = target_vel
		flipper_targets[i] = new_target
		flipper_target_vels[i] = target_vel
		flipper_target_accels[i] = target_accel
		
		var pos_2d_raw = sim_manager.positions[flipper_particles[i * 2 + 1]] - sim_manager.positions[flipper_particles[i * 2]]
		pos_2d_raw = Vector2(pos_2d_raw.x, -pos_2d_raw.y)
		var pos_2d = Vector2(pos_2d_raw.dot(ex), pos_2d_raw.dot(ey))
		
		var R = flipper_radius
		var c = cos(alpha)
		var s = sin(alpha)
		var dx = pos_2d.x
		var dy = pos_2d.y
		var q2 = R * R - dx * dx - dy * dy
		var w = sqrt(max(0.0, q2))

		var p1: Vector3
		var p2: Vector3
		if i % 2 == 0:
			p1 = Vector3(
				dx,
				dy * c + w * s,
				-dy * s + w * c
			)

			p2 = Vector3(
				dx,
				dy * c - w * s,
				-dy * s - w * c
			)
		else:
			p1 = Vector3(
				dx,
				dy * c - w * s,
				dy * s + w * c
			)

			p2 = Vector3(
				dx,
				dy * c + w * s,
				dy * s - w * c
			)
			
		
		var p = p1
		
		#if (p1 - flipper_previous_ps[i]).length_squared() < (p2 - flipper_previous_ps[i]).length_squared():
		#	#print("DOING CHOOSING")
		#	p = p1
		#else:
		#	p = p2
		#
		#if p1.z < 0:
		#	if p2.z > 0:
		#		p = p2
		#	else:
		#		if (p1 - flipper_previous_ps[i]).normalized().dot(flipper_prev_ds[i].normalized()) > (p2 - flipper_previous_ps[i]).normalized().dot(flipper_prev_ds[i].normalized()):
		#			p = p1
		#		else:
		#			p = p2
		#elif p2.z > 0:
		#	if (p1 - flipper_previous_ps[i]).normalized().dot(flipper_prev_ds[i].normalized()) > (p2 - flipper_previous_ps[i]).normalized().dot(flipper_prev_ds[i].normalized()):
		#		p = p1
		#	else:
		#		p = p2
		
		var p_pred = flipper_previous_ps[i] \
		+ flipper_prev_vs[i] * delta \
		+ 0.5 * flipper_prev_as[i] * delta * delta
		
		
		var t = delta
		var p0 = flipper_previous_ps[i]
		var v0 = flipper_prev_vs[i]
		var a0 = flipper_prev_as[i]
		#if p_pred.z < 0 and flipper_previous_ps[i].z > 0:
		#	 # Solve 0.5*a.z*t^2 + v.z*t + p.z = 0
		#	var A = 0.5 * a0.z
		#	var B = v0.z
		#	var C = p0.z
#
		#	if abs(A) < 1e-8:
		#		if abs(B) > 1e-8:
		#			t = clamp(-C / B, 0.0, delta)
		#	else:
		#		var discriminant = B * B - 4.0 * A * C
		#		if discriminant >= 0.0:
		#			var sqrt_d = sqrt(discriminant)
		#			var t1 = (-B - sqrt_d) / (2.0 * A)
		#			var t2 = (-B + sqrt_d) / (2.0 * A)
#
		#			if t1 >= 0.0 and t1 <= delta:
		#				t = t1
		#			elif t2 >= 0.0 and t2 <= delta:
		#				t = t2
#
		#	p_pred = p0 + v0 * t + 0.5 * a0 * t * t
		#	p_pred.z = 0.0
		#
		#p_pred = p_pred.normalized() * R
		
		var potential_ps = [p1, p2]
		#var v = Vector3()
		var maxDist = 0
		for k in range(2):
			var n_pred = flipper_previous_ps[i].normalized()
			var theta_dist = acos(clamp(n_pred.dot(potential_ps[k].normalized()), -1.0, 1.0))
			var distTarget = abs(R * theta_dist)
			if k == 0:
				maxDist = distTarget
			else:
				if distTarget < maxDist:
					p = potential_ps[k]
					

		#if potential_ps[0].z < -5:
		#	p = potential_ps[1]
		#elif potential_ps[1].z < -5:
		#	p = potential_ps[0]
		if p.z < 0:
			p = Vector3(p.x, p.y, 0)
		var n_prev = flipper_previous_ps[i].normalized()
		var n_new = p.normalized()

		var cos_theta = clamp(n_prev.dot(n_new), -1.0, 1.0)
		var theta = acos(cos_theta)

		var tangent_vec = n_new - cos_theta * n_prev

		var v = Vector3.ZERO
		if theta > 1e-6:
			v = tangent_vec.normalized() * (R * theta / delta)
		
		
		
		
		
		var prev_pos_2d = flipper_prev_pos[i]
		pos_2d = Vector2(p.x, p.y)
		var vel2d = (pos_2d - prev_pos_2d) / delta
		
		
		#var v = Vector3(
		#	vel2d.x,
		#	vel2d.y,
		#	(-p.x * vel2d.x - p.y * vel2d.y) / p.z
		#)

		var n0 = p / R
		
		var p_target = Vector3(xf, yf, sqrt(R * R - xf * xf - yf * yf))
		var n_target = p_target / R
		
		
		#var forward = n0
		var forward = ex_3d * n0.x + u_3d * n0.y + v_3d * n0.z
		#var forward = n0
		var reference_up = u_3d
		#var reference_up = Vector3.UP

		var right = forward.cross(reference_up).normalized()
		var up = right.cross(forward).normalized()

		#var up = right.cross(forward).normalized()
		var right_local = n0.cross(Vector3.DOWN).normalized()
		var up_local = right_local.cross(n0).normalized()
		var cross_mag = n0.cross(n_target).length()
		var dot_val = clamp(n0.dot(n_target), -1.0, 1.0)

		var dist = R * atan2(cross_mag, dot_val)
	
		var tangent = n_target - n0.dot(n_target) * n0
		var tangent_mag = tangent.length()
		var roll_dir = cos(flipper_rolls[i]) * up_local + sin(flipper_rolls[i]) * right_local
		
		var d_target = tangent.normalized() if tangent_mag > 1e-8 else roll_dir
		#var up_tangent = Vector3(0,0,1) - Vector3(0,0,1).dot(n0) * n0
#
		#if d_target.dot(up_tangent) < 0.0:
		#	d_target = -d_target
		
		var facing_distance = 2.0 # World-space distance

		var n_dest = (
			n0 * cos(facing_distance / R)
			+ roll_dir * sin(facing_distance / R)
		).normalized()

		var tangent_facing = n_dest - n0.dot(n_dest) * n0
		var d_facing = tangent_facing.normalized()
		# Favor current facing direction
		var facing_weight = 0.0
		
		if d_facing.dot(d_target) < -d_facing.dot(d_target):
			d_facing = -d_facing

		var d = (
			(1.0 - facing_weight) * d_target
			+ facing_weight * d_facing
		).normalized()

		d -= d.dot(n0) * n0
	
		#if d.length_squared() > 1e-8:
		#	d = d.normalized()
		#else:
		#	d = d_target

		var roll_target_dir = cos(roll_target) * up_local + sin(roll_target) * right_local

		var blend = clamp(1.0 - dist / 0.5, 0.0, 1.0)
		
		if ready_for_next:
			blend = 1

		var desired_dir = (1.0 - blend) * d + blend * roll_target_dir
		desired_dir = roll_target_dir

		desired_dir -= desired_dir.dot(n0) * n0

		#if desired_dir.length_squared() > 1e-8:
		#	desired_dir = desired_dir.normalized()
		#else:
		#	desired_dir = d
		
		
		var alignment = clamp(roll_dir.dot(desired_dir), -1.0, 1.0)

		var roll_error = atan2(
			n0.dot(roll_dir.cross(desired_dir)),
			alignment
		)
		
		var roll_error_backward = atan2(
			n0.dot(roll_dir.cross(-desired_dir)),
			-alignment
		)
		
		#if abs(roll_error) > abs(roll_error_backward) or target_ind == 2:
		#	roll_error = roll_error_backward
		
		#roll_error = roll_target - flipper_rolls[i]
		#if abs(roll_error) > abs(2*PI - roll_error):
		#	roll_error = 2 * PI - roll_error
		
		var roll_accel = flipper_Kp_roll * roll_error - flipper_damping_roll * flipper_omegas[i]
		#if i == 0:
		#	print("ROLL ERROR: ", roll_error)
		#	print("ROLL: ", flipper_rolls[i])
		#	print("TARGET: ", roll_target)
		#	print("ACCEL: ", roll_accel)
		#var d = tangent.normalized()
		#d -= d.dot(n0) * n0
		if new_target_acquired:
			flipper_travel_dirs[i] = Vector2(d.x, d.y)
		

		var force_mag = flipper_Kp * min(dist, 40.0)
		var Ft = force_mag * d
		
		

		#var vel2d_proj = Vector3(
		#	vel2d.x,
		#	vel2d.y,
		#	(-x * vel2d.x - y * vel2d.y) / p.z
		#)
		var F = Ft - flipper_node_damping * v
		var a = projected_dynamics(p, v, F, flipper_node_mass, R)

		#if i == 0 and a.length() > 2000.0:
		#	#print(a.length())
		#	print("body roll: ", alpha)
		#	print("p local:" , p)
		#	#print("p target: ", p_target)
		#	print("d: ", d)
		#	#print("dist: ", dist)
		#	#print("F length: ", F.length())
		#	#print("Ft length: ", Ft.length())
		#	#print("Cycle ind: ", current_cycle_index)
		#	print("P1: ", p1)
		#	print("P2: ", p2)
		#	print("Pred: ", p_pred)
		#	#print("Prev P: ", flipper_previous_ps[i])
		#	#print("DOT P1: ", (p1 - flipper_previous_ps[i]).normalized().dot(flipper_prev_ds[i]))
		#	#print("DOT P2: ", (p2 - flipper_previous_ps[i]).normalized().dot(flipper_prev_ds[i]))
		#	#
		#	#print("DOT P1 v: ", (p1 - flipper_previous_ps[i]).normalized().dot(flipper_prev_vs[i].normalized()))
		#	#print("DOT P2 v: ", (p2 - flipper_previous_ps[i]).normalized().dot(flipper_prev_vs[i].normalized()))
		#	#print("Screen P: ", Vector3(dx, dy, w))
		#	#print("Local P: ", p)
		#	print("U: ", u_3d)
		#	print("v: ", v_3d)
			#print("World p: ", ex_3d * p.x + u_3d * p.y + v_3d * p.z)
		if a.length() > 1500.0:
			a = a.normalized() * 1500.0
		var F_apply_3d = flipper_node_mass * (ex_3d * a.x + u_3d * a.y + v_3d * a.z)
		#var F_apply = flipper_node_mass * Vector2(
		#	a.x * ex.x + a.y * ey.x,
		#	-(a.x * ex.y + a.y * ey.y)
		#) + flipper_node_mass * flipper_target_accels[i]
		var F_apply = Vector2(F_apply_3d.x, -F_apply_3d.y) + flipper_node_mass * flipper_target_accels[i]
		#var F_world = ex_3d * 20.0
		#var F_apply = Vector2(F_world.x, -F_world.y)
		#flipper_forces_debug[i] = Vector2(F_apply_3d.x, -F_apply_3d.y)
		#flipper_forces_debug[i] = Vector2(
		#	a.x * ex.x + a.y * ey.x,
		#	-(a.x * ex.y + a.y * ey.y)
		#)
		#F_apply = flipper_node_mass * flipper_target_accels[i]
		#F_apply = (mouseDirForce / 10) * (sim_manager.positions[flipper_particles[i * 2]] - sim_manager.positions[flipper_particles[i * 2 + 1]]).normalized()
		 
		sim_manager.applyForce(flipper_particles[i * 2 + 1], F_apply)
		#flipper_rolls[i] = target_rolls[target_ind]
		flipper_omegas[i] = flipper_omegas[i] + (roll_accel / flipper_I) * delta
		#if flipper_rolls[i] + flipper_omegas[i] * delta > PI:
		#	flipper_omegas[i] = (PI - flipper_rolls[i]) / delta
		#	flipper_rolls[i] = PI
		#elif flipper_rolls[i] + flipper_omegas[i] * delta < 0:
		#	flipper_omegas[i] = (0 - flipper_rolls[i]) / delta
		#	flipper_rolls[i] = 0
		#else:
		flipper_rolls[i] = flipper_rolls[i] + flipper_omegas[i] * delta
		#print((p - n_target * R))
		if ((p - n_target * R).length() < 3) and not ready_for_next:
			ready_for_next = true
			flipper_tracking_metrics[i] = 0
	

		#if ready_for_next:
		#	var passed_target = pos_2d.dot(flipper_travel_dirs[i]) > 0.0
		#	var error = flipper_targets[i] - sim_manager.positions[flipper_particles[i * 3 + 1]]
		#	var relative_vel = vel_world_2d - target_vel
		#	var tracking_metric = error.dot(relative_vel)
		#	var moving_back = vel2d.dot(flipper_travel_dirs[i]) < 0.0
#
		#	if moving_back:
		#		
		#		current_cycle_index += 1
		#			
		#		print(current_cycle_index)
		#		if current_cycle_index >= target_phis.size():
		#			current_cycle_index = 0
		#		new_target_acquired = true
		#		ready_for_next = false
#
		#	flipper_tracking_metrics[i] = tracking_metric
		
		
		flipper_prev_pos[i] = pos_2d
		flipper_previous_ps[i] = p
		flipper_prev_ds[i] = d
		flipper_prev_vs[i] = v
		flipper_prev_as[i] = a
		
		
		
	if new_target_acquired:
		new_target_acquired = false
	queue_redraw()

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
		draw_arc(sim_manager.positions[ind] - position, sim_manager.invMassRadiiDamping[ind].y, 0, 2 * PI, 30, color, -1.0, false)
	
	for i in range(flipper_targets.size()):
		#if sim_manager.isColliding[ind]:
		#	color = drawColorCo
		
		draw_arc(flipper_targets[i] - position,10, 0, 2 * PI, 30, drawColorCol, -1.0, false)
		var start_pos = sim_manager.positions[flipper_particles[i * 2 + 1]]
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

	for i in range(flipper_particles.size()):
		var ind: int = flipper_particles[i]
		var color = drawColorDebug
		if sim_manager.isColliding[ind]:
			color = drawColorCol
		#if sim_manager.isColliding[ind]:
		#	color = drawColorCo
		draw_arc(sim_manager.positions[ind] - position, sim_manager.invMassRadiiDamping[ind].y, 0, 2 * PI, 30, color, -1.0, false)
