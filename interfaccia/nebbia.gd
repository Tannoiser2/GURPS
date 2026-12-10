class_name NebbiaMappa
extends Control
## Le parti di una mappa che i giocatori non hanno ancora scoperto. Sta
## sopra l'immagine e sotto i segnaposti, e si ingrandisce con la mappa.
##
## "buio": la zona e' scurita, si intuisce appena che c'e' qualcosa.
## "ritaglio": la zona e' tagliata via dalla carta, si vede il tavolo sotto.
## Quando una zona si scopre, svanisce piano invece di sparire di colpo.

const SFUMATURA := 4
const MAX_FORI := 64

var _zone: Dictionary = {}
## Il velo: tutta la mappa e' al buio tranne dei "fori" attorno ai luoghi
## che il gruppo conosce. id -> {pos, raggio, forza (dove arrivare), ora}.
var _fori: Dictionary = {}
var _velo: ColorRect
var _con_velo: bool = false

const SHADER_VELO := """
shader_type canvas_item;
uniform vec2 dim = vec2(100.0);
uniform int n = 0;
uniform vec4 fori[64];
uniform float opacita = 0.985;
uniform sampler2D maschera : filter_linear, hint_default_black;
uniform bool con_maschera = false;
uniform vec2 passo_maschera = vec2(0.002);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float rumore(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 p = UV * dim;
	float vis = 0.0;
	float r1 = rumore(p * 0.018) * 0.7 + rumore(p * 0.06) * 0.3;
	for (int i = 0; i < 64; i++) {
		if (i >= n) { break; }
		vec4 f = fori[i];
		if (f.w <= 0.001) { continue; }
		float d = distance(p, f.xy) + (r1 - 0.5) * f.z * 0.45;
		float v = 1.0 - smoothstep(f.z * 0.55, f.z, d);
		vis = max(vis, v * f.w);
	}
	if (con_maschera) {
		// Le stanze scoperte, con i bordi un po' sfumati.
		float m = 0.0;
		for (int dx = -2; dx <= 2; dx++) {
			for (int dy = -2; dy <= 2; dy++) {
				m += texture(maschera, UV + vec2(float(dx), float(dy)) * passo_maschera).r;
			}
		}
		vis = max(vis, m / 25.0);
	}
	float a = opacita * (1.0 - vis);
	COLOR = vec4(vec3(0.035, 0.028, 0.022) + r1 * 0.025, a);
}
"""


## Le stanze scoperte si disegnano, bianche su nero, in una vista a parte
## che fa da maschera al velo.
var _vista_stanze: SubViewport
var _poligoni: Dictionary = {}   # id stanza -> Polygon2D
const LATO_MASCHERA := 768.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vista_stanze = SubViewport.new()
	_vista_stanze.transparent_bg = false
	_vista_stanze.disable_3d = true
	_vista_stanze.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vista_stanze.size = Vector2i(64, 64)
	var fondo := ColorRect.new()
	fondo.color = Color.BLACK
	fondo.size = Vector2(4096, 4096)
	_vista_stanze.add_child(fondo)
	add_child(_vista_stanze)
	_velo = ColorRect.new()
	_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var materiale := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = SHADER_VELO
	materiale.shader = shader
	_velo.material = materiale
	_velo.visible = false
	add_child(_velo)
	set_process(false)


## Una mappa nuova: niente dissolvenze per le zone di quella vecchia.
func azzera() -> void:
	_zone = {}
	_fori = {}
	for id in _poligoni:
		_poligoni[id].queue_free()
	_poligoni = {}
	queue_redraw()


