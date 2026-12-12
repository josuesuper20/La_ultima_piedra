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
@export var duracion_efecto_humo: float = 0.65
@export var escena_nube_humo: PackedScene

# Configuración nuevo ataque de salto + onda expansiva circular
@export var dano_salto: int = 1
@export var radio_impacto_salto: float = 115.0
@export var fuerza_empuje_salto: float = 340.0
@export var tiempo_salto: float = 0.85
@export var altura_salto: float = 95.0
@export var distancia_anti_campeo: float = 75.0

# Ritmo de persecución y descanso (más cerrado para no dejar huecos)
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

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var hitbox_garras: Area2D = get_node_or_null("HitboxGarras")
@onready var punto_humo: Marker2D = get_node_or_null("PuntoHumo")
@onready var sfx: AudioStreamPlayer2D = get_node_or_null("SFX")


func _ready() -> void:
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


func _sincronizar_escala_animacion() -> void:
	if anim == null:
		return
	if String(anim.animation).begins_with(prefijo_garra):
		anim.scale = _escala_base_anim * escala_garra
		anim.offset = _offset_base_anim + offset_garra
		anim.speed_scale = velocidad_anim_garra
	else:
		if not ejecutando_accion:
			anim.scale = _escala_base_anim
		anim.offset = _offset_base_anim
		anim.speed_scale = 1.0


func _buscar_jugador() -> void:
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

			# Si Cantuña está muy pegado, ataca de inmediato sin seguir caminando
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
			# Si Cantuña intenta campear pegado a ella, prioriza el salto con onda expansiva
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
	if anim == null or anim.sprite_frames == null:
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
	if sfx != null and sfx.stream != null:
		sfx.play()


func _crear_linea_rasguno(padre: Node, p1: Vector2, p2: Vector2, p3: Vector2) -> void:
	var linea := Line2D.new()
	linea.width = 4.0
	linea.default_color = Color(0.95, 0.85, 1.0, 0.95)
	linea.points = PackedVector2Array([p1, p2, p3])
	padre.add_child(linea)


func _crear_puff_humo(padre: Node, centro: Vector2, radio: float, color_nube: Color) -> void:
	var puff := Polygon2D.new()
	var puntos := PackedVector2Array()
	var lados: int = 14
	for i in range(lados):
		var ang: float = (float(i) / float(lados)) * TAU
		var offset := Vector2(cos(ang) * radio, sin(ang) * (radio * 0.82))
		puntos.append(centro + offset)
	puff.polygon = puntos
	puff.color = color_nube
	padre.add_child(puff)


func _crear_puntos_circulo(centro: Vector2, radio: float, lados: int = 32, escala_y: float = 1.0) -> PackedVector2Array:
	var puntos := PackedVector2Array()
	for i in range(lados):
		var ang: float = (float(i) / float(lados)) * TAU
		var px: float = centro.x + cos(ang) * radio
		var py: float = centro.y + sin(ang) * radio * escala_y
		puntos.append(Vector2(px, py))
	return puntos


func _esta_jugador_en_franja(inicio_zona: Vector2, dir_golpe: Vector2, perp: Vector2, largo: float, mitad_ancho: float) -> bool:
	if jugador == null or not is_instance_valid(jugador):
		return false
	var rel: Vector2 = jugador.global_position - inicio_zona
	var dist_adelante: float = rel.dot(dir_golpe)
	var dist_lateral: float = abs(rel.dot(perp))
	return dist_adelante >= -22.0 and dist_adelante <= largo + 12.0 and dist_lateral <= mitad_ancho + 12.0


