extends Node

# particle inertial data
var maxCount: int = 10000
var positions := PackedVector3Array()
var prev_positions := PackedVector3Array()
var forces := PackedVector3Array()
var particleMaxBounds := PackedVector2Array()
var particleMinBounds := PackedVector2Array()
var invMassRadiiDamping := PackedVector3Array()
var collisionCompliance := PackedFloat32Array()
var creature_ids := PackedInt32Array()
var kinematic_parent_a := PackedInt32Array()
var kinematic_parent_b := PackedInt32Array()
var kinematic_offsets := PackedVector3Array()
var is_kinematic := PackedInt32Array()
var static_collision_visited:= PackedInt32Array()
var activeParticles: int = 0
var static_collision_stamp: int = 0

var maxCreatures = 1000
var creature_self_col_enabled := PackedInt32Array()
var activeCreatures = 0

# distance constraints
var maxDistConstraints: int = 10000
var constraint_a: PackedInt32Array
var constraint_b: PackedInt32Array
var rest_lengths: PackedFloat32Array
var compliances: PackedFloat32Array
var lambdas: PackedFloat32Array
var dist_constraint_max_only: PackedInt32Array
var dist_constraint_3d : PackedInt32Array
var activeDistConstraints: int = 0

# angle constraints
# when defining, left middle and right apply to the default creature position
var maxAngleConstraints: int = 10000
var angle_constraint_left: PackedInt32Array
var angle_constraint_mid: PackedInt32Array
var angle_constraint_right: PackedInt32Array
var angle_constraint_compliances: PackedFloat32Array
var angle_constraint_bounds: PackedFloat32Array
var rest_angles: PackedFloat32Array
var angle_lambdas: PackedFloat32Array
var activeAngleConstraints: int = 0

#spatial hashing setup and collision resolution
@export var spatial_hash_grid_size: float = 80.0
var numHashBuckets = 50021 # nearest prime, max value
var cell_count := PackedInt32Array()
var frame_touch := PackedInt32Array()
var particle_map := PackedInt32Array()
var current_frame = 0

var maxCollisions = 10000
var collision_a: PackedInt32Array
var collision_b: PackedInt32Array
var collision_lambdas: PackedFloat32Array
var collision_type: PackedInt32Array
var activeCollisions: int = 0


var maxInsertions = 100000
var entry_cell_x: PackedInt32Array
var entry_cell_y: PackedInt32Array

var maxStaticCollisions = 10000
var static_collision_particle: PackedInt32Array
var static_collision_col_i: PackedInt32Array
var static_collision_lambdas: PackedFloat32Array
var active_static_collisions: int = 0

# static box? colliders 
var static_col_hash_arr  = []
var static_col_hash_x_arr = []
var static_col_hash_y_arr = []
var static_col_inverse_transforms = []
var static_col_transforms = []
var static_col_box_local_size_arr = []
#var static_col_hash_dict := {}
var collider_types : Array[int] = []
var num_static_colliders = 0

#debug
var isColliding := PackedInt32Array()

@export var integration_substeps: int = 4
@export var num_constraint_iterations: int = 4

var liopleurodon_temp: Node2D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	positions.resize(maxCount)
	prev_positions.resize(maxCount)
	forces.resize(maxCount)
	invMassRadiiDamping.resize(maxCount)
	collisionCompliance.resize(maxCount)
	particleMaxBounds.resize(maxCount)
	particleMinBounds.resize(maxCount)
	creature_ids.resize(maxCount)
	kinematic_parent_a.resize(maxCount)
	kinematic_parent_b.resize(maxCount)
	kinematic_offsets.resize(maxCount)
	is_kinematic.resize(maxCount)
	static_collision_visited.resize(maxCount)
	static_collision_visited.fill(0)
	
	creature_self_col_enabled.resize(maxCreatures)
	
	constraint_a.resize(maxDistConstraints)
	constraint_b.resize(maxDistConstraints)
	rest_lengths.resize(maxDistConstraints)
	compliances.resize(maxDistConstraints)
	lambdas.resize(maxDistConstraints)
	dist_constraint_max_only.resize(maxDistConstraints)
	dist_constraint_3d.resize(maxDistConstraints)
	
	angle_constraint_left.resize(maxAngleConstraints)
	angle_constraint_mid.resize(maxAngleConstraints)
	angle_constraint_right.resize(maxAngleConstraints)
	rest_angles.resize(maxAngleConstraints)
	angle_constraint_compliances.resize(maxAngleConstraints)
	angle_lambdas.resize(maxAngleConstraints)
	angle_constraint_bounds.resize(maxAngleConstraints)
	
	cell_count.resize(numHashBuckets + 1)
	frame_touch.resize(numHashBuckets + 1)
	particle_map.resize(maxInsertions)
	entry_cell_x.resize(maxInsertions)
	entry_cell_y.resize(maxInsertions)
	
	collision_a.resize(maxCollisions)
	collision_b.resize(maxCollisions)
	collision_lambdas.resize(maxCollisions)
	collision_type.resize(maxCollisions)
	
	static_collision_particle.resize(maxStaticCollisions)
	static_collision_col_i.resize(maxStaticCollisions)
	static_collision_lambdas.resize(maxStaticCollisions)
	
	isColliding.resize(maxCount)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
	
