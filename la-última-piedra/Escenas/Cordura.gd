extends AnimatedSprite2D

var cordura_actual: int = 10
const CORDURA_MAXIMA: int = 10


func _ready() -> void:
	visible = true
	await get_tree().process_frame
	var jugador = get_tree().get_first_node_in_group("jugador")

	if jugador:
		if not jugador.cordura_actualizada.is_connected(actualizar_cordura):
			jugador.cordura_actualizada.connect(actualizar_cordura)

		actualizar_cordura(jugador.cordura_actual, jugador.cordura_maxima)
	else:
		push_error("No se encontro al jugador en el grupo jugador.")


func actualizar_cordura(cantidad: float, _maxima: float = 10.0) -> void:
	cordura_actual = clampi(int(cantidad), 0, CORDURA_MAXIMA)

	var animacion: String = "Cordura" if cordura_actual == 0 else "Cordura_" + str(cordura_actual)

	if sprite_frames and sprite_frames.has_animation(animacion):
		play(animacion)
	else:
		push_warning("No existe la animacion: " + animacion)
