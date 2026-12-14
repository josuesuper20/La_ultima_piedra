extends Area2D

@export_file("*.tscn") var escena_destino: String = "res://escenario_acto_3.tscn"
@export var duracion_transicion: float = 0.45
@export var requiere_cruz: bool = false
@export var esperar_jefa_derrotada: bool = false
@export var nodo_jefa: Node2D

var _transicionando: bool = false
var _portal_activo: bool = false
var _escala_base: Vector2 = Vector2.ONE


func _ready() -> void:
	_escala_base = scale

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

	if esperar_jefa_derrotada:
		_ocultar_portal()
		_conectar_jefa()
	else:
		_portal_activo = true
		monitoring = true
		var anim := get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
		if anim and anim.sprite_frames:
			anim.play()


func _ocultar_portal() -> void:
	_portal_activo = false
	visible = false
	monitoring = false
	for hijo in get_children():
		if hijo is CollisionShape2D or hijo is CollisionPolygon2D:
			hijo.set_deferred("disabled", true)


func _conectar_jefa() -> void:
	var jefa: Node = nodo_jefa
	if jefa == null and get_parent() != null:
		jefa = get_parent().find_child("*Dama*", true, false)

	if jefa != null and is_instance_valid(jefa):
		if jefa.has_signal("derrotada") and not jefa.derrotada.is_connected(_aparecer_portal):
			jefa.derrotada.connect(_aparecer_portal)
		elif not jefa.tree_exited.is_connected(_aparecer_portal):
			jefa.tree_exited.connect(_aparecer_portal)
	else:
		_aparecer_portal()


func _aparecer_portal() -> void:
	if _portal_activo or not is_inside_tree():
		return

	_portal_activo = true
	visible = true
	modulate.a = 0.0
	scale = _escala_base * 0.2

	var anim := get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if anim and anim.sprite_frames:
		anim.play()

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.45)
	tw.tween_property(self, "scale", _escala_base, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished

	if not is_inside_tree():
		return

	for hijo in get_children():
		if hijo is CollisionShape2D or hijo is CollisionPolygon2D:
			hijo.set_deferred("disabled", false)

	set_deferred("monitoring", true)


func _on_body_entered(body: Node) -> void:
	if not _portal_activo or _transicionando:
		return

	if body.name != "Cantuna" and not body.is_in_group("jugador"):
		return

	if requiere_cruz and "lleva_cruz" in body and not body.lleva_cruz:
		_mostrar_aviso("No puedo cruzar sin mi Cruz de Piedra...")
		return

	_transicionando = true
	_cambiar_escena(body)


func _cambiar_escena(jugador: Node) -> void:
	var cargando_cruz: bool = false
	var cordura_esta_activa: bool = false
	var nivel_cordura: float = 10.0

	if is_instance_valid(jugador):
		if "lleva_cruz" in jugador:
			cargando_cruz = jugador.lleva_cruz
		if "cordura_activa" in jugador:
			cordura_esta_activa = jugador.cordura_activa
		if "cordura_actual" in jugador:
			nivel_cordura = jugador.cordura_actual
		if "en_cinematica" in jugador:
			jugador.en_cinematica = true
		if "velocity" in jugador:
			jugador.velocity = Vector2.ZERO

	if is_inside_tree() and get_tree():
		get_tree().set_meta("cantuna_lleva_cruz", cargando_cruz)
		get_tree().set_meta("cantuna_cordura_activa", cordura_esta_activa)
		get_tree().set_meta("cantuna_cordura_actual", nivel_cordura)

	var capa := CanvasLayer.new()
	capa.layer = 120
	var telon := ColorRect.new()
	telon.color = Color(0.0, 0.0, 0.0, 0.0)
	telon.position = Vector2(-1000.0, -1000.0)
	telon.size = Vector2(5000.0, 5000.0)
	telon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(telon)
	get_tree().current_scene.add_child(capa)

	if duracion_transicion > 0.0:
		var tw := create_tween()
		tw.tween_property(telon, "color:a", 1.0, duracion_transicion)
		await tw.finished

	if not is_inside_tree():
		return

	if ResourceLoader.exists(escena_destino):
		get_tree().call_deferred("change_scene_to_file", escena_destino)
	else:
		push_error("No se encontró la escena: " + escena_destino)
		_transicionando = false


func _mostrar_aviso(mensaje: String) -> void:
	if get_node_or_null("AvisoPortal") != null:
		return

	var aviso := Label.new()
	aviso.name = "AvisoPortal"
	aviso.text = mensaje
	aviso.position = Vector2(-115.0, -48.0)
	aviso.add_theme_font_size_override("font_size", 12)
	aviso.add_theme_color_override("font_color", Color(1.0, 0.92, 0.75, 1.0))
	aviso.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	aviso.add_theme_constant_override("outline_size", 3)

	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	aviso.material = mat

	add_child(aviso)
	await get_tree().create_timer(2.0).timeout
	if is_instance_valid(aviso):
		aviso.queue_free()
