class_name ResumeKey
extends Node
## Con el juego en pausa la partida no recibe entrada: este nodo, dentro de la
## capa de pausa, deja quitarla con clic derecho, Esc, B o START.

var _resume: Callable


func _init(resume: Callable) -> void:
	_resume = resume


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_resume.call()
