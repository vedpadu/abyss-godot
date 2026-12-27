extends RigidBody2D

var collider: CollisionShape2D = null
@onready var sim_manager = get_tree().get_first_node_in_group("simManager") 
var collider_int: int
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	for child in get_children():
		if child is CollisionShape2D:
			collider = child
			var local_rect = collider.shape.get_rect()

			var p1 = collider.global_transform * local_rect.position
			var p2 = collider.global_transform * Vector2(local_rect.end.x, local_rect.position.y)
			var p3 = collider.global_transform * local_rect.end
			var p4 = collider.global_transform * Vector2(local_rect.position.x, local_rect.end.y)

			var min_x = minf(minf(p1.x, p2.x), minf(p3.x, p4.x))
			var max_x = maxf(maxf(p1.x, p2.x), maxf(p3.x, p4.x))
			var min_y = minf(minf(p1.y, p2.y), minf(p3.y, p4.y))
			var max_y = maxf(maxf(p1.y, p2.y), maxf(p3.y, p4.y))

			var top_left = Vector2(min_x, min_y)
			var size = Vector2(max_x - min_x, max_y - min_y)
			
			print("HELLO")
			print(top_left)
			print(size)
			collider_int = sim_manager.pass_static_box_collider(
				top_left,
				size,
				local_rect.size,
				collider.global_transform.affine_inverse()
			)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
