
extends CanvasLayer

signal cinematica_terminada

@export var tiempo_por_dialogo: float = 3.5
@export var duracion_fundido: float = 0.30
@export var margen_borde: float = 0.0
@export var mostrar_ayuda_controles: bool = true
@export var permitir_saltar_con_esc: bool = true
@export var nodo_jefa: Node2D

@onready var imagen_rect: TextureRect = get_node_or_null("ImagenCinematica")
@onready var texto_label: Label = _buscar_label_texto()

var _telon_negro: ColorRect = null
var _ayuda_label: Label = null
var _reproduciendo: bool = false
var _avanzar_siguiente: bool = false
var _saltar_todo: bool = false
var _jugador: Node = null
var _capas_hud_previas: Dictionary = {}


var imagenes: Array[Texture2D] = [
	preload("res://animacion/Escena_final/0.jpeg"),
	preload("res://animacion/Escena_final/1.jpeg"),
	preload("res://animacion/Escena_final/2.jpeg"),
	preload("res://animacion/Escena_final/3.jpeg"),
	preload("res://animacion/Escena_final/4.jpeg"),
	preload("res://animacion/Escena_final/5.jpeg"),
	preload("res://animacion/Escena_final/6.jpeg"),
	preload("res://animacion/Escena_final/7.jpeg")
]

var textos: Array[String] = [
	"Cantuña: Logré salir con vida... pero el alba está encima. Si tardo un segundo más, no llego.",
	"Cantuña: ¡Ya amanece...! Tengo que llegar antes de que reclame el trato.",
	"Fraile Endemoniado: ¡Mira tu atrio, Cantuña! Cada muro está en pie y el alba aún no rompe. Tu alma me pertenece.",
	"Fraile Endemoniado: Tu alma me pertenece, albañil. Cumpliste con las reliquias y la obra está lista.",
	"Cantuña: Mira bien tus muros, demonio. Te falta una piedra.",
	"Fraile Endemoniado: ¡Mientes! ¡Mis legiones contaron cada bloque! ¡No falta ni una sola!",
	"Cantuña: ¡Estuvo frente a ti toda la noche, escondida en mi Cruz! ¡El trato está incompleto!",
	"Fraile Endemoniado: ¡Maldito mortal! ¡Si no me das tu alma por el pacto, la arrancaré antes de que salga el sol!"
]


func _buscar_label_texto() -> Label:
	var lbl := get_node_or_null("TextoCinematica") as Label
	if lbl != null:
		return lbl
	for nombre in ["TextoDialogo", "LabelDialogo", "DialogoLabel", "Texto"]:
		var encontrado := find_child(nombre, true, false)
		if encontrado is Label:
			return encontrado as Label
	return null


func _ready() -> void:
	layer = 128
	visible = false
	offset = Vector2.ZERO
	rotation = 0.0
	scale = Vector2.ONE
	follow_viewport_enabled = false

	_configurar_visuales()
	_ocultar_todo_visual()

	if get_viewport() and not get_viewport().size_changed.is_connected(_ajustar_tamano_pantalla):
		get_viewport().size_changed.connect(_ajustar_tamano_pantalla)

	await get_tree().process_frame
	await ejecutar_secuencia(
		imagenes,
		textos,
		tiempo_por_dialogo,
		duracion_fundido,
		false,
		false
	)


