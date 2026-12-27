extends MeshInstance3D

@export var rotation_anchor : Node3D
@export var end_center_obj : Node3D
@export var target_obj : Node3D
@export var projection_obj : Node3D

@export var phi_rest : float
@export var theta_rest : float
@export var roll_rest : float

@export var phi_target : float
@export var theta_target : float
@export var roll_target : float

@export var R : float
@export var width : float
@export var height : float

@export var m : float
@export var damping : float
@export var I_roll : float
@export var damping_roll : float
@export var K_roll : float
@export var Kp_force : float
@export var blend_distance : float
@export var max_turn_speed : float
@export var state_switch_time : float
@export var ready_for_next : bool

var next_timer : float

var n_rest : Vector3
var n_target : Vector3

# x. y. vx. vy. roll, omega
var state : PackedFloat32Array
var state_prime : PackedFloat32Array

var roll_ref = Vector3(0, 0, 1)
var e1 : Vector3
var start : bool = true
var n_prev : Vector3

var iter : int = 0
var hit_count = 0
var d_current: Vector3

@export var max_vel : float

var proj_pos : Vector2
var prev_proj_pos : Vector2

var v_prev : Vector3


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	scale = Vector3(width, height, R)
	var x0 = R * cos(phi_rest - PI / 2) * cos(theta_rest)
	var y0 = R * cos(phi_rest - PI / 2) * sin(theta_rest)
	var z0 = R * sin(phi_rest - PI / 2)
	
	var xf = R * cos(phi_target - PI / 2) * cos(theta_target)
	var yf = R * cos(phi_target - PI / 2) * sin(theta_target)
	var zf = R * sin(phi_target - PI / 2)
	
	n_rest = Vector3(x0, y0, z0) / R
	n_target = Vector3(xf, yf, zf) / R
	state.resize(6)
	state_prime.resize(6)
	
	state[0] = x0 / (1 - z0)
	state[1] = y0 / (1 - z0)
	state[2] = 1
	state[3] = 0
	state[4] = roll_rest
	state[5] = 0
	
	var p = stereographic_to_sphere(state[0], state[1])
	
	var roll = state[4]
	var omega = state[5]
	var n0 = p / R
	
	proj_pos = Vector2(p.x, p.y)
	prev_proj_pos = proj_pos
	n_prev = n0
	e1 = (roll_ref - (roll_ref.dot(n0) * n0)).normalized()
	
	
	pass # Replace with function body.

func dynamics(s: PackedFloat32Array, f: Vector3) -> PackedFloat32Array:
	var x = s[0]
	var y = s[1]
	var vx = s[2]
	var vy = s[3]
	var omega = s[5]
	
	var lam1 = 1.0 / (R * R + x * x + y * y)
	var lam2 = 2.0 * R * R  / (R * R + x * x + y * y)
	
	var speed2 = vx * vx + vy * vy
	var fx = f[0]
	var fy = f[1]
	var f_roll = f[2]
	
	var ax = (4 * (x * vx + y * vy) * vx - 2 * (speed2) * x) * lam1 + fx / (m) - vx * damping / (m)
	var ay = (4 * (x * vx + y * vy) * vy - 2 * (speed2) * y) * lam1 + fy / (m) - vy * damping / (m)
	var a_omega = (f_roll) / I_roll
	var out := PackedFloat32Array([vx, vy, ax, ay, omega, a_omega])
	
	return out

func add_scale_states(s1: PackedFloat32Array, k1: float, s2: PackedFloat32Array, k2: float) -> PackedFloat32Array:
	var out : PackedFloat32Array
	out.resize(s1.size())
	for i in range(s1.size()):
		out[i] = k1 * s1[i] + k2 * s2[i]
	return out

func rk4_step(s: PackedFloat32Array, dt: float, f: Vector3):
	var k1 = dynamics(s, f)
	var k2 = dynamics(add_scale_states(s, 1, k1, 0.5 * dt), f)
	var k3 = dynamics(add_scale_states(s, 1, k2, 0.5 * dt), f)
	var k4 = dynamics(add_scale_states(s, 1, k3, dt), f)
	
	var p1 = add_scale_states(k1, 1, k2, 2)
	var p2 = add_scale_states(k3, 2, k4, 1)
	var p3 = add_scale_states(p1, (dt / 6.0), p2, (dt / 6.0))
	state = add_scale_states(state, 1, p3, 1)
	
func constrain_flipper():
	var p = stereographic_to_sphere(state[0], state[1])

	if p.z < 0.0:
		p.z = 0.0

		# Project back onto sphere
		var xy_mag = Vector2(p.x, p.y).length()

		if xy_mag > 1e-8:
			p.x *= R / xy_mag
			p.y *= R / xy_mag

		# Convert back to stereographic coordinates
		var den = R - p.z
		state[0] = R * p.x / den
		state[1] = R * p.y / den
		
		

		# Prevent continued velocity into the constraint
		# boundary
		
		
	#if Vector2(state[2],state[3]).length() > max_vel:
	#	var outward = Vector2(state[2], state[3]).normalized()
	#	state[2] = outward.x * max_vel
	#	state[3] = outward.y * max_vel
	
	

		## Remove velocity component pointing through boundary
		#if p.z <= 1e-6:
		#	state[2] = 0.0
		#	state[3] = 0.0
	
