
extends Node2D

signal pelea_iniciada
signal jefe_derrotado
signal vida_actualizada(vida_actual: int, vida_maxima: int)

@export var vida_maxima: int = 20
@export var ruta_escena_final: NodePath = NodePath("../Fin")

# =====================================
# RITMO DE COMBATE
# =====================================

@export var pausa_entre_ataques: float = 0.65
@export var tiempo_descanso: float = 2.0
@export var probabilidad_combo: float = 0.35

# =====================================
# SEGUNDA FASE
# =====================================

@export var vida_inicio_segunda_fase: float = 0.5

@export var bolas_fuego_fase_2: int = 16
@export var erupciones_fase_2: int = 12
@export var intervalo_erupciones_fase_2: float = 0.18

@export var pausa_entre_ataques_fase_2: float = 0.4
@export var descanso_fase_2: float = 1.2
@export var probabilidad_combo_fase_2: float = 0.60

# =====================================
# CONTRAATAQUE CUERPO A CUERPO
# =====================================

@export var distancia_cuerpo_a_cuerpo: float = 75.0
@export var recarga_contraataque: float = 2.5

# =====================================
# ATAQUE DE FUEGO
# =====================================

@export var dano_fuego: int = 1
@export var velocidad_fuego: float = 220.0
@export var distancia_fuego: float = 800.0

# =====================================
# ATAQUE DE ONDA
# =====================================

@export var tiempo_animacion_onda: float = 0.9

# =====================================
# ATAQUE DE ERUPCION
# =====================================

@export var cantidad_erupciones: int = 6
@export var intervalo_erupciones: float = 0.35

@export var distancia_cercana: float = 100.0
@export var distancia_media: float = 220.0
@export var distancia_lejana: float = 350.0

@export var margen_zona_erupciones: float = 24.0

# =====================================
# CAMARA
# =====================================

@export var zoom_combate: Vector2 = Vector2(0.75, 0.75)
@export var duracion_zoom: float = 1.2

# =====================================
# NODOS
# =====================================

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D2
@onready var proyectiles: Node2D = $Proyectiles

@onready var plantilla_fuego: Area2D = $Proyectiles/ProyectilFuego
@onready var onda: OndaInfernal = $Proyectiles/OndaInfernal
@onready var plantilla_erupcion: ErupcionInfernal = $Proyectiles/ErupcionInfernal

@onready var timer_ataques: Timer = $TimerAtaques
@onready var zona_erupciones: Area2D = $ZonaErupciones

# =====================================
# VARIABLES
# =====================================

var vida: int

var pelea_activa: bool = false
var ejecutando_ataque: bool = false
var esta_cansado: bool = false
var segunda_fase: bool = false

var jugador: Node2D = null

var proyectiles_activos: Array[Dictionary] = []
var erupciones_activas: Array[ErupcionInfernal] = []

var ultimo_ataque: int = -1
var tiempo_contraataque: float = 0.0

# CAMARA

var camara_jugador: Camera2D = null
var zoom_original: Vector2 = Vector2.ONE
var posicion_original_camara: Vector2 = Vector2.ZERO
var posicion_local_original_camara: Vector2 = Vector2.ZERO
var tween_camara: Tween = null


# =====================================
# INICIALIZACION
# =====================================

func _ready() -> void:
	_configurar_hurtbox()
	randomize()

	vida = vida_maxima

	timer_ataques.one_shot = true
	anim.play("idle")

	jugador = get_tree().get_first_node_in_group("jugador")

	plantilla_fuego.hide()
	plantilla_fuego.monitoring = false
	plantilla_fuego.monitorable = false

	var colision := plantilla_fuego.get_node_or_null("CollisionShape2D") as CollisionShape2D

	if colision:
		colision.disabled = true

	plantilla_erupcion.hide()


func _physics_process(delta: float) -> void:
	_actualizar_proyectiles(delta)

	if not pelea_activa:
		return

	if not is_instance_valid(jugador):
		jugador = get_tree().get_first_node_in_group("jugador")

	if not is_instance_valid(jugador):
		return

	_actualizar_contraataque(delta)


# =====================================
# PROYECTILES
# =====================================

