extends Node
## Capturas de la pantalla de título en momentos fijos, de los planos al menú.
## Uso: godot --path . --fixed-fps 30 res://tests/title_tour.tscn -- carpeta [cada cuántos fotogramas] [desde] [hasta]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://title"
	var every := int(args[1]) if args.size() > 1 else 8
	var from := int(args[2]) if args.size() > 2 else 0
	var to := int(args[3]) if args.size() > 3 else 330
	DirAccess.make_dir_recursive_absolute(out)
	var title: Control = load("res://scenes/title.tscn").instantiate()
	add_child(title)
	for f in to:
		await RenderingServer.frame_post_draw
		if f >= from and f % every == 0:
			get_viewport().get_texture().get_image().save_jpg("%s/%03d.jpg" % [out, f], 0.92)
	get_tree().quit()