func _physics_process(delta: float) -> void:
	current_frame += 1
	var dt = delta / integration_substeps
	var start_time := Time.get_ticks_usec()
	runInterCollisionDetection()
	runStaticPhysicsObjectCollisionDetection()
	
	#print("Detecting Collisions: %.3f ms" % [(Time.get_ticks_usec() - start_time) / 1000.0])
	start_time = Time.get_ticks_usec()
	for i in range(integration_substeps):
		#liopleurodon_temp.run_flipper_control_temp(dt)
		integrateParticles(dt, i)
		
		for j in range(num_constraint_iterations):
			resolveDistanceConstraints(dt, j)
			resolveAngleConstraints(dt, j)
			resolveCollisions(dt, j)
			resolveStaticCollisions(dt, j)
			#if j % 2 == 0:
			#	
			#else:
			#	resolveStaticCollisions(dt, j)
			#	resolveCollisions(dt, j)
			
# todo: turn into separate collision funcs to be reused
func runInterCollisionDetection()->void:
	var start_time = Time.get_ticks_usec()
	var num_checks = 0
	var num_total_hashes = 0
	activeCollisions = 0
	var num_true_checks = 0
	var N = activeParticles * 5
	for i in range(N + 1):
		cell_count[i] = 0
	var time_first_loop = Time.get_ticks_usec() - start_time
	for i in range(activeParticles):
		var p = positions[i]
		var r = invMassRadiiDamping[i].y
		
		# circular particle
		particleMaxBounds[i] = Vector2(floor((p.x + r) / spatial_hash_grid_size), floor((p.y + r) / spatial_hash_grid_size))
		particleMinBounds[i] = Vector2(floor((p.x - r) / spatial_hash_grid_size), floor((p.y - r) / spatial_hash_grid_size))
		
		for x in range(floori(particleMinBounds[i].x), floori(particleMaxBounds[i].x) + 1):
			for y in range(floori(particleMinBounds[i].y), floori(particleMaxBounds[i].y) + 1):
				var h = posmod(hashCoords(x, y), N)
				cell_count[h] += 1		
		isColliding[i] = 0
	var time_second_loop = Time.get_ticks_usec() - start_time
	for i in range(N):
		cell_count[i + 1] = cell_count[i] + cell_count[i + 1] 
	var time_third_loop = Time.get_ticks_usec() - start_time
	
	
	for i in range(activeParticles):
		for x in range(floori(particleMinBounds[i].x), floori(particleMaxBounds[i].x) + 1):
			for y in range(floori(particleMinBounds[i].y), floori(particleMaxBounds[i].y) + 1):
				var h = posmod(hashCoords(x, y), N)
				cell_count[h] -= 1
				particle_map[cell_count[h]] = i
				entry_cell_x[cell_count[h]] = x
				entry_cell_y[cell_count[h]] = y
	var time_fourth_loop = Time.get_ticks_usec() - start_time
	
	for h in range(N):
		var start = cell_count[h]
		var end = cell_count[h + 1]

		for a in range(start, end):
			for b in range(a + 1, end):
				var i = particle_map[a]
				var j = particle_map[b]
									# Check actual cell coordinates!
				if entry_cell_x[a] != entry_cell_x[b] or entry_cell_y[a] != entry_cell_y[b]:
					continue

				if creature_ids[i] == creature_ids[j] and creature_self_col_enabled[creature_ids[i]] == 0:
					continue
					
				var radius_sum = invMassRadiiDamping[i].y + invMassRadiiDamping[j].y
				num_checks += 1
				var diff = Vector2(positions[j].x, positions[j].y) - Vector2(positions[i].x, positions[i].y)
				if diff.length_squared() < radius_sum * radius_sum:
					collision_a[activeCollisions] = i
					collision_b[activeCollisions] = j
					collision_lambdas[activeCollisions] = 0.0
					collision_type[activeCollisions] = 0
					activeCollisions += 1
						
	
	var time_fifth_loop = Time.get_ticks_usec() - start_time
	#print("%f ms: %d, %d, %d, %d" % [(Time.get_ticks_usec() - start_time) / 1000.0, num_total_hashes, num_checks, num_true_checks, activeCollisions])
	#print("1: %d, 2: %d, 3: %d, 4: %d, 5: %d" % [time_first_loop, time_second_loop - time_first_loop, time_third_loop - time_second_loop, time_fourth_loop - time_third_loop, time_fifth_loop - time_fourth_loop])

