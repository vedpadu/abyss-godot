extends Node

# particle inertial data
var maxCount: int = 10000
var positions := PackedVector2Array()
var prev_positions := PackedVector2Array()
var forces := PackedVector2Array()
var particleMaxBounds := PackedVector2Array()
var particleMinBounds := PackedVector2Array()
var invMassRadiiDamping := PackedVector3Array()
var collisionCompliance := PackedFloat32Array()
var creature_ids := PackedInt32Array()
var kinematic_parent_a := PackedInt32Array()
var kinematic_parent_b := PackedInt32Array()
var kinematic_offsets := PackedVector2Array()
var is_kinematic := PackedInt32Array()
var capsule_partners := PackedInt32Array()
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
	capsule_partners.resize(maxCount)
	static_collision_visited.resize(maxCount)
	static_collision_visited.fill(0)
	
	creature_self_col_enabled.resize(maxCreatures)
	
	constraint_a.resize(maxDistConstraints)
	constraint_b.resize(maxDistConstraints)
	rest_lengths.resize(maxDistConstraints)
	compliances.resize(maxDistConstraints)
	lambdas.resize(maxDistConstraints)
	dist_constraint_max_only.resize(maxDistConstraints)
	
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
		#if capsule_partners[i] == -1:
		particleMaxBounds[i] = Vector2(floor((p.x + r) / spatial_hash_grid_size), floor((p.y + r) / spatial_hash_grid_size))
		particleMinBounds[i] = Vector2(floor((p.x - r) / spatial_hash_grid_size), floor((p.y - r) / spatial_hash_grid_size))
		# capsule particle
		#elif capsule_partners[i] > i:
		#	var p2 = positions[capsule_partners[i]]
		#	var r2 = invMassRadiiDamping[capsule_partners[i]].y
		#	
		#	var min_x = min(p2.x - r2, p.x - r)
		#	var min_y = min(p2.y - r2, p.y - r)
		#	var max_x = max(p2.x + r2, p.x + r)
		#	var max_y = max(p2.y + r2, p.y + r)
		#	
		#	particleMaxBounds[i] = Vector2(floor(max_x / spatial_hash_grid_size), floor(max_y / spatial_hash_grid_size))
		#	particleMinBounds[i] = Vector2(floor(min_x / spatial_hash_grid_size), floor(min_y / spatial_hash_grid_size))
			#print(particleMaxBounds)
			#print(particleMinBounds)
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
				# need to deal with circle circle, capsule circle, and capsule capsule
				var i = particle_map[a]
				var j = particle_map[b]
									# Check actual cell coordinates!
				if entry_cell_x[a] != entry_cell_x[b] or entry_cell_y[a] != entry_cell_y[b]:
					continue

				if creature_ids[i] == creature_ids[j] and creature_self_col_enabled[creature_ids[i]] == 0:
					continue
					
				var radius_sum = invMassRadiiDamping[i].y + invMassRadiiDamping[j].y
				#var circle_circle = false
				#var capsule_capsule = false
				#if capsule_partners[i] == -1 and capsule_partners[j] == -1:
				#	circle_circle = true
				#elif capsule_partners[i] != -1 and capsule_partners[j] != -1:
				#	capsule_capsule = true
				#if circle_circle:
				num_checks += 1
				var diff = positions[j] - positions[i]
				if diff.length_squared() < radius_sum * radius_sum:
					collision_a[activeCollisions] = i
					collision_b[activeCollisions] = j
					collision_lambdas[activeCollisions] = 0.0
					collision_type[activeCollisions] = 0
					activeCollisions += 1
				#elif capsule_capsule:
				#	var p1 = positions[i]
				#	var p2 = positions[capsule_partners[i]]
				#	var q1 = positions[j]
				#	var q2 = positions[capsule_partners[j]]
				#	var closest_points = Geometry2D.get_closest_points_between_segments(p1, p2, q1, q2)
				#	var dist_sq = (closest_points[1] - closest_points[0]).length_squared()
				#	if dist_sq < radius_sum * radius_sum:
				#		collision_a[activeCollisions] = i
				#		collision_b[activeCollisions] = j
				#		collision_lambdas[activeCollisions] = 0.0
				#		collision_type[activeCollisions] = 1
				#		activeCollisions += 1
				#		#isColliding[i] = 1
				#		#isColliding[j] = 1
				#	continue
				#else:
				#	var capsule = i
				#	var circle = j
				#	if capsule_partners[j] != -1:
				#		capsule = j
				#		circle = i
				#	var ab = positions[capsule_partners[capsule]] - positions[capsule]
				#	var ac = positions[circle] - positions[capsule]
				#	var t = clamp(ac.dot(ab) / (ab.dot(ab)), 0.0, 1.0)
				#	var closest_point = positions[capsule] + t * ab
				#	var diff = closest_point - positions[circle]
				#	if (diff.length_squared() < radius_sum * radius_sum):
				#		collision_a[activeCollisions] = circle
				#		collision_b[activeCollisions] = capsule
				#		collision_type[activeCollisions] = 2
				#		collision_lambdas[activeCollisions] = 0.0
				#		activeCollisions += 1
						#collision_normals[activeCollisions] = diff
						#isColliding[capsule] = 1
						
	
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
				
				#if capsule_partners[other_ind] == -1:
				static_collision_visited[other_ind] = static_collision_stamp
				
				var other_pos = positions[other_ind]
				var local_pos = static_col_inverse_transforms[i] * other_pos
				var closest_point = Vector2(
					clampf(local_pos.x, -half_size.x, half_size.x),
					clampf(local_pos.y, -half_size.y, half_size.y)
				)
				var diff = local_pos - closest_point
				if diff.length_squared() <= invMassRadiiDamping[other_ind].y * invMassRadiiDamping[other_ind].y:
					# TODO: resolve circle center inside
					#if closest_point == local_pos:
					#	# circle inside center
					static_collision_particle[active_static_collisions] = other_ind
					static_collision_col_i[active_static_collisions] = i
					static_collision_lambdas[active_static_collisions] = 0
					active_static_collisions += 1
						#isColliding[other_ind] = 1
				#else:
				#	var p1 = static_col_inverse_transforms[i] * positions[other_ind]
				#	var p2 = static_col_inverse_transforms[i] * positions[capsule_partners[other_ind]]
				#	
				#	for s in range(4):
				#		var q1: Vector2
				#		var q2: Vector2
