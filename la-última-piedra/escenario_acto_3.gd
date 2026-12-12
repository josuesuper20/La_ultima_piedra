extends Node2D

@onready var dama_tapada: CharacterBody2D = get_node_or_null("Dama_tapada")
@onready var seg_izq: HBoxContainer = get_node_or_null("HUBJefa/BarraFondo/SegmentosIzq")
@onready var seg_der: HBoxContainer = get_node_or_null("HUBJefa/BarraFondo/SegmentosDer")

var _todos_los_segmentos: Array[CanvasItem] = []

func _ready() -> void:
	_recolectar_segmentos()

	if dama_tapada != null:
		if dama_tapada.has_signal("vida_cambiada") and not dama_tapada.vida_cambiada.is_connected(_actualizar_barra):
			dama_tapada.vida_cambiada.connect(_actualizar_barra)

		var actual: int = int(dama_tapada.get("vida_actual")) if "vida_actual" in dama_tapada else 20
		var maxima: int = int(dama_tapada.get("vida_maxima")) if "vida_maxima" in dama_tapada else 20
		_actualizar_barra(actual, maxima)
	else:
		_actualizar_barra(20, 20)

func _recolectar_segmentos() -> void:
	_todos_los_segmentos.clear()
	if seg_izq != null:
		for hijo in seg_izq.get_children():
			if hijo is CanvasItem:
				_todos_los_segmentos.append(hijo)
	if seg_der != null:
		for hijo in seg_der.get_children():
			if hijo is CanvasItem:
				_todos_los_segmentos.append(hijo)

func _actualizar_barra(vida_actual: int, vida_maxima: int) -> void:
	var total := _todos_los_segmentos.size()
	if total == 0:
		return

	var maxima_segura: int = max(1, vida_maxima)
	var vidas_restantes := clampi(vida_actual, 0, maxima_segura)
	var visibles := int(ceil((float(vidas_restantes) / float(maxima_segura)) * float(total)))

	for i in range(total):
		if is_instance_valid(_todos_los_segmentos[i]):
			_todos_los_segmentos[i].visible = i < visibles
