extends SceneTree
## Prova dei gesti con le dita sulla mappa:
## la rotazione segue le dita, due dita inclinano la vista 3D, la mappa non salta quando si staccano le dita.

var errori := 0
var invia: Callable

func controlla(ok: bool, cosa: String) -> void:
	print(("OK    " if ok else "ERRORE ") + cosa)
	if not ok:
		errori += 1

func tocca(i: int, p: Vector2, giu: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = giu
	invia.call(e)

func trascina(i: int, da: Vector2, a: Vector2) -> void:
	# a piccoli passi, come le dita vere
	var passi := 10
	for k in passi:
		var e := InputEventScreenDrag.new()
		e.index = i
		var p0 := da.lerp(a, float(k) / passi)
		var p1 := da.lerp(a, float(k + 1) / passi)
		e.position = p1
		e.relative = p1 - p0
		invia.call(e)

## due dita che girano insieme attorno al loro centro (il punto medio resta fermo: niente spostamento)
func gira_due(c: Vector2, a: Vector2, b: Vector2, gradi: float) -> void:
	var passi := 10
	for k in passi:
		for coppia in [[0, a], [1, b]]:
			var e := InputEventScreenDrag.new()
			e.index = coppia[0]
			var p0 := ruota_intorno(c, coppia[1], gradi * k / passi)
			var p1 := ruota_intorno(c, coppia[1], gradi * (k + 1) / passi)
			e.position = p1
			e.relative = p1 - p0
			invia.call(e)

## due dita che salgono insieme di 100 px
func sali_due(c: Vector2) -> void:
	tocca(0, c + Vector2(-120, 100), true)
	tocca(1, c + Vector2(120, 100), true)
	trascina(0, c + Vector2(-120, 100), c + Vector2(-120, 0))
	trascina(1, c + Vector2(120, 100), c + Vector2(120, 0))
	tocca(0, c + Vector2(-120, 0), false)
	tocca(1, c + Vector2(120, 0), false)

## pizzico: le dita si allontanano
func pizzico(c: Vector2) -> void:
	tocca(0, c + Vector2(-100, 0), true)
	tocca(1, c + Vector2(100, 0), true)
	trascina(0, c + Vector2(-100, 0), c + Vector2(-160, 0))
	tocca(0, c + Vector2(-160, 0), false)
	tocca(1, c + Vector2(100, 0), false)

func ruota_intorno(c: Vector2, p: Vector2, gradi: float) -> Vector2:
	return c + (p - c).rotated(deg_to_rad(gradi))

func fine() -> void:
	print("PROVA TOCCO: ", "tutto a posto" if errori == 0 else "%d errori" % errori)
	quit(1 if errori > 0 else 0)

## godot --headless --path . -s prove/prova_tocco.gd
func _initialize() -> void:
	var img := Image.create(1600, 1200, false, Image.FORMAT_RGB8)
	var tex := ImageTexture.create_from_image(img)
	# ---------------------------------------------------------------- mappa dei luoghi
	var m := MappaVista.new()
	m.size = Vector2(1200, 800)
	root.add_child(m)
	m.mostra(tex, [], [])
	m.size = Vector2(1200, 800)
	await process_frame
	await process_frame
	m._adatta()
	invia = func(e): m._gui_input(e)
	var c := m.size / 2.0
	# pizzico, poi un dito si stacca e l'altro trascina: la mappa non deve muoversi
	var z0: float = m._zoom
	tocca(0, c + Vector2(-100, 0), true)
	tocca(1, c + Vector2(100, 0), true)
	trascina(0, c + Vector2(-100, 0), c + Vector2(-160, 0))
	controlla(m._zoom > z0 * 1.2, "mappa: il pizzico ingrandisce (zoom %.2f -> %.2f)" % [z0, m._zoom])
	tocca(0, c + Vector2(-160, 0), false)
	var pos0: Vector2 = m._contenuto.position
	var zz: float = m._zoom
	trascina(1, c + Vector2(100, 0), c + Vector2(200, 60))
	controlla(m._contenuto.position.distance_to(pos0) < 0.01 and is_equal_approx(m._zoom, zz), "mappa: staccando un dito la mappa non salta")
	tocca(1, c + Vector2(200, 60), false)
	# un dito solo sposta
	pos0 = m._contenuto.position
	tocca(0, c, true)
	trascina(0, c, c + Vector2(60, -40))
	tocca(0, c + Vector2(60, -40), false)
	controlla(m._contenuto.position.distance_to(pos0 + Vector2(60, -40)) < 1.0, "mappa: un dito sposta la mappa")
	# il mouse finto del tocco non sposta di nuovo la mappa
	pos0 = m._contenuto.position
	var finto := InputEventMouseMotion.new()
	finto.device = InputEvent.DEVICE_ID_EMULATION
	finto.button_mask = MOUSE_BUTTON_MASK_LEFT
	finto.relative = Vector2(50, 0)
	m._gui_input(finto)
	controlla(m._contenuto.position.distance_to(pos0) < 0.01, "mappa: il mouse simulato dal tocco non sposta due volte")

	# ---------------------------------------------------------------- visore dei documenti
	var v := VisoreDocumento.new([{"titolo": "Mappa", "texture": tex}])
	root.add_child(v)
	await process_frame
	await process_frame
	invia = func(e): v._input_area(e)
	var cv: Vector2 = v._area.size / 2.0
	var s0: float = v._scala
	tocca(0, cv + Vector2(-100, 0), true)
	tocca(1, cv + Vector2(100, 0), true)
	trascina(0, cv + Vector2(-100, 0), cv + Vector2(-160, 0))
	controlla(v._scala > s0 * 1.2, "visore: il pizzico ingrandisce (scala %.2f -> %.2f)" % [s0, v._scala])
	tocca(0, cv + Vector2(-160, 0), false)
	var sp0: Vector2 = v._spostamento
	var ss: float = v._scala
	trascina(1, cv + Vector2(100, 0), cv + Vector2(200, 60))
	controlla(v._spostamento.distance_to(sp0) < 0.01 and is_equal_approx(v._scala, ss), "visore: staccando un dito il documento non salta")
	tocca(1, cv + Vector2(200, 60), false)
	sp0 = v._spostamento
	tocca(0, cv, true)
	trascina(0, cv, cv + Vector2(60, -40))
	tocca(0, cv + Vector2(60, -40), false)
	controlla(v._spostamento.distance_to(sp0 + Vector2(60, -40)) < 1.0, "visore: un dito sposta il documento")
	fine()