## Il velo sulla mappa. fori: [{id, pos (pixel), raggio (pixel), forza 0..1}].
## Senza velo (attivo falso) la mappa e' tutta scoperta, salvo le zone.
func imposta_velo(attivo: bool, fori: Array, dimensione: Vector2) -> void:
	_con_velo = attivo
	_velo.visible = attivo
	_velo.size = dimensione
	if not attivo:
		_fori = {}
		return
	var nuovi: Dictionary = {}
	for f in fori:
		var id: String = str(f["id"])
		var prima: Dictionary = _fori.get(id, {})
		var ora: float = float(prima.get("ora", 0.0 if not _fori.is_empty() else float(f["forza"])))
		nuovi[id] = {"pos": Vector2(f["pos"]), "raggio": float(f["raggio"]), "forza": float(f["forza"]), "ora": ora}
	# I fori che spariscono si richiudono piano.
	for id in _fori:
		if not nuovi.has(id) and float(_fori[id]["ora"]) > 0.01:
			var vecchio: Dictionary = _fori[id].duplicate()
			vecchio["forza"] = 0.0
			nuovi[id] = vecchio
	_fori = nuovi
	_aggiorna_velo()
	set_process(true)


## Le stanze scoperte: [{id, punti: [[x, y] in frazioni]}]. Le nuove si
## accendono piano; senza stanze la maschera non si usa.
func imposta_stanze(stanze: Array, dimensione: Vector2) -> void:
	var m: ShaderMaterial = _velo.material
	var scala: float = LATO_MASCHERA / maxf(maxf(dimensione.x, dimensione.y), 1.0)
	var lato := Vector2i(maxi(1, int(dimensione.x * scala)), maxi(1, int(dimensione.y * scala)))
	if _vista_stanze.size != lato:
		_vista_stanze.size = lato
	m.set_shader_parameter("passo_maschera", Vector2(2.0 / lato.x, 2.0 / lato.y))
	var restano: Dictionary = {}
	for s in stanze:
		var id: String = str(s.get("id", ""))
		restano[id] = true
		var poligono: Polygon2D = _poligoni.get(id)
		if poligono == null:
			poligono = Polygon2D.new()
			poligono.color = Color.WHITE
			# Le stanze gia' scoperte quando si apre la mappa non si accendono.
			poligono.modulate.a = 0.0 if not _poligoni.is_empty() else 1.0
			_vista_stanze.add_child(poligono)
			_poligoni[id] = poligono
			if poligono.modulate.a < 1.0 and is_inside_tree():
				create_tween().tween_property(poligono, "modulate:a", 1.0, 0.9)
		var punti := PackedVector2Array()
		for p in s.get("punti", []):
			punti.append(Vector2(float(p[0]) * lato.x, float(p[1]) * lato.y))
		poligono.polygon = punti
	for id in _poligoni.keys():
		if not restano.has(id):
			_poligoni[id].queue_free()
			_poligoni.erase(id)
	m.set_shader_parameter("con_maschera", not stanze.is_empty() or not _poligoni.is_empty())
	m.set_shader_parameter("maschera", _vista_stanze.get_texture())


## Quante stanze sono scoperte (per le prove).
func stanze_aperte() -> Array:
	return _poligoni.keys()


## Quanti fori sono aperti, e quanto (per le prove).
func fori_aperti() -> Dictionary:
	var d: Dictionary = {}
	for id in _fori:
		if float(_fori[id]["forza"]) > 0.0:
			d[id] = float(_fori[id]["forza"])
	return d


func ha_velo() -> bool:
	return _con_velo


func _process(delta: float) -> void:
	var fermo: bool = true
	for id in _fori.keys():
		var f: Dictionary = _fori[id]
		var ora: float = move_toward(float(f["ora"]), float(f["forza"]), delta * 1.2)
		f["ora"] = ora
		if not is_equal_approx(ora, float(f["forza"])):
			fermo = false
		elif float(f["forza"]) <= 0.0:
			_fori.erase(id)
	_aggiorna_velo()
	if fermo:
		set_process(false)