func _configurar_visuales() -> void:
	var fondo_viejo := get_node_or_null("FondoNegro") as CanvasItem
	if fondo_viejo != null:
		fondo_viejo.visible = false

	_telon_negro = get_node_or_null("TelonNegroCompleto") as ColorRect
	if _telon_negro == null:
		_telon_negro = ColorRect.new()
		_telon_negro.name = "TelonNegroCompleto"
		add_child(_telon_negro)

	_telon_negro.color = Color(0.0, 0.0, 0.0, 1.0)
	_telon_negro.modulate = Color.WHITE
	_telon_negro.self_modulate = Color.WHITE
	_telon_negro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_telon_negro.position = Vector2(-1000.0, -1000.0)
	_telon_negro.size = Vector2(5000.0, 5000.0)
	move_child(_telon_negro, 0)

	if imagen_rect == null:
		imagen_rect = TextureRect.new()
		imagen_rect.name = "ImagenCinematica"
		add_child(imagen_rect)

	move_child(imagen_rect, 1)
	imagen_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	imagen_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	imagen_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagen_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	imagen_rect.scale = Vector2.ONE
	imagen_rect.rotation = 0.0
	imagen_rect.pivot_offset = Vector2.ZERO
	imagen_rect.set_anchors_preset(Control.PRESET_TOP_LEFT)

	if texto_label == null:
		texto_label = Label.new()
		texto_label.name = "TextoCinematica"
		add_child(texto_label)

	move_child(texto_label, get_child_count() - 1)
	texto_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texto_label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	texto_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texto_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto_label.add_theme_font_size_override("font_size", 18)
	texto_label.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 1.0))
	texto_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	texto_label.add_theme_constant_override("outline_size", 4)

	if mostrar_ayuda_controles:
		_ayuda_label = get_node_or_null("AyudaControles") as Label
		if _ayuda_label == null:
			_ayuda_label = Label.new()
			_ayuda_label.name = "AyudaControles"
			add_child(_ayuda_label)

		_ayuda_label.text = "Clic / Espacio: Siguiente   |   ESC: Saltar"
		_ayuda_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ayuda_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_ayuda_label.add_theme_font_size_override("font_size", 12)
		_ayuda_label.add_theme_color_override("font_color", Color(0.85, 0.82, 0.78, 0.80))
		_ayuda_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
		_ayuda_label.add_theme_constant_override("outline_size", 3)

	_ajustar_tamano_pantalla()


func _ocultar_todo_visual() -> void:
	visible = false
	if is_instance_valid(_telon_negro):
		_telon_negro.visible = false
	if is_instance_valid(imagen_rect):
		imagen_rect.visible = false
	if is_instance_valid(texto_label):
		texto_label.visible = false
	if is_instance_valid(_ayuda_label):
		_ayuda_label.visible = false


func _mostrar_todo_visual() -> void:
	visible = true
	if is_instance_valid(_telon_negro):
		_telon_negro.visible = true
	if is_instance_valid(_ayuda_label) and mostrar_ayuda_controles:
		_ayuda_label.visible = true


func _ajustar_tamano_pantalla() -> void:
	if not get_viewport():
		return

	var tam: Vector2 = get_viewport().get_visible_rect().size

	if is_instance_valid(imagen_rect):
		imagen_rect.scale = Vector2.ONE
		imagen_rect.position = Vector2(margen_borde, margen_borde)
		imagen_rect.size = Vector2(
			max(1.0, tam.x - margen_borde * 2.0),
			max(1.0, tam.y - margen_borde * 2.0)
		)

	if is_instance_valid(texto_label):
		var ancho_texto: float = max(200.0, tam.x - 120.0)
		var alto_texto: float = 95.0
		texto_label.position = Vector2((tam.x - ancho_texto) * 0.5, tam.y - alto_texto - 42.0)
		texto_label.size = Vector2(ancho_texto, alto_texto)

	if is_instance_valid(_ayuda_label):
		_ayuda_label.position = Vector2(tam.x - 310.0, tam.y - 30.0)
		_ayuda_label.size = Vector2(296.0, 22.0)


func _ocultar_hud(ocultar: bool) -> void:
	var raiz := get_parent()
	if raiz == null:
		return

	if ocultar:
		_capas_hud_previas.clear()
		for nodo in raiz.find_children("*", "CanvasLayer", true, false):
			if nodo != self and nodo is CanvasLayer:
				_capas_hud_previas[nodo] = nodo.visible
				nodo.visible = false
	else:
		for capa in _capas_hud_previas.keys():
			if is_instance_valid(capa):
				capa.visible = _capas_hud_previas[capa]
		_capas_hud_previas.clear()


func _bloquear_jugador(bloquear: bool) -> void:
	if _jugador == null or not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("jugador")

	if _jugador and is_instance_valid(_jugador):
		if "en_cinematica" in _jugador:
			_jugador.en_cinematica = bloquear
		if bloquear and "velocity" in _jugador:
			_jugador.velocity = Vector2.ZERO


func _esperar_paso(duracion_paso: float) -> void:
	var t_espera: float = 0.0
	while t_espera < duracion_paso and not _avanzar_siguiente and not _saltar_todo and is_inside_tree():
		await get_tree().process_frame
		t_espera += get_process_delta_time()
	_avanzar_siguiente = false
	if is_inside_tree():
		await get_tree().process_frame


