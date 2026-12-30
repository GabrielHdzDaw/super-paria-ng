class_name PlaceBackdrop
extends Control
## Fondo de un lugar del barrio (la tienda, el callejón de los eventos...):
## la ilustración a pantalla completa, un poco oscurecida para que se lea lo
## de encima.

var _tex: Texture2D


func _init(tex: Texture2D) -> void:
	_tex = tex
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var art := TextureRect.new()
	art.texture = _tex
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	var dim := ColorRect.new()
	dim.color = Color(Palette.INK, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
