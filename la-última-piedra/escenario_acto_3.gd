extends Node2D

@export var ruta_cantuna: NodePath = NodePath("Cantuna")
@export var ruta_dama_tapada: NodePath = NodePath("Dama_tapada")
@export var ruta_spawn_jugador: NodePath = NodePath("SpawnJugador")
@export var ruta_hud_jefa: NodePath = NodePath("HUBJefa")
@export var ruta_pantalla_muerte: NodePath = NodePath("PantallaMuerteLayer")
@export var activar_pelea_al_entrar: bool = true
@export var activar_cordura_al_entrar: bool = true

@onready var cantuna: Node = get_node_or_null(ruta_cantuna)
@onready var dama_tapada: Node = get_node_or_null(ruta_dama_tapada)
@onready var spawn_jugador: Node2D = get_node_or_null(ruta_spawn_jugador) as Node2D
@onready var hud_jefa: Node = get_node_or_null(ruta_hud_jefa)
@onready var pantalla_muerte: Node = get_node_or_null(ruta_pantalla_muerte)

var _segmentos_jefa: Array[CanvasItem] = []


func _ready() -> void:
	if cantuna == null:
		cantuna = get_tree().get_first_node_in_group("jugador")

	if dama_tapada == null:
		dama_tapada = find_child("*Dama*", true, false)

	if hud_jefa == null:
		hud_jefa = find_child("*HUB*", true, false)

	_preparar_pantalla_muerte()
	_recolectar_segmentos_jefa()
	_preparar_cantuna()
	_conectar_barras_jefa()

	if activar_pelea_al_entrar:
		_preparar_pelea_dama()


func _preparar_pantalla_muerte() -> void:
	for nodo_viejo in find_children("*Muerte*", "", true, false):
		if nodo_viejo is CanvasLayer or nodo_viejo.name == "PantallaMuerteLayer":
			if nodo_viejo.get_parent() != null:
				nodo_viejo.get_parent().remove_child(nodo_viejo)
			nodo_viejo.queue_free()

	for nodo in find_children("*", "", true, false):
		if nodo.name in ["FondoNegro", "TextoAlma", "TextoMuerte"]:
			nodo.name = String(nodo.name) + "_escenario"

	for capa in find_children("*", "CanvasLayer", true, false):
		if capa is CanvasLayer and (capa as CanvasLayer).layer >= 10:
			(capa as CanvasLayer).layer = 5

	pantalla_muerte = _crear_pantalla_muerte_por_defecto()
	pantalla_muerte.add_to_group("pantalla_muerte")


func _crear_pantalla_muerte_por_defecto() -> CanvasLayer:
	var capa := CanvasLayer.new()
	capa.name = "PantallaMuerteLayer"
	capa.layer = 10
	capa.visible = true
	add_child(capa)

	var fondo := ColorRect.new()
	fondo.name = "FondoNegro"
	fondo.color = Color.BLACK
	fondo.visible = false
	fondo.modulate = Color(1.0, 1.0, 1.0, 0.0)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.add_child(fondo)

	var texto_alma := Label.new()
	texto_alma.name = "TextoAlma"
	texto_alma.text = "Perdiste tu alma"
	texto_alma.visible = false
	texto_alma.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto_alma.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texto_alma.add_theme_font_size_override("font_size", 36)
	texto_alma.add_theme_color_override("font_color", Color.WHITE)
	texto_alma.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.add_child(texto_alma)

	var texto_muerte := Label.new()
	texto_muerte.name = "TextoMuerte"
	texto_muerte.text = "HAS MUERTO"
	texto_muerte.visible = false
	texto_muerte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto_muerte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texto_muerte.add_theme_font_size_override("font_size", 42)
	texto_muerte.add_theme_color_override("font_color", Color.WHITE)
	texto_muerte.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.add_child(texto_muerte)

	return capa


func _buscar_primer_por_clase(raiz: Node, clase_buscada: String) -> Node:
	if raiz == null:
		return null
	for hijo in raiz.get_children():
		if hijo.is_class(clase_buscada):
			return hijo
		var encontrado := _buscar_primer_por_clase(hijo, clase_buscada)
		if encontrado != null:
			return encontrado
	return null


func _recolectar_segmentos_jefa() -> void:
	_segmentos_jefa.clear()
	if hud_jefa == null or not is_instance_valid(hud_jefa):
		return

	var seg_izq := hud_jefa.find_child("*SegmentosIzq*", true, false)
	var seg_der := hud_jefa.find_child("*SegmentosDer*", true, false)

	for contenedor in [seg_izq, seg_der]:
		if contenedor != null:
			for hijo in contenedor.find_children("*", "", true):
				if hijo is CanvasItem and hijo.name.to_lower().contains("seg"):
					_segmentos_jefa.append(hijo as CanvasItem)

	if _segmentos_jefa.is_empty():
		for nodo in hud_jefa.find_children("*", "", true):
			if nodo is CanvasItem and nodo.name.to_lower().contains("seg"):
				_segmentos_jefa.append(nodo as CanvasItem)