func stereographic_to_sphere(x, y) -> Vector3:
	var den = R * R + x * x + y * y
	var x_f = (2 * R * R * x) / den
	var y_f = (2 * R * R * y) / den
	var z_f = R * (x * x + y * y - R * R) / den
	return Vector3(x_f, y_f, z_f)
	
func stereographic_position(x: float, y: float) -> Vector3:
	var D = R * R + x * x + y * y

	return Vector3(
		2.0 * R * R * x / D,
		2.0 * R * R * y / D,
		R * (x * x + y * y - R * R) / D
	)
	
func stereographic_velocity(x: float, y: float, vx: float, vy: float) -> Vector3:
	var D = R * R + x * x + y * y

	var v3x = 2.0 * R * R * (
		(R * R - x * x + y * y) * vx - 2.0 * x * y * vy
	) / (D * D)

	var v3y = 2.0 * R * R * (
		(R * R + x * x - y * y) * vy - 2.0 * x * y * vx
	) / (D * D)

	var v3z = 4.0 * R * R * R * (x * vx + y * vy) / (D * D)

	return Vector3(v3x, v3y, v3z)
	
func projected_dynamics(p: Vector3, v: Vector3, F: Vector3) -> Vector2:
	var normal_accel = (
		F.dot(p) / m + v.length_squared()
	) / (R * R)

	var ax = F.x / m - normal_accel * p.x
	var ay = F.y / m - normal_accel * p.y

	return Vector2(ax, ay)
	
func sphere_accel_test(p: Vector3, v: Vector3, F: Vector3) -> Vector3:
	#var a3d = (F / m) - ((v.length_squared() / (R * R)) * p) - p * F.dot(p) / (m * R * R)
	var a3d = (F / m) - ((v.length_squared() / (R * R)) * p)
	return a3d

func _physics_process(delta: float) -> void:
	
	var p = stereographic_to_sphere(state[0], state[1])
	var n0 = p / R

	var forward = n0
	var reference_up = Vector3.UP

	if abs(forward.dot(reference_up)) > 0.95:
		reference_up = Vector3.RIGHT

	var right = forward.cross(reference_up)

	if right.length_squared() < 1e-6:
		right = Vector3.RIGHT
	else:
		right = right.normalized()

	var up = right.cross(forward).normalized()
	var roll = state[4]
	var omega = state[5]
	var axis = n_prev.cross(n0)
	var cross_mag = n0.cross(n_target).length()
	var dot_val = clamp(n0.dot(n_target), -1.0, 1.0)

	var dist = R * atan2(cross_mag, dot_val)
	var tangent = n_target - n0.dot(n_target) * n0
	var tangent_mag = tangent.length()
	var roll_dir = cos(roll) * up + sin(roll) * right

	var d_target = tangent.normalized() if tangent_mag > 1e-8 else roll_dir
	
	var facing_distance = 2.0 # World-space distance

	var n_dest = (
		n0 * cos(facing_distance / R)
		+ roll_dir * sin(facing_distance / R)
	).normalized()

	var tangent_facing = n_dest - n0.dot(n_dest) * n0
	var d_facing = tangent_facing.normalized()
	# Favor current facing direction
	var facing_weight = 0.3
	
	if d_facing.dot(d_target) < -d_facing.dot(d_target):
		d_facing = -d_facing

	var d = (
		(1.0 - facing_weight) * d_target
		+ facing_weight * d_facing
	).normalized()

	d -= d.dot(n0) * n0

	if d.length_squared() > 1e-8:
		d = d.normalized()
	else:
		d = d_target

	var roll_target_dir = cos(roll_target) * up + sin(roll_target) * right

	var blend = clamp(1.0 - dist / blend_distance, 0.0, 1.0)
	
	if ready_for_next:
		blend = 1

	var desired_dir = (1.0 - blend) * d + blend * roll_target_dir
	#var desired_dir = d

	desired_dir -= desired_dir.dot(n0) * n0

	if desired_dir.length_squared() > 1e-8:
		desired_dir = desired_dir.normalized()
	else:
		desired_dir = d
		
	
		
	#var turn_angle = atan2(
	#	n0.dot(d_current.cross(d)),
	#	clamp(d_current.dot(d), -1.0, 1.0)
	#)