func _aggiorna_velo() -> void:
	var dati := PackedVector4Array()
	for id in _fori:
		if dati.size() >= MAX_FORI:
			break
		var f: Dictionary = _fori[id]
		var crescita: float = clampf(float(f["ora"]), 0.0, 1.0)
		# Un foro che si apre si allarga, oltre a schiarirsi.
		var raggio: float = float(f["raggio"]) * (0.4 + 0.6 * crescita)
		dati.append(Vector4(f["pos"].x, f["pos"].y, raggio, crescita))
	var n: int = dati.size()
	while dati.size() < MAX_FORI:
		dati.append(Vector4.ZERO)
	var m: ShaderMaterial = _velo.material
	m.set_shader_parameter("dim", _velo.size)
	m.set_shader_parameter("n", n)
	m.set_shader_parameter("fori", dati)


func imposta(nebbie: Array, dimensione: Vector2) -> void:
	size = dimensione
	var ora: Dictionary = {}
	for n in nebbie:
		var id: String = str(n.get("id", ""))
		ora[id] = true
		var punti: PackedVector2Array = punti_di(n, dimensione)
		if _zone.has(id):
			_zone[id]["punti"] = punti
			if _zone[id]["via"]:
				_zone[id]["via"] = false
				_zone[id]["alfa"] = 1.0
		else:
			_zone[id] = {"punti": punti, "modo": str(n.get("modo", "buio")), "alfa": 1.0, "via": false}
	for id in _zone.keys():
		if not ora.has(id) and not _zone[id]["via"]:
			_zone[id]["via"] = true
			_svanisci(id)
	queue_redraw()


## Quante zone sono ancora coperte (per le prove).
func coperte() -> Array:
	return _zone.keys().filter(func(id): return not _zone[id]["via"])


static func punti_di(n: Dictionary, dimensione: Vector2) -> PackedVector2Array:
	var punti := PackedVector2Array()
	if n.has("punti"):
		for p in n["punti"]:
			punti.append(Vector2(float(p[0]), float(p[1])) * dimensione)
	else:
		var a: Array = n.get("area", [0, 0, 0, 0])
		for p in [[a[0], a[1]], [a[2], a[1]], [a[2], a[3]], [a[0], a[3]]]:
			punti.append(Vector2(float(p[0]), float(p[1])) * dimensione)
	return punti


func _svanisci(id: String) -> void:
	if not is_inside_tree():
		_zone.erase(id)
		return
	var t: Tween = create_tween()
	t.tween_method(func(v: float):
		if _zone.has(id):
			_zone[id]["alfa"] = v
			queue_redraw(), 1.0, 0.0, 0.9)
	t.finished.connect(func():
		if _zone.has(id) and _zone[id]["via"]:
			_zone.erase(id)
			queue_redraw())


func _draw() -> void:
	for id in _zone:
		var z: Dictionary = _zone[id]
		var alfa: float = z["alfa"]
		if alfa <= 0.0 or z["punti"].size() < 3:
			continue
		if z["modo"] == "ritaglio":
			# Il foglio tagliato: si vede il legno del tavolo, con l'ombra del bordo.
			for k in range(SFUMATURA, 0, -1):
				for allargato in Geometry2D.offset_polygon(z["punti"], k * 2.0):
					draw_colored_polygon(allargato, Color(0, 0, 0, 0.12 * alfa))
			draw_colored_polygon(z["punti"], Color(Stile.FONDO, alfa))
			var bordo: PackedVector2Array = z["punti"].duplicate()
			bordo.append(z["punti"][0])
			draw_polyline(bordo, Color(Stile.OTTONE, 0.35 * alfa), 2.0)
		else:
			# Il buio: bordi sfumati, cuore quasi nero.
			for k in range(SFUMATURA, 0, -1):
				for allargato in Geometry2D.offset_polygon(z["punti"], k * 5.0):
					draw_colored_polygon(allargato, Color(0.03, 0.025, 0.02, 0.18 * alfa))
			draw_colored_polygon(z["punti"], Color(0.03, 0.025, 0.02, 0.86 * alfa))
