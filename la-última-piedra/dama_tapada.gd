extends CharacterBody2D

signal vida_cambiada(vida_actual: int, vida_maxima: int)
signal derrotada

enum EstadoPatron {
	GARRAS_INICIAL,
	PERSEGUIR,
	ATAQUE_TURNO,
	DESCANSO
}

@export var iniciar_al_empezar: bool = true
@export var velocidad: float = 105.0
@export var velocidad_sin_transformar: float = 35.0
@export var vida_maxima: int = 20

# Configuración ataque de garras en franja (360° hacia el jugador)
@export var dano_garras: int = 1
@export var fuerza_empuje: float = 175.0
@export var largo_franja_garras: float = 340.0
@export var ancho_franja_garras: float = 56.0
@export var tiempo_aviso_garras: float = 0.68
@export var duracion_rasguno: float = 0.55
@export var velocidad_anim_garra: float = 0.55
@export var escala_garra: Vector2 = Vector2(0.55, 0.55)
@export var offset_garra: Vector2 = Vector2.ZERO

# Configuración ataque de humo en franja (360° hacia el jugador)
@export var dano_humo: int = 1
@export var fuerza_empuje_humo: float = 95.0
@export var duracion_emborrachera: float = 3.5
@export var largo_franja_humo: float = 340.0
@export var ancho_franja_humo: float = 68.0
@export var tiempo_aviso_humo: float = 0.72
@export var duracion_efecto_humo: float = 0.75
@export var escena_nube_humo: PackedScene

# Configuración ataque de salto + onda expansiva circular
@export var dano_salto: int = 1
@export var radio_impacto_salto: float = 115.0
@export var fuerza_empuje_salto: float = 340.0
@export var tiempo_salto: float = 0.85
@export var altura_salto: float = 105.0
@export var distancia_anti_campeo: float = 75.0

# Ritmo de persecución y descanso
@export var tiempo_max_persecucion: float = 0.95
@export var tiempo_descanso: float = 0.42
@export var invertir_dir_x: bool = false

# Secuencia cíclica después del ataque inicial
@export var patron_ataques: Array[String] = ["garra", "salto", "humo", "garra"]

@export var prefijo_idle_normal: String = "idle_"
@export var prefijo_idle_esqueleto: String = "sk_idle_"
@export var prefijo_caminar_normal: String = "walk_"
@export var prefijo_caminar_esqueleto: String = "sk_walk_"
@export var prefijo_garra: String = "claw_"
@export var prefijo_humo: String = "smoke_"
@export var prefijo_salto: String = "jump_"

var vida_actual: int
var en_combate: bool = false
var transformada: bool = false
var ejecutando_accion: bool = false
var direccion_mirada: Vector2 = Vector2.LEFT
var jugador: Node2D = null

var _indice_patron: int = 0
var _estado: EstadoPatron = EstadoPatron.GARRAS_INICIAL
var _timer_estado: float = 0.0
var _escala_base_anim: Vector2 = Vector2.ONE
var _offset_base_anim: Vector2 = Vector2.ZERO
var _pos_base_anim: Vector2 = Vector2.ZERO
var _nodos_temporales: Array[Node] = []

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var hitbox_garras: Area2D = get_node_or_null("HitboxGarras")
@onready var punto_humo: Marker2D = get_node_or_null("PuntoHumo")
@onready var sfx: AudioStreamPlayer2D = get_node_or_null("SFX")


func _ready() -> void:
	if get_tree() and get_tree().has_meta("reiniciando_escena"):
		get_tree().set_meta("reiniciando_escena", false)

	vida_actual = vida_maxima

	if anim != null:
		_escala_base_anim = anim.scale
		_offset_base_anim = anim.offset
		_pos_base_anim = anim.position

	if hitbox_garras != null:
		hitbox_garras.monitoring = false

	_buscar_jugador()
	_apuntar_al_jugador()
	reproducir_idle()
	emit_signal("vida_cambiada", vida_actual, vida_maxima)

	if iniciar_al_empezar:
		iniciar_pelea()


func _debe_abortar() -> bool:
	if not is_inside_tree():
		return true
	var arbol := get_tree()
	if arbol == null:
		return true
	if arbol.has_meta("reiniciando_escena") and arbol.get_meta("reiniciando_escena", false):
		return true
	return false


func _registrar_temporal(nodo: Node) -> void:
	if nodo != null and is_instance_valid(nodo):
		_nodos_temporales.append(nodo)


func _limpiar_temporales() -> void:
	for nodo in _nodos_temporales:
		if is_instance_valid(nodo):
			nodo.queue_free()
	_nodos_temporales.clear()


func _esperar_frame() -> bool:
	if _debe_abortar():
		return false
	await get_tree().process_frame
	return not _debe_abortar()


func _esperar_physics_frame() -> bool:
	if _debe_abortar():
		return false
	await get_tree().physics_frame
	return not _debe_abortar()


func _exit_tree() -> void:
	set_process(false)
	set_physics_process(false)
	_limpiar_temporales()


func _sincronizar_escala_animacion() -> void:
	if anim == null or _debe_abortar():
		return
	if String(anim.animation).begins_with(prefijo_garra):
		anim.scale = _escala_base_anim * escala_garra
		anim.offset = _offset_base_anim + offset_garra
		anim.speed_scale = velocidad_anim_garra
	elif not ejecutando_accion:
		anim.scale = _escala_base_anim
		anim.offset = _offset_base_anim
		anim.position = _pos_base_anim
		anim.speed_scale = 1.0


