
extends CanvasLayer

@export var duracion_fundido: float = 1.0

var final_iniciado := false

var imagen: TextureRect
var video: VideoStreamPlayer
var dialogo: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

	# Imagen final
	imagen = TextureRect.new()
	imagen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	imagen.texture = load("res://animacion/Escena_final/8.jpeg")
	imagen.modulate.a = 1.0
	imagen.visible = false
	add_child(imagen)

	# Diálogo final
	dialogo = Label.new()
	dialogo.text = "La obra quedó en pie y mi alma es mía... pero esta noche jamás la olvidaré."
	dialogo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialogo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dialogo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogo.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dialogo.offset_left = 60
	dialogo.offset_right = -60
	dialogo.offset_top = -150
	dialogo.offset_bottom = -60
	dialogo.add_theme_font_size_override("font_size", 28)
	dialogo.add_theme_color_override("font_color", Color.WHITE)
	dialogo.add_theme_color_override("font_shadow_color", Color.BLACK)
	dialogo.add_theme_constant_override("shadow_offset_x", 2)
	dialogo.add_theme_constant_override("shadow_offset_y", 2)
	dialogo.modulate.a = 1.0
	dialogo.visible = false
	add_child(dialogo)

	# Vídeo de créditos
	video = VideoStreamPlayer.new()
	video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	video.expand = true
	video.visible = false
	video.stream = load("res://animacion/Escena_final/Créditos.ogv")
	add_child(video)


func iniciar_final() -> void:
	if final_iniciado:
		return

	final_iniciado = true
	show()

	imagen.visible = true
	dialogo.visible = true

	imagen.modulate.a = 0.0
	dialogo.modulate.a = 0.0

	# Fade in de imagen y diálogo
	var entrada = create_tween()
	entrada.set_parallel(true)
	entrada.tween_property(imagen, "modulate:a", 1.0, duracion_fundido)
	entrada.tween_property(dialogo, "modulate:a", 1.0, duracion_fundido)
	await entrada.finished

	# Esperar 5 segundos
	await get_tree().create_timer(5.0).timeout

	# Fade out de imagen y diálogo
	var salida = create_tween()
	salida.set_parallel(true)
	salida.tween_property(imagen, "modulate:a", 0.0, duracion_fundido)
	salida.tween_property(dialogo, "modulate:a", 0.0, duracion_fundido)
	await salida.finished

	# Reproducir créditos
	imagen.visible = false
	dialogo.visible = false
	video.visible = true
	video.play()
