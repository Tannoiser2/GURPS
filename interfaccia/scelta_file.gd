class_name SceltaFile
extends RefCounted
## Scegliere file e scaricarne. Sul web un selettore di file si apre solo se
## il tocco arriva a un vero elemento della pagina: sopra il pulsante disegnato
## dal gioco si posa un campo file invisibile, della stessa misura.

const POSA := """
(function (x, y, w, h, accetta) {
	var tela = document.querySelector('canvas');
	var r = tela.getBoundingClientRect();
	var campo = document.getElementById('gurps-file');
	if (!campo) {
		campo = document.createElement('input');
		campo.id = 'gurps-file';
		campo.type = 'file';
		campo.multiple = true;
		campo.style.position = 'fixed';
		campo.style.opacity = '0';
		campo.style.zIndex = '10';
		campo.style.cursor = 'pointer';
		window.gurpsFile = null;
		campo.onchange = async function () {
			var esito = [];
			for (const f of campo.files) {
				const u = new Uint8Array(await f.arrayBuffer());
				let testo = '';
				for (let k = 0; k < u.length; k += 0x8000) {
					testo += String.fromCharCode.apply(null, u.subarray(k, k + 0x8000));
				}
				esito.push({ nome: f.name, dati: btoa(testo) });
			}
			window.gurpsFile = JSON.stringify(esito);
		};
		document.body.appendChild(campo);
	}
	campo.accept = accetta;
	campo.style.left = (r.left + x * r.width) + 'px';
	campo.style.top = (r.top + y * r.height) + 'px';
	campo.style.width = (w * r.width) + 'px';
	campo.style.height = (h * r.height) + 'px';
})(%f, %f, %f, %f, '%s');
"""
const TOGLI := "var c = document.getElementById('gurps-file'); if (c) { c.remove(); } window.gurpsFile = null;"


## Tiene il campo file sopra il pulsante finche' "ancora" risponde vero, e
## restituisce i file scelti: [{nome, dati: PackedByteArray}]. Fuori dal
## browser apre il selettore di sistema quando si preme il pulsante.
static func attendi(pulsante: Button, accetta: String, ancora: Callable) -> Array:
	if not OS.has_feature("web"):
		return await _di_sistema(pulsante, accetta, ancora)
	var albero: SceneTree = pulsante.get_tree()
	var scelti: String = ""
	JavaScriptBridge.eval(TOGLI, true)
	while ancora.call() and is_instance_valid(pulsante) and pulsante.is_visible_in_tree() and scelti.is_empty():
		var vista: Vector2 = pulsante.get_viewport().get_visible_rect().size
		var r: Rect2 = pulsante.get_global_rect()
		JavaScriptBridge.eval(POSA % [r.position.x / vista.x, r.position.y / vista.y, r.size.x / vista.x, r.size.y / vista.y, accetta], true)
		await albero.create_timer(0.3).timeout
		var letto: Variant = JavaScriptBridge.eval("window.gurpsFile || ''", true)
		scelti = str(letto) if letto != null else ""
	JavaScriptBridge.eval(TOGLI, true)
	var esito: Array = []
	var elenco: Variant = JSON.parse_string(scelti) if not scelti.is_empty() else null
	for voce in (elenco if typeof(elenco) == TYPE_ARRAY else []):
		esito.append({"nome": voce["nome"], "dati": Marshalls.base64_to_raw(voce["dati"])})
	return esito


static func _di_sistema(pulsante: Button, accetta: String, ancora: Callable) -> Array:
	await pulsante.pressed
	if not ancora.call():
		return []
	var finestra := FileDialog.new()
	finestra.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	finestra.access = FileDialog.ACCESS_FILESYSTEM
	finestra.use_native_dialog = true
	finestra.filters = PackedStringArray(Array(accetta.split(",")).map(func(e): return "*" + e.strip_edges()))
	pulsante.add_child(finestra)
	finestra.popup_centered_ratio(0.6)
	var percorsi: Array = []
	finestra.files_selected.connect(func(p): percorsi.append_array(Array(p)))
	await finestra.visibility_changed
	await pulsante.get_tree().process_frame
	finestra.queue_free()
	var esito: Array = []
	for percorso in percorsi:
		esito.append({"nome": str(percorso).get_file(), "dati": FileAccess.get_file_as_bytes(percorso)})
	return esito


## Fa scaricare dei byte come file. Fuori dal browser li salva in Download.
static func scarica(byte: PackedByteArray, nome: String, tipo: String = "application/zip") -> String:
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(byte, nome, tipo)
		return nome
	var cartella: String = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	var percorso: String = cartella.path_join(nome)
	var f := FileAccess.open(percorso, FileAccess.WRITE)
	if f != null:
		f.store_buffer(byte)
	return percorso
