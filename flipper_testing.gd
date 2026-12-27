extends Node2D

@onready var sim_manager = get_tree().get_first_node_in_group("simManager") 
@export var self_collision : bool = false
@export var node_dist : float
@export var node_mass : float
@export var node_radius : float
@export var node_damping : float
@export var distance_compliance : float
@export_range(0.0, 0.1, 0.000001, "or_greater", "or_less") var collision_compliance: float = 0.0001
@export var drawColorDebug: Color
@export var debugOtherDrawColor: Color
var creatureId : int

var flipperNodeIndices: Array[int] = []
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	creatureId = sim_manager.registerCreature(self_collision)
	
	for i in range(2):
		var pos = position + Vector2(-i * node_dist, 0)
		flipperNodeIndices.append(sim_manager.addParticle(pos, node_mass, node_radius, node_damping, collision_compliance, creatureId))
		if i > 0:
			sim_manager.addDistanceConstraint(flipperNodeIndices[flipperNodeIndices.size() - 1], flipperNodeIndices[flipperNodeIndices.size() - 2], node_dist,	distance_compliance, 1)
			sim_manager.addCapsule(flipperNodeIndices[flipperNodeIndices.size() - 1], flipperNodeIndices[flipperNodeIndices.size() - 2])
		
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	queue_redraw()
	pass
	
func draw_tapered_capsule_outline(p1: Vector2, r1: float, p2: Vector2, r2: float, color: Color, width: float = 2.0, arc_points: int = 16) -> void:
	var diff := p2 - p1
	var dist := diff.length()
	
	# If one circle completely contains the other, just draw the larger circle's outline
	if dist <= absf(r1 - r2):
		var max_p := p1 if r1 >= r2 else p2
		var max_r := maxf(r1, r2)
		draw_arc(max_p, max_r, 0.0, TAU, arc_points * 2, color, width, true)
		return
	
	var dir := diff / dist
	var normal := Vector2(-dir.y, dir.x)
	
	# Cosine and sine of the tangent offset angle
	var cos_a := (r1 - r2) / dist
	var sin_a := sqrt(maxf(0.0, 1.0 - cos_a * cos_a))
	
	# Unit vectors pointing from circle centers to the tangent points
	var t_left := dir * cos_a + normal * sin_a
	var t_right := dir * cos_a - normal * sin_a
	
	# Tangent contact points
	var p1_left := p1 + t_left * r1
	var p2_left := p2 + t_left * r2
	var p2_right := p2 + t_right * r2
	var p1_right := p1 + t_right * r1
	
	# 1. Draw the two straight outer tangent lines
	draw_line(p1_left, p2_left, color, width, true)
	draw_line(p1_right, p2_right, color, width, true)
	
	# 2. Calculate angles for the outer arcs
	var angle_left := t_left.angle()
	var angle_right := t_right.angle()
	
	# Wrap angles so draw_arc always sweeps clockwise around the outside
	var p1_end := angle_right if angle_right > angle_left else angle_right + TAU
	var p2_end := angle_left if angle_left > angle_right else angle_left + TAU
	
	# 3. Draw the two outer endcaps
	draw_arc(p1, r1, angle_left, p1_end, arc_points, color, width, true)
	draw_arc(p2, r2, angle_right, p2_end, arc_points, color, width, true)


func _on_draw() -> void:
	for i in range(flipperNodeIndices.size()):
		var ind: int = flipperNodeIndices[i]
		var color = drawColorDebug
		if sim_manager.isColliding[ind]:
			color = debugOtherDrawColor
		if (sim_manager.capsule_partners[ind] > ind):
			var other_ind = sim_manager.capsule_partners[ind]
			#draw_arc(sim_manager.positions[ind] - position, sim_manager.invMassRadiiDamping[ind].y, 0, 2 * PI, 30, color, -1.0, false)
			draw_tapered_capsule_outline(sim_manager.positions[ind] - position, sim_manager.invMassRadiiDamping[ind].y, sim_manager.positions[other_ind] - position, sim_manager.invMassRadiiDamping[other_ind].y, color)
		elif sim_manager.capsule_partners[flipperNodeIndices[i]] == -1:
			
			#if sim_manager.isColliding[ind]:
			#	color = drawColorCo
			draw_arc(sim_manager.positions[ind] - position, sim_manager.invMassRadiiDamping[ind].y, 0, 2 * PI, 30, color, -1.0, false)
	
	pass # Replace with function body.
