
extends HBoxContainer

var Jugador: CharacterBody2D
var Celdas: Array[TextureRect] = []


func _ready() -> void:

	# Obtener las seis celdas existentes
	var Contenedor = $HBoxContainer

	for Celda in Contenedor.get_children():
		if Celda is TextureRect:
			Celdas.append(Celda)

	# Buscar a Cantuña
	await get_tree().process_frame

	Jugador = get_tree().get_first_node_in_group("jugador")

	if Jugador == null:
		push_error("No se encontró a Cantuña")
		return

	# Conectar señal
	if not Jugador.vida_actualizada.is_connected(Actualizar_barra):
		Jugador.vida_actualizada.connect(Actualizar_barra)

	print("HUD conectado correctamente")

	# Actualizar vida inicial
	Actualizar_barra(Jugador.vida, Jugador.vida_maxima)


func Actualizar_barra(Vida_actual: int, Vida_maxima: int) -> void:

	print("Vida del HUD: ", Vida_actual, "/", Vida_maxima)

	# Agregar celdas si aumenta la vida máxima
	while Celdas.size() < Vida_maxima:

		var Nueva_celda = TextureRect.new()

		Nueva_celda.texture = Celdas[0].texture
		Nueva_celda.expand_mode = TextureRect.EXPAND_KEEP_SIZE
		Nueva_celda.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

		$HBoxContainer.add_child(Nueva_celda)
		Celdas.append(Nueva_celda)

	# Mostrar u ocultar según la vida actual
	for i in range(Celdas.size()):
		Celdas[i].visible = i < Vida_actual

	# Eliminar celdas sobrantes si disminuye la vida máxima
	while Celdas.size() > Vida_maxima:
		var Celda = Celdas.pop_back()
		Celda.queue_free()