#
				#		match s:
				#			0:
				#				q1 = Vector2(-half_size.x, -half_size.y)
				#				q2 = Vector2( half_size.x, -half_size.y)
				#			1:
				#				q1 = Vector2( half_size.x, -half_size.y)
				#				q2 = Vector2( half_size.x,  half_size.y)
				#			2:
				#				q1 = Vector2( half_size.x,  half_size.y)
				#				q2 = Vector2(-half_size.x,  half_size.y)
				#			3:
				#				q1 = Vector2(-half_size.x,  half_size.y)
				#				q2 = Vector2(-half_size.x, -half_size.y)
				#				
				#		var closest_points = Geometry2D.get_closest_points_between_segments(p1, p2, q1, q2)
				#		var dist_sq = (closest_points[1] - closest_points[0]).length_squared()
				#		if dist_sq < invMassRadiiDamping[other_ind].y * invMassRadiiDamping[other_ind].y:
				#			static_collision_particle[active_static_collisions] = other_ind
				#			static_collision_col_i[active_static_collisions] = i
				#			static_collision_lambdas[active_static_collisions] = 0
				#			active_static_collisions += 1
				#			isColliding[other_ind] = 1
				#			break 
	
func integrateParticles(dt: float, substep_ind: int) -> void:
	for i in range(activeParticles):
		if (is_kinematic[i]):
			if (kinematic_parent_a[i] != -1):
				var ex = (positions[kinematic_parent_b[i]] - positions[kinematic_parent_a[i]]).normalized()
				var ey = Vector2(-ex.y, ex.x)
				var nextPos = kinematic_offsets[i].x * ex + kinematic_offsets[i].y * ey + positions[kinematic_parent_a[i]]
				prev_positions[i] = positions[i]
				positions[i] = nextPos
			# its assured that any kinematic particle is added in index after parents
		else:
			var invM = invMassRadiiDamping[i].x
			var c = invMassRadiiDamping[i].z
			#var r = massRadii[i].y
			var a = forces[i] * invM;
			var d = exp(-c * dt)
			var nextPos = positions[i] + d * (positions[i] - prev_positions[i]) + a * dt * dt
			prev_positions[i] = positions[i]
			positions[i] = nextPos
			
			if (substep_ind == integration_substeps - 1):
				forces[i] = Vector2(0, 0)
			
