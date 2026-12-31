extends SubViewport

@export var target_sprite: Sprite2D
#@onready var sub_viewport: SubViewport = $SubViewport
func _ready() -> void:
	#world_2d = get_viewport().world_2d
	target_sprite.texture = get_texture()
	
	print("VIEWPORT")
	print(get_viewport().size)
	print(size)
	print(get_texture().get_size())
	target_sprite.scale = Vector2(1.0, 1.0)
	#get_node("Camera2D").zoom = Vector2.ONE
	#get_node("Camera2D").position = Vector2.ZERO
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