func _buscar_jugador() -> void:
	if _debe_abortar():
		return
	var jugadores := get_tree().get_nodes_in_group("jugador")
	if jugadores.size() > 0 and jugadores[0] is Node2D:
		jugador = jugadores[0]


func _obtener_direccion_exacta_jugador() -> Vector2:
	if jugador == null or not is_instance_valid(jugador):
		return direccion_mirada
	var diff: Vector2 = jugador.global_position - global_position
	if diff.length_squared() < 0.01:
		return direccion_mirada
	return diff.normalized()


func _apuntar_al_jugador() -> void:
	if jugador == null or not is_instance_valid(jugador):
		return
	var diff: Vector2 = jugador.global_position - global_position
	if diff.length_squared() < 0.01:
		return
	actualizar_direccion(diff)


func iniciar_pelea() -> void:
	transformada = true
	en_combate = true
	ejecutando_accion = false
	_indice_patron = 0
	_estado = EstadoPatron.GARRAS_INICIAL
	_buscar_jugador()
	_apuntar_al_jugador()
	emit_signal("vida_cambiada", vida_actual, vida_maxima)


func transformar() -> void:
	transformada = true
	reproducir_idle()


func _physics_process(delta: float) -> void:
	if _debe_abortar():
		return

	_sincronizar_escala_animacion()

	if vida_actual <= 0:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if jugador == null or not is_instance_valid(jugador):
		_buscar_jugador()

	if not transformada or not en_combate:
		velocity = Vector2.ZERO
		_apuntar_al_jugador()
		move_and_slide()
		reproducir_idle()
		return

	if ejecutando_accion:
		return

	if jugador == null or not is_instance_valid(jugador):
		velocity = Vector2.ZERO
		move_and_slide()
		reproducir_idle()
		return

	match _estado:
		EstadoPatron.GARRAS_INICIAL:
			_ejecutar_garra_zona()

		EstadoPatron.PERSEGUIR:
			_timer_estado -= delta
			var hacia_jugador: Vector2 = jugador.global_position - global_position
			var dist: float = hacia_jugador.length()
			actualizar_direccion(hacia_jugador)
			if punto_humo != null:
				punto_humo.position = direccion_mirada * 22.0

			if dist <= distancia_anti_campeo:
				_estado = EstadoPatron.ATAQUE_TURNO
				return

			var tipo_siguiente: String = _obtener_tipo_ataque_actual()
			var largo_objetivo: float = largo_franja_humo if tipo_siguiente == "humo" else largo_franja_garras

			if _timer_estado <= 0.0 or dist <= largo_objetivo * 0.72:
				_estado = EstadoPatron.ATAQUE_TURNO
			else:
				velocity = hacia_jugador.normalized() * velocidad
				move_and_slide()
				reproducir_caminar()

		EstadoPatron.ATAQUE_TURNO:
			var dist_actual: float = (jugador.global_position - global_position).length()
			var tipo: String = _obtener_tipo_ataque_actual()
			if dist_actual <= distancia_anti_campeo and tipo != "salto":
				_ejecutar_salto_area()
			elif tipo == "salto":
				_ejecutar_salto_area()
			elif tipo == "humo":
				_ejecutar_humo_zona()
			else:
				_ejecutar_garra_zona()

		EstadoPatron.DESCANSO:
			velocity = Vector2.ZERO
			move_and_slide()
			reproducir_idle()
			_timer_estado -= delta
			if _timer_estado <= 0.0:
				_indice_patron = (_indice_patron + 1) % max(1, patron_ataques.size())
				var dist_post: float = (jugador.global_position - global_position).length()
				if dist_post <= distancia_anti_campeo:
					_estado = EstadoPatron.ATAQUE_TURNO
				else:
					_estado = EstadoPatron.PERSEGUIR
					_timer_estado = tiempo_max_persecucion


func _obtener_tipo_ataque_actual() -> String:
	if patron_ataques.is_empty():
		return "garra"
	return patron_ataques[_indice_patron % patron_ataques.size()].to_lower()


func actualizar_direccion(vec: Vector2) -> void:
	if vec.length_squared() < 0.01:
		return
	var dx: float = -vec.x if invertir_dir_x else vec.x
	if abs(dx) > abs(vec.y):
		direccion_mirada = Vector2.RIGHT if dx > 0.0 else Vector2.LEFT
	else:
		direccion_mirada = Vector2.DOWN if vec.y > 0.0 else Vector2.UP


func _sufijo_dir() -> String:
	if direccion_mirada == Vector2.DOWN:
		return "down"
	elif direccion_mirada == Vector2.UP:
		return "up"
	elif direccion_mirada == Vector2.LEFT:
		return "left"
	else:
		return "right"


func _reproducir_con_fallback(nombre_preferido: String, respaldo: String = "") -> void:
	if anim == null or anim.sprite_frames == null or _debe_abortar():
		return
	if anim.sprite_frames.has_animation(nombre_preferido):
		if anim.animation != nombre_preferido or not anim.is_playing():
			anim.play(nombre_preferido)
	elif respaldo != "" and anim.sprite_frames.has_animation(respaldo):
		if anim.animation != respaldo or not anim.is_playing():
			anim.play(respaldo)
	_sincronizar_escala_animacion()


