extends Area2D

@export var ruta_cartel: NodePath
@export var velocidad_aparicion: float = 10.0

var cartel: CanvasItem = null
var jugador_dentro: bool = false

func _ready() -> void:
	if ruta_cartel != NodePath(""):
		cartel = get_node_or_null(ruta_cartel) as CanvasItem
	if cartel:
		cartel.visible = false
		cartel.modulate.a = 0.0

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _process(delta: float) -> void:
	if not cartel:
		return

	if jugador_dentro:
		cartel.visible = true
		cartel.modulate.a = move_toward(cartel.modulate.a, 1.0, velocidad_aparicion * delta)
	else:
		cartel.modulate.a = move_toward(cartel.modulate.a, 0.0, velocidad_aparicion * delta)
		if cartel.modulate.a <= 0.01:
			cartel.visible = false

func _on_body_entered(body: Node2D) -> void:
	if body == self:
		return
	if body.name == "Cantuna" or body.is_in_group("jugador"):
		jugador_dentro = true

func _on_body_exited(body: Node2D) -> void:
	if body == self:
		return
	if body.name == "Cantuna" or body.is_in_group("jugador"):
		jugador_dentro = false
