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

var pos_2d : Vector2
var prev_pos_2d : Vector2
var roll : float
var omega : float
var n_target : Vector3
var n_rest : Vector3
var ready_for_next : bool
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
	
	roll = roll_rest
	
	var p = Vector3(x0, y0, z0)
	

	var n0 = p / R
	
	pos_2d = Vector2(p.x, p.y)
	prev_pos_2d = pos_2d
	pass # Replace with function body.
	
func projected_dynamics(p: Vector3, v: Vector3, F: Vector3) -> Vector2:
	var normal_accel = (
		F.dot(p) / m + v.length_squared()
	) / (R * R)

	var ax = F.x / m - normal_accel * p.x
	var ay = F.y / m - normal_accel * p.y

	return Vector2(ax, ay)

func _physics_process(delta: float) -> void:
	var x = pos_2d.x
	var y = pos_2d.y
	
	var vel2d = (pos_2d - prev_pos_2d) / delta
	
	# 3d pos
	var p = Vector3(x, y, sqrt(R * R - x * x - y * y))
	var v = Vector3(vel2d.x, vel2d.y, (-x * vel2d.x - y * vel2d.y) / p.z)
	var n0 = p / R
	
	
	end_center_obj.global_transform.origin = p
	target_obj.global_transform.origin = n_target * R
	rotation_anchor.global_transform.origin = Vector3(0, 0, 0)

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
	
	global_position = p / 2.0
	
	projection_obj.global_transform.origin = Vector3(p.x, p.y, 0)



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

	desired_dir -= desired_dir.dot(n0) * n0

	if desired_dir.length_squared() > 1e-8:
		desired_dir = desired_dir.normalized()
	else:
		desired_dir = d
	
	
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
	
	
	
	var force_mag = Kp_force * sign(dist) * min(abs(dist), 1)
	var Ft = force_mag * d * abs(alignment)
	
	
	
	
	var a = projected_dynamics(p, v, Ft - damping * v)
	
	omega = omega + (roll_accel / I_roll) * delta
	roll = roll + omega * delta
	var newPos = pos_2d + (pos_2d - prev_pos_2d) + a * delta * delta
	prev_pos_2d = pos_2d
	pos_2d = newPos
	
	if ((p - n_target * R).length() < 0.2) and not ready_for_next:
		#next_timer = 0
		ready_for_next = true
	
	if ready_for_next and v.length() < 0.4:
		ready_for_next = false
		var temp = n_target
		n_target = n_rest
		n_rest = temp
		
		var temp_roll = roll_target
		roll_target = roll_rest
		roll_rest = temp_roll
	pass
	
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
