extends Node2D

@export var ruta_cantuna: NodePath = NodePath("Cantuna")
@export var ruta_mapa: NodePath = NodePath("Sprite2D")
@export var ruta_zona_cementerio: NodePath = NodePath("ZonaCementerio")
@export var ruta_cinematica: NodePath = NodePath("CinematicaPrePelea")
@export var ruta_dama_tapada: NodePath = NodePath("Dama_tapada")
@export var ruta_pantalla_muerte: NodePath = NodePath("PantallaMuerteLayer")

@export var limitar_camara_al_mapa: bool = true
@export var margen_camara: Vector2 = Vector2.ZERO

@export_file("*.tscn") var escena_pelea_al_terminar: String = "res://escenario_acto_3.tscn"

@export var tiempo_por_dialogo: float = 3.5
@export var duracion_fundido: float = 0.30

@export var imagenes_inicio: Array[Texture2D] = []
@export_multiline var textos_inicio: Array[String] = [
	"Cantuña: Ese demonio de los Llanganates casi me arranca la vida... Qué calor sofocante hace en este puerto.",
	"Cantuña: Me tiemblan las manos y la garganta me arde. Necesito algo para calmar este temblor antes de seguir.",
	"A un lado de la barra, un marinero rudo de aspecto curtido lo observa con gesto de advertencia mientras limpia un vaso.",
	"Marinero: Oye, forastero... no te pases con ese aguardiente. Últimamente han desaparecido varios hombres por estos callejones de noche, y no conviene andar con la cabeza nublada.",
	"Cantuña: Lo agradezco, amigo... pero vengo reventado y con un calor que quema. Solo un poco para asentar el cuerpo.",
	"Marinero: Tú verás... pero si sales mareado, la noche aquí cobra caro.",
	"Cantuña: La cabeza me da vueltas... tengo que salir a tomar aire antes de que se me nuble todo.",
	"Dama: Tan lejos de tu sierra, pobre albañil... ¿qué hace un hombre tan cansado solo en estas calles?",
	"Cantuña: ¿Quién... quién habla? Ese perfume... me marea, pero no puedo dejar de mirarte...",
	"Dama: Ven, sígueme por donde la brisa es más fresca... no dejes que la noche te alcance aquí.",
	"Cantuña: Espera... no vayas tan rápido... ¿hacia dónde me llevas?"
]

@export var imagenes_cementerio: Array[Texture2D] = []
@export_multiline var textos_cementerio: Array[String] = [
	"Cantuña: Ese aroma... espera. ¡Esto no es el puerto... son las rejas del cementerio!",
	"Dama: Mírame, Cantuña.",
	"Dama: ¿Temías a la noche, Cantuña? Mira bien... no hay nada que temer aquí.",
	"Cantuña: Qué... qué hermosa eres. El perfume y la noche casi me hacen dudar...",
	"Cantuña: ¡¿Qué...?! Me arden los ojos... ¡No, esto no es real!",
	"Dama: ¡La ilusión terminó, albañil! ¡Aquí descansan los necios que creyeron poder engañar a la noche!",
	"Cantuña: ¡Aléjate, espectro! ¡No perderé la cabeza aquí!",
	"Cantuña: ¡Por mi Cruz... no me llevarás contigo!"
]

@onready var cantuna: Node = get_node_or_null(ruta_cantuna)
@onready var mapa_sprite: Sprite2D = get_node_or_null(ruta_mapa) as Sprite2D
@onready var zona_cementerio: Area2D = get_node_or_null(ruta_zona_cementerio) as Area2D
@onready var cinematica: Node = get_node_or_null(ruta_cinematica)
@onready var dama_tapada: Node = get_node_or_null(ruta_dama_tapada)
@onready var pantalla_muerte: Node = get_node_or_null(ruta_pantalla_muerte)

var _ya_activo_cementerio: bool = false
var _reproduciendo_secuencia: bool = false


