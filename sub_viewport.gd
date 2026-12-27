extends SubViewport


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	canvas_transform = Transform2D(
		0.0,
		Vector2(1.0 / 2.0, 1.0 / 2.0),
		0.0,
		Vector2.ZERO
	)
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
