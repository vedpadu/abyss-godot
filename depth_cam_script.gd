extends Camera3D

@export var camera_2d : Camera2D
@export var target_sprite: Sprite2D
var current_mesh_id : int
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	camera_2d = get_viewport().get_camera_2d()
	global_position = Vector3(
		camera_2d.global_position.x - 0.5,
		-camera_2d.global_position.y - 0.0,
		100.0
	)
	print(global_position)
	projection = Camera3D.PROJECTION_ORTHOGONAL
	keep_aspect = Camera3D.KEEP_WIDTH
	var visible_height = get_viewport().get_visible_rect().size.y / camera_2d.zoom.y
	size = 1152
	current_mesh_id = 0
	print("VISIBLE HEIGHT: ", visible_height)
	
	#projection = Camera3D.PROJECTION_ORTHOGONAL
	#position = Vector3(0, 0, 100)
	#rotation_degrees = Vector3.ZERO
	#current = true
	pass # Replace with function body.
	
func add_mesh() -> Color:
	var id = current_mesh_id
	current_mesh_id += 1
	print(Color(float(id), float(id), float(id), 1.0))
	return Color(float(id) / 255.0, 0.0, 0.0, 1.0)
	


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	#print("Camera global position: ", global_position)
	#print("Camera global rotation: ", global_rotation)
	#print("Camera projection: ", projection)
	#print("Camera size: ", size)
	pass