func reproducir_idle() -> void:
	var suf: String = _sufijo_dir()
	var prefijo: String = prefijo_idle_esqueleto if transformada else prefijo_idle_normal
	_reproducir_con_fallback(prefijo + suf, ("sk_walk_" if transformada else "walk_") + "down")


func reproducir_caminar() -> void:
	var suf: String = _sufijo_dir()
	var prefijo: String = prefijo_caminar_esqueleto if transformada else prefijo_caminar_normal
	_reproducir_con_fallback(prefijo + suf, ("sk_walk_" if transformada else "walk_") + "down")


func _reproducir_sfx() -> void:
	if sfx != null and sfx.stream != null and not _debe_abortar():
		sfx.play()


func _crear_curva_afilada() -> Curve:
	var curva := Curve.new()
	curva.add_point(Vector2(0.0, 0.12))
	curva.add_point(Vector2(0.45, 1.0))
	curva.add_point(Vector2(1.0, 0.05))
	return curva


func _crear_puntos_circulo(centro: Vector2, radio: float, lados: int = 32, escala_y: float = 1.0) -> PackedVector2Array:
	var puntos := PackedVector2Array()
	for i in range(lados):
		var ang: float = (float(i) / float(lados)) * TAU
		var px: float = centro.x + cos(ang) * radio
		var py: float = centro.y + sin(ang) * radio * escala_y
		puntos.append(Vector2(px, py))
	return puntos


func _crear_poligono_nube_organica(radio: float, lados: int = 14, semilla: float = 0.0) -> PackedVector2Array:
	var puntos := PackedVector2Array()
	for i in range(lados):
		var ang: float = (float(i) / float(lados)) * TAU
		var lobulo: float = 1.0 + 0.22 * sin(ang * 3.0 + semilla) + 0.12 * cos(ang * 5.0 - semilla)
		var px: float = cos(ang) * radio * lobulo
		var py: float = sin(ang) * (radio * 0.78) * lobulo
		puntos.append(Vector2(px, py))
	return puntos


func _generar_estela_fantasma(padre: Node) -> void:
	if anim == null or anim.sprite_frames == null or _debe_abortar() or padre == null or not is_instance_valid(padre):
		return
	var anim_actual: String = String(anim.animation)
	if not anim.sprite_frames.has_animation(anim_actual):
		return
	var tex: Texture2D = anim.sprite_frames.get_frame_texture(anim_actual, anim.frame)
	if tex == null:
		return

	var fantasma := Sprite2D.new()
	fantasma.texture = tex
	fantasma.global_position = anim.global_position
	fantasma.scale = anim.scale
	fantasma.offset = anim.offset
	fantasma.flip_h = anim.flip_h
	fantasma.flip_v = anim.flip_v
	fantasma.z_index = 3
	fantasma.modulate = Color(0.65, 0.25, 0.95, 0.55)
	padre.add_child(fantasma)
	_registrar_temporal(fantasma)

	var tw: Tween = fantasma.create_tween()
	tw.tween_property(fantasma, "modulate:a", 0.0, 0.24)
	tw.tween_callback(fantasma.queue_free)


func _esta_jugador_en_franja(inicio_zona: Vector2, dir_golpe: Vector2, perp: Vector2, largo: float, mitad_ancho: float) -> bool:
	if jugador == null or not is_instance_valid(jugador):
		return false
	var rel: Vector2 = jugador.global_position - inicio_zona
	var dist_adelante: float = rel.dot(dir_golpe)
	var dist_lateral: float = abs(rel.dot(perp))
	return dist_adelante >= -22.0 and dist_adelante <= largo + 12.0 and dist_lateral <= mitad_ancho + 12.0


