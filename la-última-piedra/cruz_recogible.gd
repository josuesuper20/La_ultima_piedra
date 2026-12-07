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

func _on_body_entered(body: Node) -> void:
	if recogida:
		return
	if body.name == "Cantuna":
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

	if jugador_cerca.has_method("recoger_cruz"):
		jugador_cerca.recoger_cruz()
	elif "tiene_cruz" in jugador_cerca:
		jugador_cerca.tiene_cruz = true

	visible = false
	monitoring = false
