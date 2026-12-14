extends Area2D

@export_multiline var texto_tip: String = "Tip: Encuentra la cruz y mantente cerca para no perder cordura."
@export var aparecer_al_entrar: bool = true
@export var mantener_visible: bool = true
@export var duracion_visible: float = 6.0
@export var ancho_cartel: float = 250.0

var _cartel: PanelContainer
var _ya_activado: bool = false


func _ready() -> void:
	_crear_cartel()

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _crear_cartel() -> void:
	_cartel = PanelContainer.new()
	_cartel.z_index = 25
	_cartel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Evita que la oscuridad del mapa tape el texto
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_cartel.material = mat

	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.05, 0.04, 0.08, 0.90)
	estilo.border_color = Color(0.86, 0.72, 0.36, 0.95)
	estilo.set_border_width_all(1)
	estilo.set_corner_radius_all(4)
	estilo.content_margin_left = 10
	estilo.content_margin_right = 10
	estilo.content_margin_top = 6
	estilo.content_margin_bottom = 6
	_cartel.add_theme_stylebox_override("panel", estilo)

	var etiqueta := Label.new()
	etiqueta.text = texto_tip
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.custom_minimum_size = Vector2(ancho_cartel, 0)
	etiqueta.add_theme_font_size_override("font_size", 12)
	etiqueta.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 1.0))
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cartel.add_child(etiqueta)

	add_child(_cartel)

	await get_tree().process_frame
	if is_instance_valid(_cartel):
		_cartel.position = -_cartel.size * 0.5
		if aparecer_al_entrar:
			_cartel.modulate.a = 0.0
			_cartel.visible = false


func _on_body_entered(body: Node) -> void:
	if _ya_activado:
		return

	if body.name == "Cantuna" or body.is_in_group("jugador"):
		_ya_activado = true
		_mostrar_cartel()


func _mostrar_cartel() -> void:
	if not is_instance_valid(_cartel):
		return

	_cartel.visible = true
	var tw := create_tween()
	tw.tween_property(_cartel, "modulate:a", 1.0, 0.35)

	if not mantener_visible:
		await get_tree().create_timer(duracion_visible).timeout
		if is_instance_valid(_cartel):
			var tw_salida := create_tween()
			tw_salida.tween_property(_cartel, "modulate:a", 0.0, 0.45)
			await tw_salida.finished
			if is_instance_valid(_cartel):
				_cartel.visible = false
