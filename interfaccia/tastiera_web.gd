class_name TastieraWeb
extends Node
## Sul browser dell'iPad la tastiera compare solo se si tocca un vero campo
## di testo della pagina: Godot disegna i suoi campi dentro il canvas, e la
## tastiera arrivava una volta si' e dieci no. Qui ogni LineEdit e TextEdit
## visibile riceve, sopra di se', un campo HTML vero, nella stessa posizione e
## con lo stesso stile; quello che si scrive torna nel campo di Godot.
##
## Fuori dal browser non fa niente.

const SCRIPT_JS := """
(function () {
  if (window.gurpsCampi) return;
  var campi = {};
  var eventi = [];
  function crea(id, multiriga) {
    var c = document.createElement(multiriga ? 'textarea' : 'input');
    if (!multiriga) c.type = 'text';
    c.setAttribute('autocomplete', 'off');
    c.setAttribute('autocorrect', 'on');
    c.setAttribute('autocapitalize', 'sentences');
    c.setAttribute('spellcheck', 'true');
    var s = c.style;
    s.position = 'fixed'; s.zIndex = 10; s.boxSizing = 'border-box'; s.margin = '0';
    s.padding = '0 10px'; s.border = '1px solid #3d556e'; s.borderRadius = '6px';
    s.background = '#121a23'; s.color = '#e8edf2'; s.outline = 'none';
    s.fontFamily = '-apple-system, Helvetica, Arial, sans-serif'; s.display = 'none';
    s.resize = 'none';
    if (multiriga) s.padding = '6px 10px';
    c.addEventListener('input', function () { eventi.push({id: id, tipo: 'testo', valore: c.value}); });
    c.addEventListener('keydown', function (e) {
      if (e.key === 'Enter' && !multiriga) {
        e.preventDefault();
        eventi.push({id: id, tipo: 'invio', valore: c.value});
      }
    });
    c.addEventListener('focus', function () { c.style.borderColor = '#e0533f'; });
    c.addEventListener('blur', function () { c.style.borderColor = '#3d556e'; });
    document.body.appendChild(c);
    campi[id] = c;
  }
  window.gurpsCampi = {
    aggiorna: function (json) {
      var dati = JSON.parse(json);
      var tela = document.getElementById('canvas');
      var r = tela.getBoundingClientRect();
      var k = r.width / tela.width;
      var visti = {};
      dati.forEach(function (d) {
        if (!campi[d.id]) crea(d.id, d.multiriga);
        var c = campi[d.id];
        visti[d.id] = true;
        var s = c.style;
        s.display = 'block';
        s.left = (r.left + d.x * k) + 'px'; s.top = (r.top + d.y * k) + 'px';
        s.width = (d.w * k) + 'px'; s.height = (d.h * k) + 'px';
        // Sotto i 16 punti Safari ingrandisce la pagina quando si tocca il campo.
        s.fontSize = Math.max(16, d.corpo * k) + 'px';
        c.placeholder = d.segnaposto; c.readOnly = !d.modificabile;
        c.maxLength = d.massimo > 0 ? d.massimo : 100000;
        if (!d.multiriga) c.type = d.segreto ? 'password' : 'text';
        if (document.activeElement !== c && c.value !== d.testo) c.value = d.testo;
      });
      for (var id in campi) {
        if (!visti[id]) {
          if (document.activeElement === campi[id]) campi[id].blur();
          campi[id].style.display = 'none';
        }
      }
    },
    eventi: function () { return JSON.stringify(eventi.splice(0)); },
    libera: function (id) { if (campi[id]) { campi[id].remove(); delete campi[id]; } },
    chiudi: function () { if (document.activeElement && document.activeElement.blur) document.activeElement.blur(); }
  };
})();
"""

var _attiva: bool = false
var _campi: Dictionary = {}
var _contatore: int = 0
var _cerca: float = 0.0


func _ready() -> void:
	_attiva = OS.has_feature("web")
	if _attiva:
		JavaScriptBridge.eval(SCRIPT_JS, true)


func _process(delta: float) -> void:
	if not _attiva:
		return
	_cerca -= delta
	if _cerca <= 0.0:
		_cerca = 0.25
		_trova_campi()
	for evento in JSON.parse_string(str(JavaScriptBridge.eval("window.gurpsCampi.eventi()", true))):
		_ricevi(evento)
	var dati: Array = []
	var trasforma: Transform2D = get_viewport().get_final_transform()
	for id in _campi.keys():
		var campo: Control = _campi[id]
		if not is_instance_valid(campo):
			_campi.erase(id)
			JavaScriptBridge.eval("window.gurpsCampi.libera('%s')" % id, true)
			continue
		if not _visibile(campo):
			continue
		var r: Rect2 = trasforma * campo.get_global_rect()
		var corpo: float = float(campo.get_theme_font_size("font_size")) * trasforma.get_scale().y
		var linea: LineEdit = campo as LineEdit
		dati.append({"id": id, "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y, "corpo": corpo,
			"testo": campo.text, "segnaposto": str(campo.get("placeholder_text")), "multiriga": linea == null,
			"modificabile": campo.editable, "segreto": linea != null and linea.secret,
			"massimo": linea.max_length if linea != null else 0})
	JavaScriptBridge.eval("window.gurpsCampi.aggiorna(%s)" % JSON.stringify(JSON.stringify(dati)), true)


func _trova_campi() -> void:
	var noti: Array = _campi.values()
	for campo in get_tree().root.find_children("*", "LineEdit", true, false) + get_tree().root.find_children("*", "TextEdit", true, false):
		if not noti.has(campo):
			_contatore += 1
			_campi["c%d" % _contatore] = campo


## Visibile, e non coperto da una finestra aperta sopra (velo, visore, scheda).
func _visibile(campo: Control) -> bool:
	if not campo.is_visible_in_tree() or campo.size.x < 4:
		return false
	var centro: Vector2 = campo.get_global_rect().get_center()
	# Una finestrella di scelte aperta sopra il campo.
	for f in get_viewport().get_embedded_subwindows():
		if f.visible and Rect2(f.position, f.size).intersects(campo.get_global_rect()):
			return false
	var cima: Node = campo
	while cima.get_parent() != null and cima.get_parent() != get_tree().root and cima.get_parent().get_parent() != get_tree().root:
		cima = cima.get_parent()
	var radice: Node = cima.get_parent()
	if radice == null:
		return true
	for i in range(cima.get_index() + 1, radice.get_child_count()):
		var sopra: Node = radice.get_child(i)
		if sopra is Control and sopra.visible and sopra.mouse_filter != Control.MOUSE_FILTER_IGNORE and sopra.get_global_rect().has_point(centro):
			return false
	return true


func _ricevi(evento: Dictionary) -> void:
	var campo: Control = _campi.get(str(evento.get("id", "")))
	if campo == null or not is_instance_valid(campo):
		return
	var valore: String = str(evento.get("valore", ""))
	if campo.text != valore:
		campo.text = valore
		if campo is LineEdit:
			campo.caret_column = valore.length()
			campo.text_changed.emit(valore)
		else:
			campo.text_changed.emit()
	if evento.get("tipo", "") == "invio" and campo is LineEdit:
		campo.text_submitted.emit(valore)


## Chiude la tastiera (per esempio dopo aver mandato il testo).
func chiudi() -> void:
	if _attiva:
		JavaScriptBridge.eval("window.gurpsCampi.chiudi()", true)
