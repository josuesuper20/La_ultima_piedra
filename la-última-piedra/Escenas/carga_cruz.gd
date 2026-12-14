extends AnimatedSprite2D

var carga_actual: int = 5
const CARGA_MAXIMA: int = 5


func _ready() -> void:
	visible = true
	await get_tree().process_frame
	var jugador = get_tree().get_first_node_in_group("jugador")

	if jugador:
		if jugador.has_signal("carga_cruz_actualizada") and not jugador.carga_cruz_actualizada.is_connected(actualizar_carga):
			jugador.carga_cruz_actualizada.connect(actualizar_carga)

		if "carga_cruz_actual" in jugador and "carga_cruz_maxima" in jugador:
			actualizar_carga(jugador.carga_cruz_actual, jugador.carga_cruz_maxima)
	else:
		push_error("No se encontró al jugador en el grupo jugador.")


func actualizar_carga(cantidad: int, _maxima: int = 5) -> void:
	carga_actual = clampi(cantidad, 0, CARGA_MAXIMA)

	var animacion: String = "Cruz_carga" if carga_actual == 0 else "Cruz_carga_" + str(carga_actual)

	if sprite_frames and sprite_frames.has_animation(animacion):
		play(animacion)
	else:
		push_warning("No existe la animación: " + animacion)