func _actualizar_proyectiles(delta: float) -> void:
	for i in range(proyectiles_activos.size() - 1, -1, -1):
		var datos: Dictionary = proyectiles_activos[i]
		var proyectil: Area2D = datos["nodo"]

		if not is_instance_valid(proyectil):
			proyectiles_activos.remove_at(i)
			continue

		var direccion: Vector2 = datos["direccion"]
		var desplazamiento: Vector2 = direccion * velocidad_fuego * delta

		proyectil.global_position += desplazamiento

		datos["distancia"] = float(datos["distancia"]) + desplazamiento.length()
		proyectiles_activos[i] = datos

		if float(datos["distancia"]) >= distancia_fuego:
			_eliminar_proyectil(proyectil)


# =====================================
# ANIMACIONES
# =====================================

func _reproducir_animacion_una_vez(nombre: String) -> bool:
	if not anim.sprite_frames.has_animation(nombre):
		push_error("No existe la animación: " + nombre)
		return false

	anim.stop()
	anim.animation = nombre
	anim.frame = 0
	anim.frame_progress = 0.0
	anim.play(nombre)

	var cantidad_frames: int = anim.sprite_frames.get_frame_count(nombre)

	if cantidad_frames <= 0:
		return false

	var ultimo_frame: int = cantidad_frames - 1

	while pelea_activa and anim.animation == nombre:
		if anim.frame >= ultimo_frame:
			anim.pause()
			return true

		await anim.frame_changed

	return false


# =====================================
# INICIO DE LA PELEA
# =====================================

func iniciar_pelea() -> void:
	if pelea_activa:
		return

	if not is_instance_valid(jugador):
		jugador = get_tree().get_first_node_in_group("jugador")

	if not is_instance_valid(jugador):
		push_error("No se encontró a Cantuña en el grupo jugador.")
		return

	pelea_activa = true
	segunda_fase = false
	esta_cansado = false
	ejecutando_ataque = false
	ultimo_ataque = -1
	tiempo_contraataque = 0.0

	_iniciar_zoom_combate()

	if tween_camara and tween_camara.is_running():
		await tween_camara.finished

	pelea_iniciada.emit()
	vida_actualizada.emit(vida, vida_maxima)

	print("¡Comienza la pelea contra el Diablo!")

	_bucle_ataques()


# =====================================
# SISTEMA DE ATAQUES
# =====================================

func _bucle_ataques() -> void:
	while pelea_activa:
		var cantidad: int = 1

		var probabilidad_actual: float = probabilidad_combo

		if segunda_fase:
			probabilidad_actual = probabilidad_combo_fase_2

		if randf() < probabilidad_actual:
			cantidad = 2
			print("¡El Diablo prepara un combo!")

		for i in range(cantidad):
			if not pelea_activa:
				return

			ejecutando_ataque = true

			var ataque: int = _elegir_ataque()

			match ataque:
				0:
					await _ataque_fuego()

				1:
					await _ataque_onda()

				2:
					await _ataque_erupcion()

			if not pelea_activa:
				return

			ultimo_ataque = ataque
			ejecutando_ataque = false

			if i < cantidad - 1:
				var pausa: float = pausa_entre_ataques

				if segunda_fase:
					pausa = pausa_entre_ataques_fase_2

				await get_tree().create_timer(pausa).timeout

		if not pelea_activa:
			return

		esta_cansado = true
		anim.play("cansado")

		print("El Diablo está cansado.")

		var descanso: float = tiempo_descanso

		if segunda_fase:
			descanso = descanso_fase_2

		await get_tree().create_timer(descanso).timeout

		if not pelea_activa:
			return

		esta_cansado = false


func _elegir_ataque() -> int:
	var opciones: Array[int] = [0, 1, 2]

	opciones.erase(ultimo_ataque)

	return opciones.pick_random()


# =====================================
# ATAQUE 1: BOLAS DE FUEGO
# =====================================

func _ataque_fuego() -> void:
	print("¡El Diablo prepara las bolas de fuego!")

	var terminada: bool = await _reproducir_animacion_una_vez("ataque_fuego")

	if not terminada or not pelea_activa:
		return

	_lanzar_fuego()


func _lanzar_fuego() -> void:
	var cantidad: int = 8

	if segunda_fase:
		cantidad = bolas_fuego_fase_2

	for i in range(cantidad):
		var angulo: float = TAU * float(i) / float(cantidad)
		var direccion: Vector2 = Vector2.RIGHT.rotated(angulo)

		_crear_proyectil(direccion)

	print("¡El Diablo lanzó ", cantidad, " bolas de fuego!")


