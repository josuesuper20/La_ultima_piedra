extends Area2D

@export var tecla_interactuar: Key = KEY_E
@export var mensaje_prompt: String = "Presiona [E] para cargar la cruz"
@export var ruta_label_aviso: NodePath

var jugador_cerca: Node = null
var recogida: bool = false
var label_aviso: Label = null


func _ready() -> void:
	if ruta_label_aviso != NodePath(""):
		label_aviso = get_node_or_null(ruta_label_aviso) as Label
	if label_aviso:
		label_aviso.visible = false

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	$ZonaCordura.body_entered.connect(_on_zona_cordura_entrar)
	$ZonaCordura.body_exited.connect(_on_zona_cordura_salir)

func _activar_colision(activa: bool) -> void:
	set_deferred("monitoring", activa)
	for hijo in get_children():
		if hijo is CollisionShape2D:
			(hijo as CollisionShape2D).set_deferred("disabled", not activa)


func _on_body_entered(body: Node) -> void:
	if recogida:
		return
	if body.name == "Cantuna" or body.is_in_group("jugador"):
		jugador_cerca = body
		if label_aviso:
			label_aviso.text = mensaje_prompt
			label_aviso.visible = true


func _on_body_exited(body: Node) -> void:
	if body == jugador_cerca:
		jugador_cerca = null
		if label_aviso and not recogida:
			label_aviso.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if recogida or not jugador_cerca:
		return

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == tecla_interactuar:
		_recoger_cruz()


func _recoger_cruz() -> void:
	recogida = true
	if label_aviso:
		label_aviso.visible = false

	if jugador_cerca and is_instance_valid(jugador_cerca):
		if jugador_cerca.has_method("recoger_cruz"):
			jugador_cerca.recoger_cruz(self)
		elif "tiene_cruz" in jugador_cerca:
			jugador_cerca.tiene_cruz = true

	visible = false
	_activar_colision(false)


func soltar_en(posicion_suelo: Vector2) -> void:
	print("SOLTANDO CRUZ en: ", posicion_suelo)
	global_position = posicion_suelo
	recogida = false

	visible = true
	modulate = Color(1.0, 1.0, 1.0, 1.0)
	z_index = 20

	for hijo in get_children():
		if hijo is CanvasItem:
			(hijo as CanvasItem).visible = true
			(hijo as CanvasItem).modulate = Color(1.0, 1.0, 1.0, 1.0)

	_activar_colision(true)

	await get_tree().process_frame
	if recogida:
		return

	for cuerpo in get_overlapping_bodies():
		if cuerpo.name == "Cantuna" or cuerpo.is_in_group("jugador"):
			jugador_cerca = cuerpo
			break

	if jugador_cerca and label_aviso:
		label_aviso.text = mensaje_prompt
		label_aviso.visible = true

func _on_zona_cordura_entrar(body: Node2D) -> void:
	if body.is_in_group("jugador"):
		body.entrar_zona_cordura()


func _on_zona_cordura_salir(body: Node2D) -> void:
	if body.is_in_group("jugador"):
		body.salir_zona_cordura()