#
	#var max_turn = max_turn_speed * delta
	#var applied_turn = clamp(turn_angle, -max_turn, max_turn)
	#max_turn_speed = max_turn_speed + 10 * delta
	#d_current = d_current.rotated(n0, applied_turn).normalized()
	#
	#d_current -= d_current.dot(n0) * n0
	#d_current = d_current.normalized()
	#
	#d = d_current
		
	#desired_dir = roll_target_dir
	
	var alignment = clamp(roll_dir.dot(desired_dir), -1.0, 1.0)

	var roll_error = atan2(
		n0.dot(roll_dir.cross(desired_dir)),
		alignment
	)
	
	var roll_error_backward = atan2(
		n0.dot(roll_dir.cross(-desired_dir)),
		-alignment
	)
	
	if abs(roll_error) > abs(roll_error_backward):
		roll_error = roll_error_backward
	

	var roll_accel = K_roll * roll_error - damping_roll * omega
		
	#print(roll_diff)

	var force_mag = Kp_force * sign(dist) * min(abs(dist), 1)
	if start:
		print(alignment)
		print(roll_target_dir)
		print(d) # should be (0, 0, -1)
		print(desired_dir)
		print(roll_dir)
		start = false
	var Ft = force_mag * d * abs(alignment)
	#print(Ft.dot(n0))
	#Ft = roll_dir

	# Transform force to stereographic coordinates
	var fx_proj = R * (
		(R - p[2]) * Ft[0] + p[0] * Ft[2]
	) / ((R - p[2]) ** 2)

	var fy_proj = R * (
		(R - p[2]) * Ft[1] + p[1] * Ft[2]
	) / ((R - p[2]) ** 2)
	
	#var Ft_proj = Vector3(fx_proj, fy_proj, K_roll * roll_diff - damping_roll * omega)

	#state[4] = roll_d
	var Ft_proj = Vector3(fx_proj, fy_proj, roll_accel)
	#Ft_proj = Vector3(fx_proj, fy_proj, 0)
	
	var sphere_vel = stereographic_velocity(state[0], state[1], state[2], state[3])
	var test_pos = stereographic_position(state[0], state[1])
	var a = projected_dynamics(p, sphere_vel, Ft - damping * sphere_vel)
	
	var lam2 = 2.0 * R * R  / (R * R + state[0] * state[0] + state[1] * state[1])
	

	#var a = Vector2(ax, ay)
	#
	#var nextPos = proj_pos + (proj_pos - prev_proj_pos) + a * delta * delta
	#prev_proj_pos = proj_pos
	#proj_pos = nextPos
	proj_pos = proj_pos + Vector2(sphere_vel.x, sphere_vel.y) * delta
	var num_accel = (sphere_vel - v_prev) / delta
	var calc_accel = sphere_accel_test(p, sphere_vel, Ft - damping * sphere_vel)
	print("Numerical: ", num_accel)
	print("Calculated: ", calc_accel)
	v_prev = sphere_vel
	
	rk4_step(state, delta, Ft_proj)
	#constrain_flipper()
	
	end_center_obj.global_transform.origin = p
	target_obj.global_transform.origin = n_target * R
	rotation_anchor.global_transform.origin = Vector3(0, 0, 0)
	
	
	#print(sphere_vel.dot(p))
	
	#print("Numerical: ", num_accel)
	#print("Calculated: ", calc_accel)
	projection_obj.global_transform.origin = Vector3(proj_pos.x, proj_pos.y, 0)
	##position = p / 2
	# Set the flipper's position first

	#
	#global_position = p / 2.0
#
	#var f = (p - global_position).normalized()
#
	## Use a fixed world-space reference instead of roll_dir
	#var reference_up = Vector3.UP
#
	#var right = f.cross(reference_up).normalized()
	#var u = right.cross(f).normalized()
#
	#global_transform = Transform3D(
	#	Basis(right, u, -f).orthonormalized(),
	#	global_position
	#)
	
	global_position = p / 2.0



	# Handle singularity
	if right.length_squared() < 1e-6:
		right = Vector3.RIGHT
	else:
		right = right.normalized()



	right = right.rotated(forward, roll)
	up = up.rotated(forward, roll)
	var basis_new = Basis(up, right, -forward).orthonormalized()
	basis_new = basis_new.scaled_local(Vector3(height, width, R))
	global_transform = Transform3D(
		basis_new,
		global_position
	)
	#look_at(p, up)
	
	next_timer += delta
	
	
	if ((p - n_target * R).length() < 0.2) and not ready_for_next:
		next_timer = 0
		ready_for_next = true
		
	#if ready_for_next:
	#	print(Vector2(state[2], state[3]).length())
		
	if ready_for_next and lam2 * Vector2(state[2], state[3]).length() < 0.4:
		next_timer = 0
		ready_for_next = false
		max_turn_speed = 1
		var temp = n_target
		n_target = n_rest
		n_rest = temp
		
		var temp_roll = roll_target
		roll_target = roll_rest
		roll_rest = temp_roll
		iter += 1
		hit_count = 0
	
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