# this is currently only boxes
# TODO: turn these functions into separate funcs to be reused
func runStaticPhysicsObjectCollisionDetection()->void:
	#print(active_static_collisions)
	active_static_collisions = 0
	var N = activeParticles * 5
	for i in range(num_static_colliders):
		static_collision_stamp += 1
		#print(static_collision_stamp)
		var half_size = static_col_box_local_size_arr[i] / 2.0
		for j in range(static_col_hash_arr[i].size()):
			var cell_x = static_col_hash_x_arr[i][j]
			var cell_y = static_col_hash_y_arr[i][j]
			
			var h = posmod(static_col_hash_arr[i][j], N)
			
			var start = cell_count[h]
			var end = cell_count[h + 1]

			for k in range(start, end):
				# Reject hash collisions from unrelated grid cells
				if entry_cell_x[k] != cell_x or entry_cell_y[k] != cell_y:
					continue
				
				var other_ind = particle_map[k]
				if static_collision_visited[other_ind] == static_collision_stamp:
					continue
				
				static_collision_visited[other_ind] = static_collision_stamp
				
				var other_pos = Vector2(positions[other_ind].x, positions[other_ind].y)
				var local_pos = static_col_inverse_transforms[i] * other_pos
				var closest_point = Vector2(
					clampf(local_pos.x, -half_size.x, half_size.x),
					clampf(local_pos.y, -half_size.y, half_size.y)
				)
				var diff = local_pos - closest_point
				if diff.length_squared() <= invMassRadiiDamping[other_ind].y * invMassRadiiDamping[other_ind].y:
					static_collision_particle[active_static_collisions] = other_ind
					static_collision_col_i[active_static_collisions] = i
					static_collision_lambdas[active_static_collisions] = 0
					active_static_collisions += 1
	
func integrateParticles(dt: float, substep_ind: int) -> void:
	for i in range(activeParticles):
		if (is_kinematic[i]):
			if (kinematic_parent_a[i] != -1):
				# TODO: 3d offset
				var ex = (positions[kinematic_parent_b[i]] - positions[kinematic_parent_a[i]]).normalized()
				var ey = Vector3(-ex.y, ex.x, 0)
				var nextPos = kinematic_offsets[i].x * ex + kinematic_offsets[i].y * ey + positions[kinematic_parent_a[i]]
				prev_positions[i] = positions[i]
				positions[i] = nextPos
			# its assured that any kinematic particle is added in index after parents
		else:
			var invM = invMassRadiiDamping[i].x
			var c = invMassRadiiDamping[i].z
			var a = forces[i] * invM;
			var d = exp(-c * dt)
			var nextPos = positions[i] + d * (positions[i] - prev_positions[i]) + a * dt * dt
			prev_positions[i] = positions[i]
			positions[i] = nextPos
			
			if (substep_ind == integration_substeps - 1):
				forces[i] = Vector3(0, 0, 0)
			
