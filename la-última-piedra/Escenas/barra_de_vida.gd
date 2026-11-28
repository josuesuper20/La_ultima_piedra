

extends HBoxContainer

@export var Escena_celda: PackedScene

var Jugador: CharacterBody2D


func _ready() -> void:
	Jugador = get_tree().get_first_node_in_group("jugador")

	if Jugador == null:
		push_error("No se encontró al jugador en el grupo jugador")
		return

	Jugador.vida_actualizada.connect(Actualizar_barra)

	Actualizar_barra(Jugador.vida, Jugador.vida_maxima)


func Actualizar_barra(Vida_actual: int, Vida_maxima: int) -> void:
	if Escena_celda == null:
		push_error("No has asignado Escena_celda en el Inspector")
		return

	for Celda in get_children():
		Celda.queue_free()

	for i in range(Vida_maxima):
		var Nueva_celda = Escena_celda.instantiate()
		add_child(Nueva_celda)

		Nueva_celda.visible = i < Vida_actual