func _ready() -> void:
	if cantuna == null:
		cantuna = get_tree().get_first_node_in_group("jugador")

	if mapa_sprite == null:
		mapa_sprite = get_node_or_null("Sprite2D") as Sprite2D

	if cinematica == null:
		cinematica = find_child("CinematicaPrePelea", true, false)

	if pantalla_muerte == null:
		pantalla_muerte = find_child("*Muerte*", true, false)

	if limitar_camara_al_mapa:
		_configurar_limites_camara()

	_preparar_pantalla_muerte()

	if zona_cementerio != null and not zona_cementerio.body_entered.is_connected(_on_zona_cementerio_body_entered):
		zona_cementerio.body_entered.connect(_on_zona_cementerio_body_entered)

	await get_tree().process_frame
	if not is_inside_tree():
		return

	if cinematica == null:
		push_warning("EscenarioGuayaquil: no se encontró el nodo CinematicaPrePelea.")
		return

	_bloquear_jugador(true)
	await _reproducir_parte(imagenes_inicio, textos_inicio)
	_bloquear_jugador(false)


func _buscar_camara(raiz: Node) -> Camera2D:
	if raiz == null:
		return null
	if raiz is Camera2D:
		return raiz as Camera2D
	for hijo in raiz.get_children():
		var encontrada := _buscar_camara(hijo)
		if encontrada != null:
			return encontrada
	return null


func _configurar_limites_camara() -> void:
	var camara: Camera2D = _buscar_camara(cantuna)
	if camara == null and get_viewport() != null:
		camara = get_viewport().get_camera_2d()

	if camara == null or mapa_sprite == null or mapa_sprite.texture == null:
		return

	var tam_tex: Vector2 = mapa_sprite.region_rect.size if mapa_sprite.region_enabled else mapa_sprite.texture.get_size()
	var esquina_sup_izq_local: Vector2 = (-tam_tex * 0.5 + mapa_sprite.offset) if mapa_sprite.centered else mapa_sprite.offset
	var esquina_inf_der_local: Vector2 = esquina_sup_izq_local + tam_tex

	var p1: Vector2 = mapa_sprite.to_global(esquina_sup_izq_local)
	var p2: Vector2 = mapa_sprite.to_global(esquina_inf_der_local)

	var izq: float = min(p1.x, p2.x) + margen_camara.x
	var der: float = max(p1.x, p2.x) - margen_camara.x
	var arr: float = min(p1.y, p2.y) + margen_camara.y
	var aba: float = max(p1.y, p2.y) - margen_camara.y

	if get_viewport() != null:
		var zoom_seguro := Vector2(max(0.01, camara.zoom.x), max(0.01, camara.zoom.y))
		var vista_real: Vector2 = get_viewport().get_visible_rect().size / zoom_seguro
		if (der - izq) < vista_real.x:
			var centro_x: float = (izq + der) * 0.5
			izq = centro_x - vista_real.x * 0.5
			der = centro_x + vista_real.x * 0.5
		if (aba - arr) < vista_real.y:
			var centro_y: float = (arr + aba) * 0.5
			arr = centro_y - vista_real.y * 0.5
			aba = centro_y + vista_real.y * 0.5

	camara.limit_left = int(round(izq))
	camara.limit_right = int(round(der))
	camara.limit_top = int(round(arr))
	camara.limit_bottom = int(round(aba))
	camara.limit_smoothed = true
	camara.reset_smoothing()