func resolveDistanceConstraints(dt: float, iteration_ind: int) -> void:
	for i in range(activeDistConstraints):
		var p1 = positions[constraint_a[i]]
		var p2 = positions[constraint_b[i]]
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
			#prev_positions[constraint_a[i]] += -w1 * n * dL
			#prev_positions[constraint_b[i]] += w2 * n * dL
		
		if (iteration_ind == num_constraint_iterations - 1):
			lambdas[i] = 0
			
func resolveAngleConstraints(dt: float, iteration_ind: int) -> void:
	for i in range(activeAngleConstraints):
		var l = positions[angle_constraint_left[i]]
		var m = positions[angle_constraint_mid[i]]
		var r = positions[angle_constraint_right[i]]
		var alpha_bar = angle_constraint_compliances[i] / (dt * dt)
		#print(angle_constraint_compliances[i])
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
			positions[angle_constraint_left[i]] += wL * gradL * dL
			positions[angle_constraint_mid[i]] += wM * gradM * dL
			positions[angle_constraint_right[i]] += wR * gradR * dL
			prev_positions[angle_constraint_left[i]] += wL * gradL * dL
			prev_positions[angle_constraint_mid[i]] += wM * gradM * dL
			prev_positions[angle_constraint_right[i]] += wR * gradR * dL
		
		if (iteration_ind == num_constraint_iterations - 1):
			angle_lambdas[i] = 0

# TODO: get the distance from passed in functions based on collision type, solve capsule weighting independently with a secondary function
func resolveCollisions(dt: float, iteration_ind: int) -> void:
	for i in range(activeCollisions):
		var p2 : Vector2
		var p1 : Vector2
		var w1 : float
		var w2 : float
		var eff_weight1 : float
		var eff_weight2 : float
		var eff_weight3 : float
		var eff_weight4 : float
		match collision_type[i]:
			0: # circle
				p1 = positions[collision_a[i]]
				p2 = positions[collision_b[i]]
				w1 = invMassRadiiDamping[collision_a[i]].x
				w2 = invMassRadiiDamping[collision_b[i]].x
			1: # capsule capsule
				continue
				# way TOO SLOW!!!1
				var i1 = positions[collision_a[i]]
				var i2 = positions[capsule_partners[collision_a[i]]]
				var j1 = positions[collision_b[i]]
				var j2 = positions[capsule_partners[collision_b[i]]]
				var closest_points = Geometry2D.get_closest_points_between_segments(i1, i2, j1, j2)
				var t1 = (closest_points[0] - i1).length() / (i2 - i1).length()
				var t2 = (closest_points[1] - j1).length() / (j2 - j1).length()
				p1 = closest_points[0]
				p2 = closest_points[1]
				eff_weight1 = invMassRadiiDamping[collision_a[i]].x * (1 - t1 * t1)
				eff_weight2 = invMassRadiiDamping[capsule_partners[collision_a[i]]].x * (t1 * t1)
				eff_weight3 = invMassRadiiDamping[collision_b[i]].x * (1 - t2 * t2)
				eff_weight4 = invMassRadiiDamping[capsule_partners[collision_b[i]]].x * (t2 * t2)
				w1 = eff_weight1 + eff_weight2
				w2 = eff_weight3 + eff_weight4
			2: # capsule circle
				continue
				var circle = collision_a[i]
				var capsule = collision_b[i]
				var ab = positions[capsule_partners[capsule]] - positions[capsule]
				var ac = positions[circle] - positions[capsule]
				var t = clamp(ac.dot(ab) / (ab.dot(ab)), 0.0, 1.0)
				p2 = positions[capsule] + t * ab
				p1 = positions[circle]
				w1 = invMassRadiiDamping[circle].x
				eff_weight1 = invMassRadiiDamping[capsule].x * (1 - t * t)
				eff_weight2 = invMassRadiiDamping[capsule_partners[capsule]].x * (t * t)
				w2 = eff_weight1 + eff_weight2
			
		# does this actually work?
		var alpha_bar = (collisionCompliance[collision_a[i]] + collisionCompliance[collision_b[i]]) / (dt * dt)
		var rest_length = invMassRadiiDamping[collision_a[i]].y + invMassRadiiDamping[collision_b[i]].y
		var C = (p2 - p1).length() - rest_length
		if (C < 0):
			var n = (p2 - p1).normalized()
			
			var dL = (-C - alpha_bar * collision_lambdas[i]) / (w1 + w2 + alpha_bar)
			collision_lambdas[i] = collision_lambdas[i] + dL
			match collision_type[i]:
				0:
					positions[collision_a[i]] += -w1 * n * dL
					positions[collision_b[i]] += w2 * n * dL
				1:
					continue
					#positions[collision_a[i]] += -eff_weight1 * n * dL
					#positions[capsule_partners[collision_a[i]]] += -eff_weight2 * n * dL
					#positions[collision_b[i]] += eff_weight3 * n * dL
					#positions[capsule_partners[collision_b[i]]] += eff_weight4 * n * dL
				2:
					continue
					# causes jittering, need to fix
					positions[collision_a[i]] += -w1 * n * dL
					positions[collision_b[i]] += eff_weight1 * n * dL
					positions[capsule_partners[collision_b[i]]] += eff_weight2 * n * dL
			#prev_positions[collision_a[i]] += -w1 * n * dL
			#prev_positions[collision_b[i]] += w2 * n * dL
		
		if (iteration_ind == num_constraint_iterations - 1):
			collision_lambdas[i] = 0
			
