
extends CanvasLayer

@export var ruta_diablo: NodePath
@export var ruta_cantuna: NodePath
@export var margen_superior: float = 20.0

@onready var barra: Control = $Barra
@onready var fondo: TextureRect = $Barra/Fondo
@onready var contenedor_celdas: Control = $Barra/Celdas

var diablo: Node = null
var cantuna: Node = null
var celdas: Array[ColorRect] = []


func _ready() -> void:
	layer = 100
	barra.hide()

	# Guardar las 20 celdas.
	for i in range(1, 21):
		var celda := contenedor_celdas.get_node_or_null("Vida" + str(i)) as ColorRect

		if celda:
			celdas.append(celda)
		else:
			push_warning("No se encontró Vida" + str(i))

	# Buscar al Diablo.
	if ruta_diablo.is_empty():
		push_error("Asigna la ruta del Diablo en el Inspector.")
		return

	diablo = get_node_or_null(ruta_diablo)

	if not is_instance_valid(diablo):
		push_error("No se encontró al Diablo.")
		return

	# Conectar señales del Diablo.
	if diablo.has_signal("pelea_iniciada"):
		if not diablo.pelea_iniciada.is_connected(_mostrar_barra):
			diablo.pelea_iniciada.connect(_mostrar_barra)

	if diablo.has_signal("vida_actualizada"):
		if not diablo.vida_actualizada.is_connected(_actualizar_vida):
			diablo.vida_actualizada.connect(_actualizar_vida)

	if diablo.has_signal("jefe_derrotado"):
		if not diablo.jefe_derrotado.is_connected(_ocultar_barra):
			diablo.jefe_derrotado.connect(_ocultar_barra)

	# Buscar a Cantuña.
	if not ruta_cantuna.is_empty():
		cantuna = get_node_or_null(ruta_cantuna)


func _process(_delta: float) -> void:
	if not is_instance_valid(cantuna):
		return

	if cantuna.get("esta_muerto") == true:
		_ocultar_barra()


func _colocar_barra() -> void:
	var ancho_pantalla: float = get_viewport().get_visible_rect().size.x

	barra.set_anchors_preset(Control.PRESET_TOP_LEFT)
	barra.position = Vector2(
		(ancho_pantalla - barra.size.x) / 2.0,
		margen_superior
	)


func _mostrar_barra() -> void:
	if not is_instance_valid(diablo):
		return

	_colocar_barra()
	barra.show()
	_actualizar_vida(diablo.vida, diablo.vida_maxima)


func _actualizar_vida(vida_actual: int, _vida_maxima: int) -> void:
	for i in range(celdas.size()):
		celdas[i].visible = i < vida_actual


func _ocultar_barra() -> void:
	barra.hide()


func ocultar_barra() -> void:
	_ocultar_barra()