func _ejecutar_garra_zona() -> void:
	if ejecutando_accion or _debe_abortar():
		return
	ejecutando_accion = true
	velocity = Vector2.ZERO

	_apuntar_al_jugador()
	var dir_golpe: Vector2 = _obtener_direccion_exacta_jugador()
	var perp: Vector2 = Vector2(-dir_golpe.y, dir_golpe.x)
	var inicio_zona: Vector2 = global_position + dir_golpe * 6.0
	var fin_zona: Vector2 = inicio_zona + dir_golpe * largo_franja_garras
	var mitad_ancho: float = ancho_franja_garras * 0.5

	reproducir_idle()

	var padre: Node = get_parent() if get_parent() != null else self
	var aviso := Polygon2D.new()
	aviso.z_index = 2
	aviso.polygon = PackedVector2Array([
		inicio_zona + perp * mitad_ancho,
		fin_zona + perp * mitad_ancho,
		fin_zona - perp * mitad_ancho,
		inicio_zona - perp * mitad_ancho
	])
	aviso.color = Color(0.75, 0.12, 0.35, 0.22)
	padre.add_child(aviso)
	_registrar_temporal(aviso)

	var borde := Line2D.new()
	borde.z_index = 3
	borde.width = 2.0
	borde.default_color = Color(1.0, 0.25, 0.45, 0.85)
	borde.points = PackedVector2Array([
		inicio_zona + perp * mitad_ancho,
		fin_zona + perp * mitad_ancho,
		fin_zona - perp * mitad_ancho,
		inicio_zona - perp * mitad_ancho,
		inicio_zona + perp * mitad_ancho
	])
	padre.add_child(borde)
	_registrar_temporal(borde)

	var tiempo_transcurrido: float = 0.0
	while tiempo_transcurrido < tiempo_aviso_garras:
		if _debe_abortar() or not en_combate or vida_actual <= 0:
			if is_instance_valid(aviso):
				aviso.queue_free()
			if is_instance_valid(borde):
				borde.queue_free()
			if not _debe_abortar():
				reproducir_idle()
			ejecutando_accion = false
			return
		var pulso: float = 0.20 + 0.25 * abs(sin(tiempo_transcurrido * 16.0))
		if is_instance_valid(aviso):
			aviso.color.a = pulso
		if not await _esperar_frame():
			return
		tiempo_transcurrido += get_process_delta_time()

	if is_instance_valid(aviso):
		aviso.queue_free()
	if is_instance_valid(borde):
		borde.queue_free()

	if _debe_abortar():
		ejecutando_accion = false
		return

	_reproducir_con_fallback(prefijo_garra + _sufijo_dir())
	_reproducir_sfx()

	if anim != null:
		anim.position = _pos_base_anim + dir_golpe * 14.0

	var contenedor_rasgunos := Node2D.new()
	contenedor_rasgunos.z_index = 4
	padre.add_child(contenedor_rasgunos)
	_registrar_temporal(contenedor_rasgunos)

	var curva_filo: Curve = _crear_curva_afilada()
	var offsets_garra: Array[float] = [-0.66, -0.22, 0.22, 0.66]
	var lineas_externas: Array[Line2D] = []
	var lineas_nucleo: Array[Line2D] = []

	for idx in range(offsets_garra.size()):
		var ext := Line2D.new()
		ext.width = 11.0
		ext.width_curve = curva_filo
		ext.default_color = Color(0.68, 0.22, 1.0, 0.72)
		ext.joint_mode = Line2D.LINE_JOINT_ROUND
		ext.begin_cap_mode = Line2D.LINE_CAP_ROUND
		ext.end_cap_mode = Line2D.LINE_CAP_ROUND
		contenedor_rasgunos.add_child(ext)
		lineas_externas.append(ext)

		var nuc := Line2D.new()
		nuc.width = 4.5
		nuc.width_curve = curva_filo
		nuc.default_color = Color(1.0, 0.96, 1.0, 0.98)
		nuc.joint_mode = Line2D.LINE_JOINT_ROUND
		nuc.begin_cap_mode = Line2D.LINE_CAP_ROUND
		nuc.end_cap_mode = Line2D.LINE_CAP_ROUND
		contenedor_rasgunos.add_child(nuc)
		lineas_nucleo.append(nuc)

	var chispas: Array[Dictionary] = []
	for c in range(10):
		var frac: float = float(c + 1) / 11.0
		var lat_c: float = sin(float(c) * 2.3) * (mitad_ancho * 0.75)
		var pos_c: Vector2 = inicio_zona + dir_golpe * (largo_franja_garras * frac) + perp * lat_c
		var chispa := Polygon2D.new()
		chispa.polygon = _crear_puntos_circulo(Vector2.ZERO, 3.5, 6)
		chispa.position = pos_c
		chispa.color = Color(0.95, 0.75, 1.0, 0.95)
		contenedor_rasgunos.add_child(chispa)
		chispas.append({
			"nodo": chispa,
			"vel": dir_golpe * (90.0 + float(c % 3) * 45.0) + perp * (lat_c * 1.4)
		})

	if _esta_jugador_en_franja(inicio_zona, dir_golpe, perp, largo_franja_garras, mitad_ancho):
		if jugador.has_method("recibir_dano"):
			jugador.recibir_dano(dano_garras, dir_golpe * fuerza_empuje)

	var t_slash: float = 0.0
	var tiempo_barrido: float = min(0.16, duracion_rasguno * 0.35)
	while t_slash < duracion_rasguno:
		if _debe_abortar() or not en_combate or vida_actual <= 0:
			break
		var dt: float = get_process_delta_time()
		t_slash += dt

		var avance: float = clamp(t_slash / max(0.01, tiempo_barrido), 0.0, 1.0)
		var avance_suave: float = 1.0 - pow(1.0 - avance, 2.0)

		if anim != null:
			var factor_lunge: float = max(0.0, 1.0 - (t_slash / max(0.05, duracion_rasguno * 0.5)))
			anim.position = _pos_base_anim + dir_golpe * (14.0 * factor_lunge)

		for idx in range(offsets_garra.size()):
			var lat_base: float = offsets_garra[idx] * mitad_ancho
			var pts := PackedVector2Array()
			var segmentos: int = 8
			for s in range(segmentos + 1):
				var frac_seg: float = (float(s) / float(segmentos)) * avance_suave
				var arco_garra: float = sin(frac_seg * PI) * (16.0 if idx % 2 == 0 else -12.0)
				var pt: Vector2 = inicio_zona + dir_golpe * (largo_franja_garras * frac_seg) + perp * (lat_base + arco_garra)
				pts.append(pt)
			if is_instance_valid(lineas_externas[idx]):
				lineas_externas[idx].points = pts
			if is_instance_valid(lineas_nucleo[idx]):
				lineas_nucleo[idx].points = pts

		for item in chispas:
			var nodo_c: Polygon2D = item["nodo"]
			if is_instance_valid(nodo_c):
				nodo_c.position += item["vel"] * dt
				nodo_c.scale = Vector2.ONE * max(0.1, 1.0 - (t_slash / duracion_rasguno))

		if t_slash > tiempo_barrido and is_instance_valid(contenedor_rasgunos):
			var fade: float = clamp((t_slash - tiempo_barrido) / max(0.01, duracion_rasguno - tiempo_barrido), 0.0, 1.0)
			contenedor_rasgunos.modulate.a = 1.0 - fade

		if not await _esperar_frame():
			return

	if is_instance_valid(contenedor_rasgunos):
		contenedor_rasgunos.queue_free()

	if _debe_abortar():
		ejecutando_accion = false
		return

	if anim != null:
		anim.position = _pos_base_anim

	reproducir_idle()
	ejecutando_accion = false
	_estado = EstadoPatron.DESCANSO
	_timer_estado = tiempo_descanso