# Reproduce una lista de fotos y textos de forma sincronizada.
# Si hay más textos que fotos, reparte los textos entre las fotos en orden.
func ejecutar_secuencia(
	lista_imagenes: Array[Texture2D],
	lista_textos: Array[String],
	duracion_paso: float = 3.5,
	fundido: float = 0.30,
	iniciar_pelea_al_final: bool = false,
	borrar_al_final: bool = false
) -> void:
	if not is_inside_tree():
		return

	_configurar_visuales()
	_mostrar_todo_visual()
	_ocultar_hud(true)
	_bloquear_jugador(true)

	_reproduciendo = true
	_avanzar_siguiente = false
	_saltar_todo = false

	var total_imgs: int = lista_imagenes.size()
	if total_imgs == 0:
		for linea in lista_textos:
			if _saltar_todo or not is_inside_tree():
				break
			if is_instance_valid(texto_label):
				texto_label.text = linea
				texto_label.visible = linea.strip_edges() != ""
				texto_label.modulate.a = 1.0
			await _esperar_paso(duracion_paso)
	else:
		for i in range(total_imgs):
			if _saltar_todo or not is_inside_tree():
				break

			var tex: Texture2D = lista_imagenes[i]
			if tex == null:
				continue

			var inicio_t: int = int(floor(float(i * lista_textos.size()) / float(total_imgs)))
			var fin_t: int = int(floor(float((i + 1) * lista_textos.size()) / float(total_imgs)))
			if i == total_imgs - 1:
				fin_t = lista_textos.size()

			var lineas_img: Array[String] = []
			for idx in range(inicio_t, min(fin_t, lista_textos.size())):
				lineas_img.append(lista_textos[idx])

			_ajustar_tamano_pantalla()
			_avanzar_siguiente = false
			imagen_rect.texture = tex
			imagen_rect.visible = true
			imagen_rect.modulate.a = 0.0

			var primer_texto: String = lineas_img[0] if not lineas_img.is_empty() else ""
			if is_instance_valid(texto_label):
				if primer_texto.strip_edges() != "":
					texto_label.text = primer_texto
					texto_label.visible = true
					texto_label.modulate.a = 0.0
				else:
					texto_label.text = ""
					texto_label.visible = false

			var t_fade: float = 0.0
			while t_fade < fundido and not _avanzar_siguiente and not _saltar_todo and is_inside_tree():
				await get_tree().process_frame
				t_fade += get_process_delta_time()
				var alfa: float = clamp(t_fade / max(0.01, fundido), 0.0, 1.0)
				imagen_rect.modulate.a = alfa
				if is_instance_valid(texto_label) and texto_label.visible:
					texto_label.modulate.a = alfa

			if not is_inside_tree():
				return

			imagen_rect.modulate.a = 1.0
			if is_instance_valid(texto_label) and texto_label.visible:
				texto_label.modulate.a = 1.0

			if _avanzar_siguiente:
				_avanzar_siguiente = false
				await get_tree().process_frame
			else:
				await _esperar_paso(duracion_paso)

			for d in range(1, lineas_img.size()):
				if _saltar_todo or not is_inside_tree():
					break
				var linea_sig: String = lineas_img[d]
				if is_instance_valid(texto_label):
					texto_label.text = linea_sig
					texto_label.visible = linea_sig.strip_edges() != ""
					texto_label.modulate.a = 1.0
				await _esperar_paso(duracion_paso)

	_reproduciendo = false
	_ocultar_todo_visual()
	_ocultar_hud(false)
	_bloquear_jugador(false)

	if iniciar_pelea_al_final:
		_iniciar_combate()

	emit_signal("cinematica_terminada")

	if borrar_al_final and is_inside_tree():
		queue_free()


func _iniciar_combate() -> void:
	if not is_inside_tree():
		return
	_bloquear_jugador(false)

	if _jugador and is_instance_valid(_jugador) and _jugador.has_method("activar_cordura"):
		_jugador.activar_cordura()

	var jefa: Node = nodo_jefa
	if jefa == null and get_parent() != null:
		jefa = get_parent().find_child("*Dama*", true, false)

	if jefa != null and is_instance_valid(jefa) and jefa.has_method("iniciar_pelea"):
		jefa.iniciar_pelea()


func _input(event: InputEvent) -> void:
	if not _reproduciendo:
		return

	if permitir_saltar_con_esc and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_saltar_todo = true
		get_viewport().set_input_as_handled()
		return

	var es_clic: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var es_tecla: bool = event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER)

	if es_clic or es_tecla:
		_avanzar_siguiente = true
		get_viewport().set_input_as_handled()