func _preparar_cantuna() -> void:
	if cantuna == null or not is_instance_valid(cantuna):
		return

	if "en_cinematica" in cantuna:
		cantuna.en_cinematica = false

	if "velocity" in cantuna:
		cantuna.velocity = Vector2.ZERO

	if spawn_jugador != null and is_instance_valid(spawn_jugador) and cantuna is Node2D:
		(cantuna as Node2D).global_position = spawn_jugador.global_position

	_restaurar_datos_guardados()

	if activar_cordura_al_entrar and cantuna.has_method("activar_cordura"):
		cantuna.activar_cordura()


func _restaurar_datos_guardados() -> void:
	var arbol := get_tree()
	if arbol == null or cantuna == null or not is_instance_valid(cantuna):
		return

	if arbol.has_meta("cantuna_carga_cruz") and "carga_cruz_actual" in cantuna:
		cantuna.carga_cruz_actual = int(arbol.get_meta("cantuna_carga_cruz"))
		if cantuna.has_signal("carga_cruz_actualizada"):
			cantuna.carga_cruz_actualizada.emit(cantuna.carga_cruz_actual, cantuna.carga_cruz_maxima)

	if arbol.has_meta("cantuna_cordura_actual") and "cordura_actual" in cantuna:
		cantuna.cordura_actual = float(arbol.get_meta("cantuna_cordura_actual"))

	if arbol.has_meta("cantuna_cordura_activa") and "cordura_activa" in cantuna:
		cantuna.cordura_activa = bool(arbol.get_meta("cantuna_cordura_activa"))

	if bool(arbol.get_meta("cantuna_lleva_cruz", false)) and "lleva_cruz" in cantuna and not cantuna.lleva_cruz:
		var cruz_escena: Node = null
		for nodo in find_children("*", "", true, false):
			if nodo.has_method("soltar_en"):
				cruz_escena = nodo
				break
		if cruz_escena == null and ResourceLoader.exists("res://cruz_recogible.tscn"):
			var escena_cruz := load("res://cruz_recogible.tscn") as PackedScene
			if escena_cruz != null:
				cruz_escena = escena_cruz.instantiate()
				add_child(cruz_escena)
		if cruz_escena != null and is_instance_valid(cruz_escena):
			cruz_escena.visible = false
			if cruz_escena is Area2D:
				cruz_escena.set_deferred("monitoring", false)
			for hijo in cruz_escena.get_children():
				if hijo is CollisionShape2D or hijo is CollisionPolygon2D:
					hijo.set_deferred("disabled", true)
		if cantuna.has_method("recoger_cruz"):
			cantuna.recoger_cruz(cruz_escena, false)


func _conectar_barras_jefa() -> void:
	if dama_tapada != null and is_instance_valid(dama_tapada):
		if dama_tapada.has_signal("vida_cambiada") and not dama_tapada.vida_cambiada.is_connected(_on_vida_jefa_cambiada):
			dama_tapada.vida_cambiada.connect(_on_vida_jefa_cambiada)

		var v_act: int = int(dama_tapada.get("vida_actual")) if "vida_actual" in dama_tapada else 20
		var v_max: int = int(dama_tapada.get("vida_maxima")) if "vida_maxima" in dama_tapada else 20
		_on_vida_jefa_cambiada(v_act, v_max)


func _on_vida_jefa_cambiada(vida_actual: int, vida_maxima: int) -> void:
	var max_seguro: int = max(1, vida_maxima)
	var actual_seguro: int = clamp(vida_actual, 0, max_seguro)
	var ratio: float = float(actual_seguro) / float(max_seguro)

	var objetivo: Node = hud_jefa if hud_jefa != null else self
	for nombre_metodo in ["actualizar_vida", "actualizar_vida_jefa", "set_vida", "configurar_vida"]:
		if objetivo.has_method(nombre_metodo):
			objetivo.call(nombre_metodo, actual_seguro, max_seguro)

	var barra := _buscar_primer_por_clase(objetivo, "Range") as Range
	if barra != null:
		barra.max_value = max_seguro
		barra.value = actual_seguro

	if not _segmentos_jefa.is_empty():
		var total_segs: int = _segmentos_jefa.size()
		var segs_visibles: int = int(ceil(ratio * float(total_segs))) if actual_seguro > 0 else 0
		for i in range(total_segs):
			var seg := _segmentos_jefa[i]
			if is_instance_valid(seg):
				seg.visible = i < segs_visibles

	if hud_jefa != null and is_instance_valid(hud_jefa) and hud_jefa is CanvasItem:
		(hud_jefa as CanvasItem).visible = true


func _preparar_pelea_dama() -> void:
	if dama_tapada == null or not is_instance_valid(dama_tapada):
		return

	if hud_jefa != null and is_instance_valid(hud_jefa):
		if hud_jefa.has_method("mostrar_hud"):
			hud_jefa.mostrar_hud()
		elif hud_jefa.has_method("activar"):
			hud_jefa.activar()
		elif hud_jefa is CanvasItem:
			(hud_jefa as CanvasItem).visible = true

	if dama_tapada.has_method("transformar"):
		dama_tapada.transformar()

	if dama_tapada.has_method("iniciar_pelea"):
		dama_tapada.iniciar_pelea()