func _crear_proyectil(direccion: Vector2) -> void:
	var proyectil: Area2D = plantilla_fuego.duplicate() as Area2D

	if proyectil == null:
		push_error("No se pudo duplicar ProyectilFuego.")
		return

	var colision := proyectil.get_node_or_null("CollisionShape2D") as CollisionShape2D

	if colision and colision.shape:
		colision.shape = colision.shape.duplicate()

	proyectiles.add_child(proyectil)
	proyectil.global_position = global_position

	proyectil.show()
	proyectil.monitoring = true
	proyectil.monitorable = true

	if colision:
		colision.disabled = false

	var sprite := proyectil.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D

	if sprite:
		sprite.rotation = direccion.angle()
		sprite.play()

	proyectil.body_entered.connect(
		_on_proyectil_body_entered.bind(proyectil)
	)

	proyectiles_activos.append({
		"nodo": proyectil,
		"direccion": direccion,
		"distancia": 0.0
	})


func _on_proyectil_body_entered(body: Node2D, proyectil: Area2D) -> void:
	if not is_instance_valid(proyectil):
		return

	if body.is_in_group("jugador"):
		if body.has_method("recibir_dano"):
			body.recibir_dano(dano_fuego)

		_eliminar_proyectil(proyectil)


func _eliminar_proyectil(proyectil: Area2D) -> void:
	for i in range(proyectiles_activos.size() - 1, -1, -1):
		var datos: Dictionary = proyectiles_activos[i]

		if datos["nodo"] == proyectil:
			proyectiles_activos.remove_at(i)
			break

	if is_instance_valid(proyectil):
		proyectil.queue_free()


func _eliminar_todos_los_proyectiles() -> void:
	for datos in proyectiles_activos:
		var proyectil: Area2D = datos["nodo"]

		if is_instance_valid(proyectil):
			proyectil.queue_free()

	proyectiles_activos.clear()


# =====================================
# ATAQUE 2: ONDA INFERNAL
# =====================================

func _ataque_onda() -> void:
	if not is_instance_valid(jugador):
		return

	print("¡El Diablo prepara la Onda Infernal!")

	var terminada: bool = await _reproducir_animacion_una_vez("ataque_onda")

	if not terminada or not pelea_activa:
		return

	while pelea_activa and onda.activa:
		await onda.onda_terminada

	if not pelea_activa:
		return

	var direccion: Vector2 = Vector2.RIGHT

	if jugador.global_position.x < global_position.x:
		direccion = Vector2.LEFT

	print("¡El Diablo libera la Onda Infernal!")

	onda.iniciar(direccion, global_position)


# =====================================
# ATAQUE 3: ERUPCION INFERNAL
# =====================================

func _ataque_erupcion() -> void:
	if not is_instance_valid(jugador):
		return

	print("¡El Diablo prepara la Erupción Infernal!")

	var terminada: bool = await _reproducir_animacion_una_vez("ataque_erupcion")

	if not terminada or not pelea_activa:
		return

	print("¡Comienzan las erupciones infernales!")

	_crear_erupciones_en_secuencia()


func _crear_erupciones_en_secuencia() -> void:
	var cantidad: int = cantidad_erupciones
	var intervalo: float = intervalo_erupciones

	if segunda_fase:
		cantidad = erupciones_fase_2
		intervalo = intervalo_erupciones_fase_2

	for i in range(cantidad):
		if not pelea_activa:
			return

		var posicion: Vector2 = _elegir_posicion_erupcion()

		_crear_erupcion(posicion)

		if i < cantidad - 1:
			await get_tree().create_timer(intervalo).timeout


func _crear_erupcion(posicion: Vector2) -> void:
	if not pelea_activa:
		return

	var erupcion: ErupcionInfernal = plantilla_erupcion.duplicate() as ErupcionInfernal

	if erupcion == null:
		push_error("No se pudo duplicar ErupcionInfernal.")
		return

	proyectiles.add_child(erupcion)
	erupciones_activas.append(erupcion)

	erupcion.erupcion_terminada.connect(
		_on_erupcion_terminada.bind(erupcion),
		CONNECT_ONE_SHOT
	)

	erupcion.iniciar(posicion)