# --- 1. ATAQUE DE GARRAS EN FRANJA LARGA (360° SIN PUNTOS CIEGOS) ---
func _ejecutar_garra_zona() -> void:
	if ejecutando_accion:
		return
	ejecutando_accion = true
	velocity = Vector2.ZERO

	_apuntar_al_jugador()
	var dir_golpe: Vector2 = _obtener_direccion_exacta_jugador()
	var perp: Vector2 = Vector2(-dir_golpe.y, dir_golpe.x)
	var inicio_zona: Vector2 = global_position + dir_golpe * 6.0
	var fin_zona: Vector2 = inicio_zona + dir_golpe * largo_franja_garras
	var mitad_ancho: float = ancho_franja_garras * 0.5
	var medio_zona: Vector2 = inicio_zona.lerp(fin_zona, 0.5)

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
	aviso.color = Color(0.75, 0.12, 0.35, 0.25)
	padre.add_child(aviso)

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

	var tiempo_transcurrido: float = 0.0
	while tiempo_transcurrido < tiempo_aviso_garras:
		if not en_combate or vida_actual <= 0:
			if is_instance_valid(aviso):
				aviso.queue_free()
			if is_instance_valid(borde):
				borde.queue_free()
			reproducir_idle()
			ejecutando_accion = false
			return
		var angulo: float = tiempo_transcurrido * 16.0
		var pulso: float = 0.22 + 0.25 * abs(sin(angulo))
		if is_instance_valid(aviso):
			aviso.color.a = pulso
		await get_tree().process_frame
		tiempo_transcurrido += get_process_delta_time()

	if is_instance_valid(aviso):
		aviso.queue_free()
	if is_instance_valid(borde):
		borde.queue_free()

	_reproducir_con_fallback(prefijo_garra + _sufijo_dir())
	_reproducir_sfx()

	var contenedor_rasgunos := Node2D.new()
	contenedor_rasgunos.z_index = 4
	padre.add_child(contenedor_rasgunos)

	var offset_lat: float = mitad_ancho * 0.55
	_crear_linea_rasguno(
		contenedor_rasgunos,
		inicio_zona - perp * offset_lat - perp * 6.0,
		medio_zona - perp * offset_lat + perp * 6.0,
		fin_zona - perp * offset_lat - perp * 4.0
	)
	_crear_linea_rasguno(
		contenedor_rasgunos,
		inicio_zona - perp * 6.0,
		medio_zona + perp * 6.0,
		fin_zona - perp * 4.0
	)
	_crear_linea_rasguno(
		contenedor_rasgunos,
		inicio_zona + perp * offset_lat - perp * 6.0,
		medio_zona + perp * offset_lat + perp * 6.0,
		fin_zona + perp * offset_lat - perp * 4.0
	)

	if _esta_jugador_en_franja(inicio_zona, dir_golpe, perp, largo_franja_garras, mitad_ancho):
		if jugador.has_method("recibir_dano"):
			jugador.recibir_dano(dano_garras, dir_golpe * fuerza_empuje)

	await get_tree().create_timer(duracion_rasguno).timeout
	if is_instance_valid(contenedor_rasgunos):
		contenedor_rasgunos.queue_free()

	reproducir_idle()
	ejecutando_accion = false
	_estado = EstadoPatron.DESCANSO
	_timer_estado = tiempo_descanso


# --- 2. ATAQUE DE HUMO EN FRANJA LARGA (360° SIN PUNTOS CIEGOS) ---
func _ejecutar_humo_zona() -> void:
	if ejecutando_accion:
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
	aviso.color = Color(0.42, 0.14, 0.72, 0.25)
	padre.add_child(aviso)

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

	var tiempo_transcurrido: float = 0.0
	while tiempo_transcurrido < tiempo_aviso_humo:
		if not en_combate or vida_actual <= 0:
			if is_instance_valid(aviso):
				aviso.queue_free()
			if is_instance_valid(borde):
				borde.queue_free()
			reproducir_idle()
			ejecutando_accion = false
			return
		var angulo: float = tiempo_transcurrido * 16.0
		var pulso: float = 0.22 + 0.25 * abs(sin(angulo))
		if is_instance_valid(aviso):
			aviso.color.a = pulso
		await get_tree().process_frame
		tiempo_transcurrido += get_process_delta_time()

	if is_instance_valid(aviso):
		aviso.queue_free()
	if is_instance_valid(borde):
		borde.queue_free()

	_reproducir_sfx()
	var contenedor_humo := Node2D.new()
	contenedor_humo.z_index = 4
	padre.add_child(contenedor_humo)

	var pasos: int = 6
	for i in range(pasos):
		var t: float = float(i) / float(pasos - 1)
		var punto_central: Vector2 = inicio_zona.lerp(fin_zona, t)
		var signo_lat: float = -1.0 if (i % 2 == 0) else 1.0
		var pos_nube: Vector2 = punto_central + perp * (signo_lat * (mitad_ancho * 0.28))

		_crear_puff_humo(contenedor_humo, pos_nube, mitad_ancho * 0.85, Color(0.36, 0.14, 0.58, 0.52))
		_crear_puff_humo(contenedor_humo, punto_central - perp * (signo_lat * 8.0), mitad_ancho * 0.62, Color(0.62, 0.34, 0.90, 0.45))

		if escena_nube_humo != null:
			var humo := escena_nube_humo.instantiate()
			humo.global_position = pos_nube
			if "direccion" in humo:
				humo.direccion = dir_humo
			if "velocidad_inicial" in humo:
				humo.velocidad_inicial = 0.0
			padre.add_child(humo)

	var tiempo_humo: float = 0.0
	while tiempo_humo < duracion_efecto_humo:
		if not en_combate or vida_actual <= 0:
			break
		if _esta_jugador_en_franja(inicio_zona, dir_humo, perp, largo_franja_humo, mitad_ancho):
			if jugador.has_method("aplicar_emborrachera"):
				jugador.aplicar_emborrachera(duracion_emborrachera)
			if jugador.has_method("recibir_dano"):
				jugador.recibir_dano(dano_humo, dir_humo * fuerza_empuje_humo)

		var progreso_fade: float = clamp(tiempo_humo / duracion_efecto_humo, 0.0, 1.0)
		if is_instance_valid(contenedor_humo):
			contenedor_humo.modulate.a = 1.0 - (progreso_fade * 0.65)

		await get_tree().process_frame
		tiempo_humo += get_process_delta_time()

	if is_instance_valid(contenedor_humo):
		contenedor_humo.queue_free()

	reproducir_idle()
	ejecutando_accion = false
	_estado = EstadoPatron.DESCANSO
	_timer_estado = tiempo_descanso