func _ejecutar_humo_zona() -> void:
	if ejecutando_accion or _debe_abortar():
		return
	ejecutando_accion = true
	velocity = Vector2.ZERO

	_apuntar_al_jugador()
	var dir_humo: Vector2 = _obtener_direccion_exacta_jugador()
	var perp: Vector2 = Vector2(-dir_humo.y, dir_humo.x)
	var inicio_zona: Vector2 = global_position + dir_humo * 6.0
	var fin_zona: Vector2 = inicio_zona + dir_humo * largo_franja_humo
	var mitad_ancho: float = ancho_franja_humo * 0.5

	if punto_humo != null:
		punto_humo.position = direccion_mirada * 22.0

	_reproducir_con_fallback(prefijo_humo + _sufijo_dir(), "smoke_down")

	var padre: Node = get_parent() if get_parent() != null else self
	var aviso := Polygon2D.new()
	aviso.z_index = 2
	aviso.polygon = PackedVector2Array([
		inicio_zona + perp * mitad_ancho,
		fin_zona + perp * mitad_ancho,
		fin_zona - perp * mitad_ancho,
		inicio_zona - perp * mitad_ancho
	])
	aviso.color = Color(0.42, 0.14, 0.72, 0.22)
	padre.add_child(aviso)
	_registrar_temporal(aviso)

	var borde := Line2D.new()
	borde.z_index = 3
	borde.width = 2.0
	borde.default_color = Color(0.72, 0.35, 1.0, 0.85)
	borde.points = PackedVector2Array([
		inicio_zona + perp * mitad_ancho,
		fin_zona + perp * mitad_ancho,
		fin_zona - perp * mitad_ancho,
		inicio_zona - perp * mitad_ancho,
		inicio_zona + perp * mitad_ancho
	])
	padre.add_child(borde)
	_registrar_temporal(borde)

	var tiempo_transcurrido: float = 0.0
	while tiempo_transcurrido < tiempo_aviso_humo:
		if _debe_abortar() or not en_combate or vida_actual <= 0:
			if is_instance_valid(aviso):
				aviso.queue_free()
			if is_instance_valid(borde):
				borde.queue_free()
			if not _debe_abortar():
				reproducir_idle()
			ejecutando_accion = false
			return
		var pulso: float = 0.20 + 0.25 * abs(sin(tiempo_transcurrido * 16.0))
		if is_instance_valid(aviso):
			aviso.color.a = pulso
		if not await _esperar_frame():
			return
		tiempo_transcurrido += get_process_delta_time()

	if is_instance_valid(aviso):
		aviso.queue_free()
	if is_instance_valid(borde):
		borde.queue_free()

	if _debe_abortar():
		ejecutando_accion = false
		return

	_reproducir_sfx()
	var contenedor_humo := Node2D.new()
	contenedor_humo.z_index = 4
	padre.add_child(contenedor_humo)
	_registrar_temporal(contenedor_humo)

	var nubes_animadas: Array[Dictionary] = []
	var columnas: int = 8
	for i in range(columnas):
		var frac: float = float(i) / float(columnas - 1)
		var centro_col: Vector2 = inicio_zona.lerp(fin_zona, frac)

		for capa in range(3):
			var signo_lat: float = -1.0 if ((i + capa) % 2 == 0) else 1.0
			var desp_lat: float = signo_lat * (mitad_ancho * (0.15 + 0.22 * float(capa)))
			var pos_base: Vector2 = centro_col + perp * desp_lat
			var radio_nube: float = mitad_ancho * (0.58 + 0.16 * float(capa))

			var puff := Polygon2D.new()
			puff.polygon = _crear_poligono_nube_organica(radio_nube, 14, float(i * 3 + capa))
			puff.position = pos_base
			puff.scale = Vector2.ZERO
			if capa == 0:
				puff.color = Color(0.22, 0.07, 0.38, 0.62)
			elif capa == 1:
				puff.color = Color(0.46, 0.16, 0.74, 0.54)
			else:
				puff.color = Color(0.72, 0.38, 0.96, 0.44)
			contenedor_humo.add_child(puff)

			nubes_animadas.append({
				"nodo": puff,
				"pos_base": pos_base,
				"retraso": frac * 0.18,
				"fase": float(i) * 1.1 + float(capa) * 1.7,
				"vel_giro": (1.6 if capa % 2 == 0 else -1.8)
			})

		if escena_nube_humo != null and i % 2 == 0:
			var humo := escena_nube_humo.instantiate()
			humo.global_position = centro_col
			if "direccion" in humo:
				humo.direccion = dir_humo
			if "velocidad_inicial" in humo:
				humo.velocidad_inicial = 0.0
			padre.add_child(humo)
			_registrar_temporal(humo)

	var esporas: Array[Dictionary] = []
	for e in range(14):
		var f_e: float = float(e) / 13.0
		var pos_e: Vector2 = inicio_zona.lerp(fin_zona, f_e) + perp * (sin(float(e) * 2.1) * mitad_ancho * 0.65)
		var espora := Polygon2D.new()
		espora.polygon = _crear_puntos_circulo(Vector2.ZERO, 2.8, 8)
		espora.position = pos_e
		espora.color = Color(0.92, 0.65, 1.0, 0.9)
		contenedor_humo.add_child(espora)
		esporas.append({
			"nodo": espora,
			"pos_base": pos_e,
			"fase": float(e) * 0.9
		})

	var tiempo_humo: float = 0.0
	while tiempo_humo < duracion_efecto_humo:
		if _debe_abortar() or not en_combate or vida_actual <= 0:
			break
		tiempo_humo += get_process_delta_time()

		if _esta_jugador_en_franja(inicio_zona, dir_humo, perp, largo_franja_humo, mitad_ancho):
			if jugador.has_method("aplicar_emborrachera"):
				jugador.aplicar_emborrachera(duracion_emborrachera)
			if jugador.has_method("recibir_dano"):
				jugador.recibir_dano(dano_humo, dir_humo * fuerza_empuje_humo)

		for nube in nubes_animadas:
			var nodo_n: Polygon2D = nube["nodo"]
			if not is_instance_valid(nodo_n):
				continue
			var t_local: float = max(0.0, tiempo_humo - nube["retraso"])
			var brote: float = clamp(t_local / 0.16, 0.0, 1.0)
			var pulso_tam: float = 1.0 + 0.14 * sin(tiempo_humo * 9.0 + nube["fase"])
			nodo_n.scale = Vector2.ONE * (brote * pulso_tam)
			nodo_n.rotation += nube["vel_giro"] * get_process_delta_time()
			var deriva := Vector2(0.0, -10.0 * brote) + perp * (sin(tiempo_humo * 6.0 + nube["fase"]) * 6.0)
			nodo_n.position = nube["pos_base"] + deriva

		for esp in esporas:
			var nodo_e: Polygon2D = esp["nodo"]
			if is_instance_valid(nodo_e):
				var subida: float = fmod(tiempo_humo * 36.0 + esp["fase"] * 8.0, 26.0)
				nodo_e.position = esp["pos_base"] + Vector2(sin(tiempo_humo * 7.0 + esp["fase"]) * 6.0, -subida)

		var progreso_fade: float = clamp((tiempo_humo - duracion_efecto_humo * 0.55) / max(0.01, duracion_efecto_humo * 0.45), 0.0, 1.0)
		if is_instance_valid(contenedor_humo):
			contenedor_humo.modulate.a = 1.0 - (progreso_fade * 0.85)

		if not await _esperar_frame():
			return

	if is_instance_valid(contenedor_humo):
		contenedor_humo.queue_free()

	if _debe_abortar():
		ejecutando_accion = false
		return

	reproducir_idle()
	ejecutando_accion = false
	_estado = EstadoPatron.DESCANSO
	_timer_estado = tiempo_descanso