func resolveDistanceConstraints(dt: float, iteration_ind: int) -> void:
	for i in range(activeDistConstraints):
		var p1 = positions[constraint_a[i]]
		var p2 = positions[constraint_b[i]]
		if not dist_constraint_3d[i]:
			p1 = Vector3(p1.x, p1.y, 0)
			p2 = Vector3(p2.x, p2.y, 0)
		var alpha_bar = compliances[i] / (dt * dt)
		var C = (p2 - p1).length() - rest_lengths[i]
		if (C > 0 || dist_constraint_max_only[i]):
			var n = (p2 - p1).normalized()
			var w1 = invMassRadiiDamping[constraint_a[i]].x
			var w2 = invMassRadiiDamping[constraint_b[i]].x
			var dL = (-C - alpha_bar * lambdas[i]) / (w1 + w2 + alpha_bar)
			lambdas[i] = lambdas[i] + dL
			positions[constraint_a[i]] += -w1 * n * dL
			positions[constraint_b[i]] += w2 * n * dL
			isColliding[constraint_a[i]] = 1
			isColliding[constraint_b[i]] = 1
			# TODO: should be added back?
			#prev_positions[constraint_a[i]] += -w1 * n * dL
			#prev_positions[constraint_b[i]] += w2 * n * dL
		
		if (iteration_ind == num_constraint_iterations - 1):
			lambdas[i] = 0
			
func resolveAngleConstraints(dt: float, iteration_ind: int) -> void:
	for i in range(activeAngleConstraints):
		var l = Vector2(positions[angle_constraint_left[i]].x, positions[angle_constraint_left[i]].y)
		var m = Vector2(positions[angle_constraint_mid[i]].x, positions[angle_constraint_mid[i]].y)
		var r = Vector2(positions[angle_constraint_right[i]].x, positions[angle_constraint_right[i]].y)
		var alpha_bar = angle_constraint_compliances[i] / (dt * dt)
		var u = l - m
		var v = r - m
		var theta = atan2(u.x * v.y - u.y * v.x, u.dot(v))
		var C = angle_difference(rest_angles[i], theta)
		C = sign(C) * max(0, abs(C) - angle_constraint_bounds[i])
		if (abs(C) > 0):
			var gradL = Vector2(u.y, -u.x) / u.length_squared()
			var gradR = Vector2(-v.y, v.x) / v.length_squared()
			var gradM = -gradL - gradR
			var wL = invMassRadiiDamping[angle_constraint_left[i]].x
			var wM = invMassRadiiDamping[angle_constraint_mid[i]].x
			var wR = invMassRadiiDamping[angle_constraint_right[i]].x
			var dL = (-C - alpha_bar * angle_lambdas[i]) / (wL * gradL.length_squared() + wM * gradM.length_squared() + wR * gradR.length_squared() + alpha_bar)
			angle_lambdas[i] = angle_lambdas[i] + dL
			var dLeft = wL * gradL * dL
			var dMid = wM * gradM * dL
			var dRight = wR * gradR * dL
			positions[angle_constraint_left[i]] += Vector3(dLeft.x, dLeft.y, 0)
			positions[angle_constraint_mid[i]] += Vector3(dMid.x, dMid.y, 0)
			positions[angle_constraint_right[i]] += Vector3(dRight.x, dRight.y, 0)
			prev_positions[angle_constraint_left[i]] += Vector3(dLeft.x, dLeft.y, 0)
			prev_positions[angle_constraint_mid[i]] += Vector3(dMid.x, dMid.y, 0)
			prev_positions[angle_constraint_right[i]] += Vector3(dRight.x, dRight.y, 0)
		
		if (iteration_ind == num_constraint_iterations - 1):
			angle_lambdas[i] = 0

func resolveCollisions(dt: float, iteration_ind: int) -> void:
	for i in range(activeCollisions):
		var p2 : Vector2
		var p1 : Vector2
		var w1 : float
		var w2 : float
		p1 = Vector2(positions[collision_a[i]].x, positions[collision_a[i]].y)
		p2 = Vector2(positions[collision_b[i]].x, positions[collision_b[i]].y)
		w1 = invMassRadiiDamping[collision_a[i]].x
		w2 = invMassRadiiDamping[collision_b[i]].x
				
		# does this actually work?
		var alpha_bar = (collisionCompliance[collision_a[i]] + collisionCompliance[collision_b[i]]) / (dt * dt)
		var rest_length = invMassRadiiDamping[collision_a[i]].y + invMassRadiiDamping[collision_b[i]].y
		var C = (p2 - p1).length() - rest_length
		if (C < 0):
			var n = (p2 - p1).normalized()
			
			var dL = (-C - alpha_bar * collision_lambdas[i]) / (w1 + w2 + alpha_bar)
			collision_lambdas[i] = collision_lambdas[i] + dL
			var d = n * dL
			positions[collision_a[i]] += -w1 * Vector3(d.x, d.y, 0)
			positions[collision_b[i]] += w2 * Vector3(d.x, d.y, 0)
			
			#prev_positions[collision_a[i]] += -w1 * Vector3(d.x, d.y, 0)
			#prev_positions[collision_b[i]] += w2 * Vector3(d.x, d.y, 0)
			# no prev position change, it makes collisions too bouncy
		
		if (iteration_ind == num_constraint_iterations - 1):
			collision_lambdas[i] = 0
			