# --- 3. NUEVO ATAQUE: SALTO + ONDA EXPANSIVA CIRCULAR QUE OBLIGA A RETROCEDER ---
func _ejecutar_salto_area() -> void:
	if ejecutando_accion:
		return
	ejecutando_accion = true
	velocity = Vector2.ZERO

	_apuntar_al_jugador()
	var origen_salto: Vector2 = global_position
	var destino_salto: Vector2 = jugador.global_position if (jugador != null and is_instance_valid(jugador)) else global_position

	var padre: Node = get_parent() if get_parent() != null else self

	# Círculo de aviso en la zona donde va a caer
	var aviso_circulo := Polygon2D.new()
	aviso_circulo.z_index = 2
	aviso_circulo.polygon = _crear_puntos_circulo(destino_salto, radio_impacto_salto, 36)
	aviso_circulo.color = Color(0.85, 0.25, 0.15, 0.20)
	padre.add_child(aviso_circulo)

	# Círculo interior que crece para avisar el momento exacto del impacto
	var relleno_tiempo := Polygon2D.new()
	relleno_tiempo.z_index = 2
	relleno_tiempo.polygon = _crear_puntos_circulo(destino_salto, 4.0, 36)
	relleno_tiempo.color = Color(1.0, 0.35, 0.20, 0.32)
	padre.add_child(relleno_tiempo)

	var borde_circulo := Line2D.new()
	borde_circulo.z_index = 3
	borde_circulo.width = 2.5
	borde_circulo.default_color = Color(1.0, 0.45, 0.20, 0.90)
	var pts_borde := _crear_puntos_circulo(destino_salto, radio_impacto_salto, 36)
	if pts_borde.size() > 0:
		pts_borde.append(pts_borde[0])
	borde_circulo.points = pts_borde
	padre.add_child(borde_circulo)

	# Sombra debajo de La Dama Tapada mientras va por el aire
	var sombra := Polygon2D.new()
	sombra.z_index = 3
	sombra.polygon = _crear_puntos_circulo(origen_salto, 18.0, 20, 0.55)
	sombra.color = Color(0.05, 0.02, 0.08, 0.55)
	padre.add_child(sombra)

	var jugador_excepcion: Node = jugador if (jugador != null and is_instance_valid(jugador)) else null
	if jugador_excepcion != null:
		add_collision_exception_with(jugador_excepcion)

	reproducir_idle()
	var tiempo_transcurrido: float = 0.0

	while tiempo_transcurrido < tiempo_salto:
		if not en_combate or vida_actual <= 0:
			break

		var dt: float = get_physics_process_delta_time()
		tiempo_transcurrido += dt
		var progreso: float = clamp(tiempo_transcurrido / tiempo_salto, 0.0, 1.0)

		# Movimiento horizontal hacia el punto de caída respetando paredes del escenario
		var pos_objetivo_frame: Vector2 = origen_salto.lerp(destino_salto, progreso)
		if dt > 0.0001:
			velocity = (pos_objetivo_frame - global_position) / dt
			move_and_slide()

		# Elevación parabólica visual del sprite (simula salto alto)
		var arco: float = sin(progreso * PI)
		if anim != null:
			anim.position = _pos_base_anim + Vector2(0.0, -arco * altura_salto)
			var factor_escala: float = 1.0 + 0.25 * arco
			anim.scale = _escala_base_anim * factor_escala

		if is_instance_valid(sombra):
			sombra.polygon = _crear_puntos_circulo(global_position + Vector2(0.0, 8.0), 18.0 * (1.0 - 0.35 * arco), 20, 0.55)

		if is_instance_valid(relleno_tiempo):
			var radio_actual: float = max(4.0, radio_impacto_salto * progreso)
			relleno_tiempo.polygon = _crear_puntos_circulo(destino_salto, radio_actual, 36)

		await get_tree().physics_frame

	if jugador_excepcion != null and is_instance_valid(jugador_excepcion):
		remove_collision_exception_with(jugador_excepcion)

	if anim != null:
		anim.position = _pos_base_anim
		anim.scale = _escala_base_anim

	if is_instance_valid(aviso_circulo):
		aviso_circulo.queue_free()
	if is_instance_valid(relleno_tiempo):
		relleno_tiempo.queue_free()
	if is_instance_valid(borde_circulo):
		borde_circulo.queue_free()
	if is_instance_valid(sombra):
		sombra.queue_free()

	if not en_combate or vida_actual <= 0:
		velocity = Vector2.ZERO
		ejecutando_accion = false
		return

	# Impacto en el suelo: onda expansiva circular + daño + retroceso
	velocity = Vector2.ZERO
	move_and_slide()
	_apuntar_al_jugador()
	_reproducir_sfx()

	var centro_impacto: Vector2 = global_position
	var onda_relleno := Polygon2D.new()
	onda_relleno.z_index = 4
	onda_relleno.polygon = _crear_puntos_circulo(centro_impacto, radio_impacto_salto, 36)
	onda_relleno.color = Color(0.85, 0.35, 1.0, 0.42)
	padre.add_child(onda_relleno)

	var onda_anillo := Line2D.new()
	onda_anillo.z_index = 5
	onda_anillo.width = 5.0
	onda_anillo.default_color = Color(1.0, 0.85, 1.0, 0.95)
	var pts_onda := _crear_puntos_circulo(centro_impacto, radio_impacto_salto, 36)
	if pts_onda.size() > 0:
		pts_onda.append(pts_onda[0])
	onda_anillo.points = pts_onda
	padre.add_child(onda_anillo)

	# Daño en círculo y empuje radial fuerte para obligar a Cantuña a retroceder
	if jugador != null and is_instance_valid(jugador):
		var hacia_cantuna: Vector2 = jugador.global_position - centro_impacto
		var dist_impacto: float = hacia_cantuna.length()
		if dist_impacto <= radio_impacto_salto + 10.0:
			var dir_retroceso: Vector2 = hacia_cantuna.normalized() if dist_impacto > 0.1 else _obtener_direccion_exacta_jugador()
			if jugador.has_method("recibir_dano"):
				jugador.recibir_dano(dano_salto, dir_retroceso * fuerza_empuje_salto)

	var t_onda: float = 0.0
	var duracion_onda: float = 0.32
	while t_onda < duracion_onda:
		var p_onda: float = clamp(t_onda / duracion_onda, 0.0, 1.0)
		if is_instance_valid(onda_relleno):
			onda_relleno.color.a = 0.42 * (1.0 - p_onda)
		if is_instance_valid(onda_anillo):
			onda_anillo.default_color.a = 0.95 * (1.0 - p_onda)
			onda_anillo.width = 5.0 * (1.0 - 0.5 * p_onda)
		await get_tree().process_frame
		t_onda += get_process_delta_time()

	if is_instance_valid(onda_relleno):
		onda_relleno.queue_free()
	if is_instance_valid(onda_anillo):
		onda_anillo.queue_free()

	reproducir_idle()
	ejecutando_accion = false
	_estado = EstadoPatron.DESCANSO
	_timer_estado = tiempo_descanso


func recibir_dano(cantidad: int = 1) -> void:
	if not en_combate or vida_actual <= 0:
		return
	vida_actual = max(0, vida_actual - cantidad)
	emit_signal("vida_cambiada", vida_actual, vida_maxima)

	if vida_actual == 0:
		en_combate = false
		ejecutando_accion = false
		if anim != null:
			anim.position = _pos_base_anim
			anim.scale = _escala_base_anim
		reproducir_idle()
		if hitbox_garras != null:
			hitbox_garras.monitoring = false
		emit_signal("derrotada")
		queue_free()