func _ejecutar_salto_area() -> void:
	if ejecutando_accion or _debe_abortar():
		return
	ejecutando_accion = true
	velocity = Vector2.ZERO

	_apuntar_al_jugador()
	var origen_salto: Vector2 = global_position
	var destino_salto: Vector2 = jugador.global_position if (jugador != null and is_instance_valid(jugador)) else global_position

	var padre: Node = get_parent() if get_parent() != null else self

	reproducir_idle()
	if anim != null and not _debe_abortar():
		var tw_prep: Tween = create_tween()
		tw_prep.tween_property(anim, "scale", Vector2(_escala_base_anim.x * 1.22, _escala_base_anim.y * 0.76), 0.14)
		await tw_prep.finished

	if _debe_abortar() or not en_combate or vida_actual <= 0:
		if not _debe_abortar() and anim != null:
			anim.scale = _escala_base_anim
		ejecutando_accion = false
		return

	_reproducir_con_fallback(prefijo_salto + _sufijo_dir(), prefijo_idle_esqueleto + _sufijo_dir())

	var aviso_circulo := Polygon2D.new()
	aviso_circulo.z_index = 2
	aviso_circulo.polygon = _crear_puntos_circulo(destino_salto, radio_impacto_salto, 36)
	aviso_circulo.color = Color(0.85, 0.25, 0.15, 0.18)
	padre.add_child(aviso_circulo)
	_registrar_temporal(aviso_circulo)

	var relleno_tiempo := Polygon2D.new()
	relleno_tiempo.z_index = 2
	relleno_tiempo.polygon = _crear_puntos_circulo(destino_salto, 4.0, 36)
	relleno_tiempo.color = Color(1.0, 0.35, 0.20, 0.30)
	padre.add_child(relleno_tiempo)
	_registrar_temporal(relleno_tiempo)

	var borde_circulo := Line2D.new()
	borde_circulo.z_index = 3
	borde_circulo.width = 2.5
	borde_circulo.default_color = Color(1.0, 0.45, 0.20, 0.90)
	var pts_borde := _crear_puntos_circulo(destino_salto, radio_impacto_salto, 36)
	if pts_borde.size() > 0:
		pts_borde.append(pts_borde[0])
	borde_circulo.points = pts_borde
	padre.add_child(borde_circulo)
	_registrar_temporal(borde_circulo)

	var sombra := Polygon2D.new()
	sombra.z_index = 3
	sombra.polygon = _crear_puntos_circulo(origen_salto, 20.0, 20, 0.55)
	sombra.color = Color(0.05, 0.02, 0.08, 0.65)
	padre.add_child(sombra)
	_registrar_temporal(sombra)

	var jugador_excepcion: Node = jugador if (jugador != null and is_instance_valid(jugador)) else null
	if jugador_excepcion != null:
		add_collision_exception_with(jugador_excepcion)

	var tiempo_transcurrido: float = 0.0
	var timer_estela: float = 0.0

	while tiempo_transcurrido < tiempo_salto:
		if _debe_abortar() or not en_combate or vida_actual <= 0:
			break

		var dt: float = get_physics_process_delta_time()
		tiempo_transcurrido += dt
		timer_estela += dt
		var progreso: float = clamp(tiempo_transcurrido / tiempo_salto, 0.0, 1.0)

		var pos_objetivo_frame: Vector2 = origen_salto.lerp(destino_salto, progreso)
		if dt > 0.0001 and not _debe_abortar():
			velocity = (pos_objetivo_frame - global_position) / dt
			move_and_slide()

		var arco: float = sin(progreso * PI)
		if anim != null and not _debe_abortar():
			anim.position = _pos_base_anim + Vector2(0.0, -arco * altura_salto)
			var estirar_y: float = 1.0 + 0.22 * abs(cos(progreso * PI)) + 0.18 * arco
			var encoger_x: float = 1.0 - 0.10 * abs(cos(progreso * PI)) + 0.18 * arco
			anim.scale = Vector2(_escala_base_anim.x * encoger_x, _escala_base_anim.y * estirar_y)

		if timer_estela >= 0.08:
			timer_estela = 0.0
			_generar_estela_fantasma(padre)

		if is_instance_valid(sombra):
			sombra.polygon = _crear_puntos_circulo(global_position + Vector2(0.0, 8.0), 20.0 * (1.0 - 0.35 * arco), 20, 0.55)

		if is_instance_valid(relleno_tiempo):
			var radio_actual: float = max(4.0, radio_impacto_salto * progreso)
			relleno_tiempo.polygon = _crear_puntos_circulo(destino_salto, radio_actual, 36)

		if not await _esperar_physics_frame():
			if jugador_excepcion != null and is_instance_valid(jugador_excepcion):
				remove_collision_exception_with(jugador_excepcion)
			return

	if jugador_excepcion != null and is_instance_valid(jugador_excepcion):
		remove_collision_exception_with(jugador_excepcion)

	if is_instance_valid(aviso_circulo):
		aviso_circulo.queue_free()
	if is_instance_valid(relleno_tiempo):
		relleno_tiempo.queue_free()
	if is_instance_valid(borde_circulo):
		borde_circulo.queue_free()
	if is_instance_valid(sombra):
		sombra.queue_free()

	if _debe_abortar() or not en_combate or vida_actual <= 0:
		if not _debe_abortar():
			if anim != null:
				anim.position = _pos_base_anim
				anim.scale = _escala_base_anim
			velocity = Vector2.ZERO
		ejecutando_accion = false
		return

	velocity = Vector2.ZERO
	move_and_slide()
	_apuntar_al_jugador()
	reproducir_idle()
	_reproducir_sfx()

	if anim != null:
		anim.position = _pos_base_anim
		anim.scale = Vector2(_escala_base_anim.x * 1.32, _escala_base_anim.y * 0.72)

	var centro_impacto: Vector2 = global_position
	var contenedor_impacto := Node2D.new()
	contenedor_impacto.z_index = 4
	padre.add_child(contenedor_impacto)
	_registrar_temporal(contenedor_impacto)

	var grietas: int = 8
	for g in range(grietas):
		var ang_g: float = (float(g) / float(grietas)) * TAU + 0.25
		var dir_g := Vector2(cos(ang_g), sin(ang_g))
		var perp_g := Vector2(-dir_g.y, dir_g.x)
		var grieta := Line2D.new()
		grieta.width = 3.0
		grieta.default_color = Color(0.18, 0.05, 0.28, 0.85)
		grieta.points = PackedVector2Array([
			centro_impacto + dir_g * 14.0,
			centro_impacto + dir_g * (radio_impacto_salto * 0.48) + perp_g * 7.0,
			centro_impacto + dir_g * (radio_impacto_salto * 0.88) - perp_g * 5.0
		])
		contenedor_impacto.add_child(grieta)

	var onda_relleno := Polygon2D.new()
	onda_relleno.polygon = _crear_puntos_circulo(centro_impacto, 12.0, 36)
	onda_relleno.color = Color(0.75, 0.25, 1.0, 0.42)
	contenedor_impacto.add_child(onda_relleno)

	var anillo_exterior := Line2D.new()
	anillo_exterior.width = 6.0
	anillo_exterior.default_color = Color(1.0, 0.88, 1.0, 0.98)
	contenedor_impacto.add_child(anillo_exterior)

	var anillo_interior := Line2D.new()
	anillo_interior.width = 3.5
	anillo_interior.default_color = Color(0.72, 0.30, 1.0, 0.90)
	contenedor_impacto.add_child(anillo_interior)

	var particulas_impacto: Array[Dictionary] = []
	for p in range(12):
		var ang_p: float = (float(p) / 12.0) * TAU
		var dir_p := Vector2(cos(ang_p), sin(ang_p))
		var part := Polygon2D.new()
		part.polygon = _crear_puntos_circulo(Vector2.ZERO, 4.0, 8)
		part.position = centro_impacto + dir_p * 16.0
		part.color = Color(0.88, 0.55, 1.0, 0.95)
		contenedor_impacto.add_child(part)
		particulas_impacto.append({
			"nodo": part,
			"vel": dir_p * (radio_impacto_salto * 2.4)
		})

	if jugador != null and is_instance_valid(jugador):
		var hacia_cantuna: Vector2 = jugador.global_position - centro_impacto
		var dist_impacto: float = hacia_cantuna.length()
		if dist_impacto <= radio_impacto_salto + 10.0:
			var dir_retroceso: Vector2 = hacia_cantuna.normalized() if dist_impacto > 0.1 else _obtener_direccion_exacta_jugador()
			if jugador.has_method("recibir_dano"):
				jugador.recibir_dano(dano_salto, dir_retroceso * fuerza_empuje_salto)

	var t_onda: float = 0.0
	var duracion_onda: float = 0.42
	while t_onda < duracion_onda:
		if _debe_abortar():
			return
		var dt_o: float = get_process_delta_time()
		t_onda += dt_o
		var p_onda: float = clamp(t_onda / duracion_onda, 0.0, 1.0)
		var p_suave: float = 1.0 - pow(1.0 - p_onda, 2.0)

		if anim != null:
			anim.scale = anim.scale.lerp(_escala_base_anim, clamp(dt_o * 14.0, 0.0, 1.0))

		var radio_ext: float = lerpf(16.0, radio_impacto_salto * 1.08, p_suave)
		var radio_int: float = lerpf(8.0, radio_impacto_salto * 0.78, p_suave)

		if is_instance_valid(onda_relleno):
			onda_relleno.polygon = _crear_puntos_circulo(centro_impacto, radio_ext, 36)
			onda_relleno.color.a = 0.40 * (1.0 - p_onda)

		if is_instance_valid(anillo_exterior):
			var pts_e := _crear_puntos_circulo(centro_impacto, radio_ext, 36)
			if pts_e.size() > 0:
				pts_e.append(pts_e[0])
			anillo_exterior.points = pts_e
			anillo_exterior.default_color.a = 0.98 * (1.0 - p_onda)
			anillo_exterior.width = 6.0 * (1.0 - 0.55 * p_onda)

		if is_instance_valid(anillo_interior):
			var pts_i := _crear_puntos_circulo(centro_impacto, radio_int, 36)
			if pts_i.size() > 0:
				pts_i.append(pts_i[0])
			anillo_interior.points = pts_i
			anillo_interior.default_color.a = 0.90 * (1.0 - p_onda)

		for item_p in particulas_impacto:
			var nodo_p: Polygon2D = item_p["nodo"]
			if is_instance_valid(nodo_p):
				nodo_p.position += item_p["vel"] * dt_o
				nodo_p.scale = Vector2.ONE * max(0.1, 1.0 - p_onda)

		if not await _esperar_frame():
			return

	if is_instance_valid(contenedor_impacto):
		contenedor_impacto.queue_free()

	if _debe_abortar():
		ejecutando_accion = false
		return

	if anim != null:
		anim.position = _pos_base_anim
		anim.scale = _escala_base_anim

	reproducir_idle()
	ejecutando_accion = false
	_estado = EstadoPatron.DESCANSO
	_timer_estado = tiempo_descanso