func resolveStaticCollisions(dt: float, iteration_ind: int)->void:
	for i in range(active_static_collisions):
		var p1 = Vector2(positions[static_collision_particle[i]].x, positions[static_collision_particle[i]].y)
		var static_col_ind = static_collision_col_i[i]
		var half_size = static_col_box_local_size_arr[static_col_ind] / 2.0
		var local_pos = static_col_inverse_transforms[static_col_ind] * p1
		var p2 = Vector2(
			clampf(local_pos.x, -half_size.x, half_size.x),
			clampf(local_pos.y, -half_size.y, half_size.y)
		)
		var C_add = 0
		var inside = abs(local_pos.x) < half_size.x and abs(local_pos.y) < half_size.y
		if (inside):
			# circle inside collider add radius to rest length essentially
			C_add += -invMassRadiiDamping[static_collision_particle[i]].y
			var dx = half_size.x - abs(local_pos.x)
			var dy = half_size.y - abs(local_pos.y)

			if dx < dy:
				p2 = Vector2(sign(local_pos.x) * half_size.x, local_pos.y)
			else:
				p2 = Vector2(local_pos.x, sign(local_pos.y) * half_size.y)
			
		p2 = static_col_transforms[static_col_ind] * p2
		var alpha_bar = collisionCompliance[static_collision_particle[i]] / (dt * dt)
		var rest_length = invMassRadiiDamping[static_collision_particle[i]].y
		var C = (p2 - p1).length() + C_add - rest_length
		if (C < 0):
			var n = (p2 - p1).normalized()
			if abs(C_add) > 0:
				# flip normal if inside.. this only works for box i think
				n = -n
			var w1 = invMassRadiiDamping[static_collision_particle[i]].x
			var dL = (-C - alpha_bar * static_collision_lambdas[i]) / (w1 + alpha_bar)
			static_collision_lambdas[i] = static_collision_lambdas[i] + dL
			var d = n * dL
			positions[static_collision_particle[i]] += -w1 * Vector3(d.x, d.y, 0)
			prev_positions[static_collision_particle[i]] += -w1 * Vector3(d.x, d.y, 0)
		
		if (iteration_ind == num_constraint_iterations - 1):
			static_collision_lambdas[i] = 0
			
func registerCreature(self_col_enabled: bool) -> int:
	if self_col_enabled:
		creature_self_col_enabled[activeCreatures] = 1
	else:
		creature_self_col_enabled[activeCreatures] = 0
	activeCreatures += 1
	return activeCreatures - 1
	
func addParticle(p: Vector2, m: float, r: float, c: float, col_compliance: float = 0.0, creature_id: int = -1) -> int:
	positions[activeParticles] = Vector3(p.x, p.y, 0)
	prev_positions[activeParticles] = Vector3(p.x, p.y, 0)
	invMassRadiiDamping[activeParticles] = Vector3(1.0 / m, r, c)
	collisionCompliance[activeParticles] = col_compliance
	creature_ids[activeParticles] = creature_id
	is_kinematic[activeParticles] = 0
	activeParticles += 1
	return activeParticles - 1

func addParticle3d(p: Vector3, m: float, r: float, c: float, col_compliance: float = 0.0, creature_id: int = -1) -> int:
	positions[activeParticles] = p
	prev_positions[activeParticles] = p
	invMassRadiiDamping[activeParticles] = Vector3(1.0 / m, r, c)
	collisionCompliance[activeParticles] = col_compliance
	creature_ids[activeParticles] = creature_id
	is_kinematic[activeParticles] = 0
	activeParticles += 1
	return activeParticles - 1
	