func resolveStaticCollisions(dt: float, iteration_ind: int)->void:
	for i in range(active_static_collisions):
		var p1 = positions[static_collision_particle[i]]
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
			positions[static_collision_particle[i]] += -w1 * n * dL
			prev_positions[static_collision_particle[i]] += -w1 * n * dL
		
		if (iteration_ind == num_constraint_iterations - 1):
			static_collision_lambdas[i] = 0
			
func registerCreature(self_col_enabled: bool) -> int:
	if self_col_enabled:
		creature_self_col_enabled[activeCreatures] = 1
	else:
		creature_self_col_enabled[activeCreatures] = 0
	activeCreatures += 1
	return activeCreatures - 1
	
# todo each capsule points to 1 and then sets the other one inactive, such that the inactive one can be reset later, or only sets it inactive if not already active or smthg
func addCapsule(a: int, b: int):
	if (invMassRadiiDamping[a].y - invMassRadiiDamping[b].y) > 0.01:
		return
	capsule_partners[a] = b
	capsule_partners[b] = a
	
func addParticle(p: Vector2, m: float, r: float, c: float, col_compliance: float = 0.0, creature_id: int = -1) -> int:
	positions[activeParticles] = p
	prev_positions[activeParticles] = p
	invMassRadiiDamping[activeParticles] = Vector3(1.0 / m, r, c)
	collisionCompliance[activeParticles] = col_compliance
	creature_ids[activeParticles] = creature_id
	is_kinematic[activeParticles] = 0
	capsule_partners[activeParticles] = -1
	activeParticles += 1
	return activeParticles - 1
	
func addKinematicParticle(p: Vector2, r: float, parent_a: int = -1, parent_b: int = -1, col_compliance: float = 0.0, creature_id: int = -1) -> int:
	positions[activeParticles] = p
	prev_positions[activeParticles] = p
	is_kinematic[activeParticles] = 1
	kinematic_parent_a[activeParticles] = parent_a
	kinematic_parent_b[activeParticles] = parent_b
	var offset = p - positions[parent_a]
	var ex = (positions[parent_b] - positions[parent_a]).normalized()
	var ey = Vector2(-ex.y, ex.x)
	var final_offset = Vector2(offset.dot(ex), offset.dot(ey))
	kinematic_offsets[activeParticles] = final_offset
	invMassRadiiDamping[activeParticles] = Vector3(0.0, r, 0.0)
	collisionCompliance[activeParticles] = col_compliance
	creature_ids[activeParticles] = creature_id
	activeParticles += 1
	return activeParticles - 1
	
# rigid compliance = 0, flexible is larger
func addDistanceConstraint(i: int, j:int, rest_length: float, compliance: float, max_only: int = 1) -> int:
	constraint_a[activeDistConstraints] = i
	constraint_b[activeDistConstraints] = j
	rest_lengths[activeDistConstraints] = rest_length
	compliances[activeDistConstraints] = compliance
	lambdas[activeDistConstraints] = 0.0
	dist_constraint_max_only[activeDistConstraints] = max_only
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
		forces[i] = f;
		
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
	
	
	
	
			
			
	
	