func recibir_dano(cantidad: int = 1, empuje: Vector2 = Vector2.ZERO) -> void:
	if vida_actual <= 0 or _debe_abortar():
		return

	if not en_combate:
		iniciar_pelea()

	vida_actual = max(0, vida_actual - cantidad)
	print("Dama Tapada recibió ", cantidad, " de daño. Vida restante: ", vida_actual, "/", vida_maxima)
	emit_signal("vida_cambiada", vida_actual, vida_maxima)

	if empuje != Vector2.ZERO and not ejecutando_accion:
		velocity = empuje
		move_and_slide()

	if anim != null and not _debe_abortar():
		var tw_golpe: Tween = create_tween()
		tw_golpe.tween_property(anim, "modulate", Color(1.0, 0.35, 0.35, 1.0), 0.08)
		tw_golpe.tween_property(anim, "modulate", Color.WHITE, 0.14)

	if vida_actual == 0:
		en_combate = false
		ejecutando_accion = false
		_limpiar_temporales()
		if anim != null:
			anim.position = _pos_base_anim
			anim.scale = _escala_base_anim
			anim.modulate = Color.WHITE
		reproducir_idle()
		if hitbox_garras != null:
			hitbox_garras.monitoring = false
		emit_signal("derrotada")
		queue_free()