# =====================================
# POSICIONES DE ERUPCIONES
# =====================================

func _elegir_posicion_erupcion() -> Vector2:
	if not is_instance_valid(jugador):
		return colision_zona_global()

	var colision: CollisionShape2D = zona_erupciones.get_node_or_null("CollisionShape2D") as CollisionShape2D

	if colision == null or colision.shape == null:
		push_error("No se encontró CollisionShape2D en ZonaErupciones.")
		return jugador.global_position

	var rectangulo: RectangleShape2D = colision.shape as RectangleShape2D

	if rectangulo == null:
		push_error("La ZonaErupciones necesita un RectangleShape2D.")
		return jugador.global_position

	var mitad: Vector2 = rectangulo.size / 2.0

	mitad.x -= margen_zona_erupciones
	mitad.y -= margen_zona_erupciones

	mitad.x = maxf(mitad.x, 1.0)
	mitad.y = maxf(mitad.y, 1.0)

	var radio: float
	var probabilidad: float = randf()

	if segunda_fase:
		if probabilidad < 0.90:
			radio = distancia_cercana
		elif probabilidad < 0.98:
			radio = distancia_media
		else:
			radio = distancia_lejana
	else:
		if probabilidad < 0.70:
			radio = distancia_cercana
		elif probabilidad < 0.90:
			radio = distancia_media
		else:
			radio = distancia_lejana

	# Intentar encontrar una posición válida cerca de Cantuña.
	for i in range(40):
		var angulo: float = randf_range(0.0, TAU)
		var distancia: float = randf_range(20.0, radio)

		var desplazamiento: Vector2 = Vector2.RIGHT.rotated(angulo) * distancia
		var candidato: Vector2 = jugador.global_position + desplazamiento

		var local: Vector2 = colision.to_local(candidato)

		if absf(local.x) <= mitad.x and absf(local.y) <= mitad.y:
			return candidato

	# Si no encuentra una posición cercana, elegir otra dentro de la zona.
	var posicion_local := Vector2(
		randf_range(-mitad.x, mitad.x),
		randf_range(-mitad.y, mitad.y)
	)

	return colision.to_global(posicion_local)


func colision_zona_global() -> Vector2:
	if is_instance_valid(zona_erupciones):
		var colision := zona_erupciones.get_node_or_null("CollisionShape2D") as CollisionShape2D

		if colision:
			return colision.global_position

	return global_position


func _limitar_posicion_a_zona(posicion: Vector2) -> Vector2:
	var colision := zona_erupciones.get_node_or_null("CollisionShape2D") as CollisionShape2D

	if colision == null or colision.shape == null:
		return posicion

	var rectangulo := colision.shape as RectangleShape2D

	if rectangulo == null:
		return posicion

	var mitad: Vector2 = rectangulo.size / 2.0

	mitad.x = maxf(mitad.x - margen_zona_erupciones, 1.0)
	mitad.y = maxf(mitad.y - margen_zona_erupciones, 1.0)

	var local: Vector2 = colision.to_local(posicion)

	local.x = clampf(local.x, -mitad.x, mitad.x)
	local.y = clampf(local.y, -mitad.y, mitad.y)

	return colision.to_global(local)


# =====================================
# CONTRAATAQUE POR PROXIMIDAD
# =====================================

func _actualizar_contraataque(delta: float) -> void:
	if esta_cansado:
		return

	tiempo_contraataque -= delta

	if tiempo_contraataque > 0.0:
		return

	var distancia: float = global_position.distance_to(
		jugador.global_position
	)

	if distancia <= distancia_cuerpo_a_cuerpo:
		print("¡El Diablo contraataca con una erupción!")

		var posicion: Vector2 = _limitar_posicion_a_zona(
			jugador.global_position
		)

		_crear_erupcion(posicion)

		tiempo_contraataque = recarga_contraataque


# =====================================
# FINALIZAR ERUPCIONES
# =====================================

func _on_erupcion_terminada(erupcion: ErupcionInfernal) -> void:
	erupciones_activas.erase(erupcion)

	if is_instance_valid(erupcion):
		erupcion.queue_free()