# 2d only for now!!!
func addKinematicParticle(p: Vector2, r: float, parent_a: int = -1, parent_b: int = -1, col_compliance: float = 0.0, creature_id: int = -1) -> int:
	positions[activeParticles] = Vector3(p.x, p.y, 0)
	prev_positions[activeParticles] = Vector3(p.x, p.y, 0)
	is_kinematic[activeParticles] = 1
	kinematic_parent_a[activeParticles] = parent_a
	kinematic_parent_b[activeParticles] = parent_b
	var offset = p - get_position_2d(parent_a)
	var ex = (get_position_2d(parent_b) -  get_position_2d(parent_a)).normalized()
	var ey = Vector2(-ex.y, ex.x)
	var final_offset = Vector2(offset.dot(ex), offset.dot(ey))
	kinematic_offsets[activeParticles] = Vector3(final_offset.x, final_offset.y, 0)
	invMassRadiiDamping[activeParticles] = Vector3(0.0, r, 0.0)
	collisionCompliance[activeParticles] = col_compliance
	creature_ids[activeParticles] = creature_id
	activeParticles += 1
	return activeParticles - 1
	
# rigid compliance = 0, flexible is larger
func addDistanceConstraint(i: int, j:int, rest_length: float, compliance: float, max_only: int = 1, is_3d: int = 0) -> int:
	constraint_a[activeDistConstraints] = i
	constraint_b[activeDistConstraints] = j
	rest_lengths[activeDistConstraints] = rest_length
	compliances[activeDistConstraints] = compliance
	lambdas[activeDistConstraints] = 0.0
	dist_constraint_max_only[activeDistConstraints] = max_only
	dist_constraint_3d[activeDistConstraints] = is_3d
	activeDistConstraints += 1
	return activeDistConstraints - 1
	
# rigid compliance = 0, flexible is larger
# rest angle in degrees
func addAngleConstraint(l: int, m: int, r:int, rest_angle: float, compliance: float, bound: float) -> int:
	angle_constraint_left[activeAngleConstraints] = l
	angle_constraint_mid[activeAngleConstraints] = m
	angle_constraint_right[activeAngleConstraints] = r
	angle_lambdas[activeAngleConstraints] = 0.0
	angle_constraint_compliances[activeAngleConstraints] = compliance
	rest_angles[activeAngleConstraints] = rest_angle * PI / 180.0
	angle_constraint_bounds[activeAngleConstraints] = bound * PI / 180.0
	activeAngleConstraints += 1
	return activeAngleConstraints - 1
	
func applyForce(i: int, f: Vector2) -> void:
	if (i < activeParticles):
		forces[i] = Vector3(f.x, f.y, 0);

func applyForce3d(i: int, f: Vector3) -> void:
	if (i < activeParticles):
		forces[i] = f
		
func hashCoords(x: int, y: int) -> int:
	var hashVal = (x * 92837111) ^ (y * 689287499)
	return hashVal
	
func pass_static_box_collider(p: Vector2, s: Vector2, local_size: Vector2, inverse_transform) -> int:
	# doesnt account rotation for the AABB because I was drunk writing this
	var p1_vec = p / spatial_hash_grid_size
	var p2_vec = (p + s) / spatial_hash_grid_size
	
	# bounds
	var hashes : Array[int] = []
	var x_arr : Array[int] = []
	var y_arr : Array[int] = []
	var p1 = Vector2i(floori(p1_vec.x), floori(p1_vec.y))
	var p2 = Vector2i(floori(p2_vec.x), floori(p2_vec.y))
	p1 = p1 - Vector2i(1, 1)
	p2 = p2 + Vector2i(1, 1)
	for x in range(p1.x, p2.x + 1):
		for y in range(p1.y, p2.y + 1):
			hashes.append(hashCoords(x, y))
			x_arr.append(x)
			y_arr.append(y)
	static_col_hash_arr.append(hashes)
	static_col_hash_x_arr.append(x_arr)
	static_col_hash_y_arr.append(y_arr)
	static_col_inverse_transforms.append(inverse_transform)
	static_col_transforms.append(inverse_transform.affine_inverse())
	static_col_box_local_size_arr.append(local_size)
	collider_types.append(0)
	num_static_colliders += 1
	return num_static_colliders - 1
	
func get_position_2d(ind: int):
	return Vector2(positions[ind].x, positions[ind].y)
	
func get_prev_position_2d(ind: int):
	return Vector2(prev_positions[ind].x, prev_positions[ind].y)
	
	
			
			
	
	