func _preparar_pantalla_muerte() -> void:
	if cinematica != null and is_instance_valid(cinematica):
		var fondo_cin := cinematica.get_node_or_null("FondoNegro")
		if fondo_cin != null:
			fondo_cin.name = "FondoNegroCinematica"

	if pantalla_muerte == null or not is_instance_valid(pantalla_muerte):
		pantalla_muerte = _crear_pantalla_muerte_por_defecto()

	if pantalla_muerte != null and is_instance_valid(pantalla_muerte):
		pantalla_muerte.add_to_group("pantalla_muerte")
		if pantalla_muerte is CanvasLayer:
			(pantalla_muerte as CanvasLayer).visible = true
			(pantalla_muerte as CanvasLayer).layer = 10
		elif pantalla_muerte is CanvasItem:
			(pantalla_muerte as CanvasItem).visible = true

		var fondo := pantalla_muerte.find_child("FondoNegro", true, false) as CanvasItem
		var texto_alma := pantalla_muerte.find_child("TextoAlma", true, false) as CanvasItem
		var texto_muerte := pantalla_muerte.find_child("TextoMuerte", true, false) as CanvasItem

		if fondo != null:
			fondo.visible = false
			fondo.modulate = Color(1.0, 1.0, 1.0, 0.0)
		if texto_alma != null:
			texto_alma.visible = false
			texto_alma.modulate = Color.WHITE
		if texto_muerte != null:
			texto_muerte.visible = false
			texto_muerte.modulate = Color.WHITE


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


func _on_zona_cementerio_body_entered(body: Node) -> void:
	if _ya_activo_cementerio or _reproduciendo_secuencia:
		return
	if body != cantuna and not body.is_in_group("jugador"):
		return

	_ya_activo_cementerio = true
	_bloquear_jugador(true)
	await _reproducir_parte(imagenes_cementerio, textos_cementerio)
	_iniciar_encuentro_final()


func _bloquear_jugador(bloquear: bool) -> void:
	if cantuna != null and is_instance_valid(cantuna):
		if "en_cinematica" in cantuna:
			cantuna.en_cinematica = bloquear
		if bloquear and "velocity" in cantuna:
			cantuna.velocity = Vector2.ZERO


func _reproducir_parte(imgs: Array[Texture2D], lineas: Array[String]) -> void:
	if not is_inside_tree():
		return
	if cinematica == null or not is_instance_valid(cinematica):
		return
	if not cinematica.has_method("ejecutar_secuencia"):
		push_warning("EscenarioGuayaquil: CinematicaPrePelea no tiene el método ejecutar_secuencia.")
		return

	_reproduciendo_secuencia = true
	await cinematica.ejecutar_secuencia(imgs, lineas, tiempo_por_dialogo, duracion_fundido, false, false)
	_reproduciendo_secuencia = false


func _guardar_estado_cantuna() -> void:
	var arbol := get_tree()
	if arbol == null or cantuna == null or not is_instance_valid(cantuna):
		return

	if "lleva_cruz" in cantuna:
		arbol.set_meta("cantuna_lleva_cruz", bool(cantuna.lleva_cruz))
	if "carga_cruz_actual" in cantuna:
		arbol.set_meta("cantuna_carga_cruz", int(cantuna.carga_cruz_actual))
	if "cordura_actual" in cantuna:
		arbol.set_meta("cantuna_cordura_actual", float(cantuna.cordura_actual))
	if "cordura_activa" in cantuna:
		arbol.set_meta("cantuna_cordura_activa", bool(cantuna.cordura_activa))


func _iniciar_encuentro_final() -> void:
	if not is_inside_tree():
		return

	_bloquear_jugador(false)
	_guardar_estado_cantuna()

	if escena_pelea_al_terminar.strip_edges() != "":
		get_tree().change_scene_to_file(escena_pelea_al_terminar)
		return

	if cantuna != null and is_instance_valid(cantuna) and cantuna.has_method("activar_cordura"):
		cantuna.activar_cordura()

	if dama_tapada == null:
		dama_tapada = find_child("*Dama*", true, false)

	if dama_tapada != null and is_instance_valid(dama_tapada):
		if dama_tapada.has_method("transformar"):
			dama_tapada.transformar()
		if dama_tapada.has_method("iniciar_pelea"):
			dama_tapada.iniciar_pelea()