func _eliminar_todas_las_erupciones() -> void:
	for erupcion in erupciones_activas:
		if is_instance_valid(erupcion):
			erupcion.cancelar()
			erupcion.queue_free()

	erupciones_activas.clear()


# =====================================
# SEGUNDA FASE
# =====================================

func _activar_segunda_fase() -> void:
	if segunda_fase:
		return

	segunda_fase = true

	print("================================")
	print("¡EL DIABLO HA PERDIDO EL CONTROL!")
	print("¡COMIENZA LA SEGUNDA FASE!")
	print("================================")


# =====================================
# VIDA Y DERROTA
# =====================================

func recibir_dano(cantidad: int) -> void:
	if not pelea_activa or vida <= 0:
		return

	vida = max(vida - cantidad, 0)

	vida_actualizada.emit(vida, vida_maxima)

	print("Vida del Diablo: ", vida, "/", vida_maxima)

	if vida <= vida_maxima * vida_inicio_segunda_fase and not segunda_fase:
		_activar_segunda_fase()

	if vida <= 0:
		_derrotar_jefe()


func _derrotar_jefe() -> void:
	pelea_activa = false
	ejecutando_ataque = false
	esta_cansado = false

	timer_ataques.stop()

	_eliminar_todos_los_proyectiles()
	_eliminar_todas_las_erupciones()

	if is_instance_valid(onda) and onda.activa:
		onda.terminar()

	_restaurar_zoom()

	anim.play("idle")

	jefe_derrotado.emit()

		# INICIAR CINEMÁTICA FINAL
	var escena_final := get_tree().current_scene.find_child("Fin", true, false)

	if escena_final != null and escena_final.has_method("iniciar_final"):
		escena_final.call_deferred("iniciar_final")
	else:
		push_warning("No se encontró Fin dentro de EscenarioActo4.")


func detener_pelea() -> void:
	pelea_activa = false
	ejecutando_ataque = false
	esta_cansado = false

	timer_ataques.stop()

	_eliminar_todos_los_proyectiles()
	_eliminar_todas_las_erupciones()

	if is_instance_valid(onda) and onda.activa:
		onda.terminar()

	_restaurar_zoom()

	anim.play("idle")


# =====================================
# CAMARA
# =====================================

func _iniciar_zoom_combate() -> void:
	if not is_instance_valid(jugador):
		return

	camara_jugador = jugador.find_child("Camera2D", true, false) as Camera2D

	if not is_instance_valid(camara_jugador):
		push_warning("No se encontró la Camera2D de Cantuña.")
		return

	zoom_original = camara_jugador.zoom
	posicion_original_camara = camara_jugador.global_position

	camara_jugador.top_level = true
	camara_jugador.global_position = posicion_original_camara

	if tween_camara and tween_camara.is_running():
		tween_camara.kill()

	tween_camara = create_tween()
	tween_camara.set_parallel(true)

	tween_camara.tween_property(
		camara_jugador,
		"zoom",
		zoom_combate,
		duracion_zoom
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	tween_camara.tween_property(
		camara_jugador,
		"global_position",
		Vector2(4096, 425),
		duracion_zoom
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _restaurar_zoom() -> void:
	if not is_instance_valid(camara_jugador):
		return

	if tween_camara and tween_camara.is_running():
		tween_camara.kill()

	tween_camara = create_tween()

	tween_camara.tween_property(
		camara_jugador,
		"zoom",
		zoom_original,
		duracion_zoom
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	await tween_camara.finished

	if not is_instance_valid(camara_jugador):
		return

	camara_jugador.top_level = false
	camara_jugador.position = posicion_local_original_camara


func _configurar_hurtbox() -> void:
	var hurtbox := get_node_or_null("Hurtbox") as Area2D

	if hurtbox == null:
		push_error("No se encontró Hurtbox dentro de Diablo.")
		return

	hurtbox.add_to_group("hurtbox_diablo")
	hurtbox.collision_layer = 2
	hurtbox.collision_mask = 0
	hurtbox.monitoring = false
	hurtbox.monitorable = true

	var forma := hurtbox.get_node_or_null("CollisionShape2D") as CollisionShape2D

	if forma == null:
		push_error("Hurtbox no tiene CollisionShape2D.")
		return

	forma.disabled = false

	print("Hurtbox del Diablo configurado correctamente.")
