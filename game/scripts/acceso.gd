extends VBoxContainer
const Local := preload("res://scripts/sesion_local.gd")
var candidato := ""
var fallo_guardado := false
const Progreso := preload("res://scripts/checkpoint_cuenta.gd")
signal cambio
static var token := ""
static var estudiante := {}
static var origen := ""
var url := ""
var registro := false
var pendiente := ""
@onready var http: HTTPRequest = $Peticion

func _ready() -> void:
	url = owner.base_url
	if origen != url:
		_olvidar()
	$Abrir.pressed.connect(_abrir)
	$Crear.pressed.connect(_crear)
	$Volver.pressed.connect(_volver)
	$Alternar.pressed.connect(_alternar)
	$Enviar.pressed.connect(_enviar)
	$Clave.text_submitted.connect(func(_texto): _enviar())
	http.request_completed.connect(_respuesta)
	_mostrar(false)
	if token.is_empty():
		candidato = Local.leer(url)
	if not token.is_empty() or not candidato.is_empty():
		_pedir("sesion")

func _olvidar() -> void:
	Progreso.limpiar()
	candidato = ""
	token = ""
	estudiante = {}
	origen = ""

func _mostrar(formulario: bool) -> void:
	$Crear.visible = not formulario and token.is_empty()
	$Abrir.visible = not formulario
	$Abrir.text = "Iniciar sesión" if token.is_empty() else "Cerrar sesión"
	$Perfil.visible = not token.is_empty()
	$Cuenta.visible = not token.is_empty()
	$Cuenta.text = "Hola, " + str(estudiante.get("nombre", ""))
	for nodo in [$Correo, $Clave, $Enviar, $Alternar, $Volver]:
		nodo.visible = formulario
	$Nombre.visible = formulario and registro
	$Enviar.text = "Crear cuenta" if registro else "Entrar"
	$Alternar.text = "Ya tengo cuenta" if registro else "Crear cuenta"
	$Mensaje.hide()
	cambio.emit()

func _crear() -> void:
	registro = true
	_mostrar(true)
	$Nombre.grab_focus()

func _abrir() -> void:
	if token.is_empty():
		registro = false
		_mostrar(true)
		$Correo.grab_focus()
	else:
		Local.borrar()
		_pedir("cierre")

func _volver() -> void:
	for campo in [$Nombre, $Correo, $Clave]:
		campo.clear()
	_mostrar(false)

func _alternar() -> void:
	registro = not registro
	$Clave.clear()
	_mostrar(true)
	if registro:
		$Nombre.grab_focus()
	else:
		$Correo.grab_focus()

func _avisar(texto: String) -> void:
	$Mensaje.text = texto
	$Mensaje.show()

func _enviar() -> void:
	if pendiente != "":
		return
	var datos := {"correo": $Correo.text.strip_edges(), "clave": $Clave.text}
	if registro:
		datos.nombre = $Nombre.text.strip_edges()
	if datos.correo == "" or datos.clave == "" or (registro and datos.nombre == ""):
		_avisar("Completa todos los campos.")
		return
	$Clave.clear()
	_pedir("registro" if registro else "inicio", datos)

func _bloquear(accion: String) -> void:
	pendiente = accion
	for boton in [$Perfil, $Abrir, $Crear, $Enviar, $Alternar, $Volver]:
		boton.disabled = accion != ""
	for campo in [$Nombre, $Correo, $Clave]:
		campo.editable = accion == ""
	cambio.emit()

func _consultar_progreso() -> void:
	Progreso.limpiar()
	_pedir("checkpoint")

func _pedir(accion: String, datos := {}) -> void:
	if pendiente != "":
		return
	if accion == "sesion":
		Progreso.limpiar()
	_bloquear(accion)
	_avisar("Conectando…")
	var headers := PackedStringArray(["Content-Type: application/json"])
	if not token.is_empty():
		headers.append("Authorization: Bearer " + token)
	elif accion == "sesion" and not candidato.is_empty():
		headers.append("Authorization: Bearer " + candidato)
	var metodo := HTTPClient.METHOD_GET if accion in ["sesion", "checkpoint"] else HTTPClient.METHOD_POST
	var cuerpo := "" if datos.is_empty() else JSON.stringify(datos)
	var ruta := "/checkpoint" if accion == "checkpoint" else "/acceso/" + accion
	if accion == "inicio" and OS.get_name() == "Windows":
		ruta += "?recordar=true"
	if http.request(url + ruta, headers, metodo, cuerpo) != OK:
		_bloquear("")
		if accion == "cierre":
			_cerrar_local(false)
			return
		_avisar("No se pudo conectar con el servidor. Inténtalo de nuevo.")

func _cerrar_local(confirmado: bool) -> void:
	_olvidar()
	_volver()
	_avisar("Sesión cerrada." if confirmado else "Sesión cerrada aquí. El servidor no confirmó el cierre.")

func _respuesta(resultado: int, codigo: int, _headers: PackedStringArray, cuerpo: PackedByteArray) -> void:
	var accion := pendiente
	_bloquear("")
	if accion == "cierre":
		_cerrar_local(resultado == HTTPRequest.RESULT_SUCCESS and codigo in [204, 401])
		return
	if resultado != HTTPRequest.RESULT_SUCCESS:
		_avisar("Sin conexión. No se confirmó la operación. Vuelve a intentarlo.")
		return
	if codigo == 401 and accion in ["sesion", "checkpoint"]:
		Local.borrar()
		_olvidar()
		_volver()
		_avisar("Tu sesión venció. Vuelve a entrar.")
		return
	var datos = JSON.parse_string(cuerpo.get_string_from_utf8())
	if not datos is Dictionary:
		_avisar("Respuesta inesperada del servidor.")
	elif codigo >= 400:
		_avisar(str(datos.get("detail", "No se pudo completar la solicitud.")))
	elif accion == "registro" and codigo == 201:
		_alternar()
		_avisar("Cuenta creada. Escribe tu contraseña para entrar.")
		$Clave.grab_focus()
	elif accion == "inicio" and codigo == 200 and datos.has("token") and datos.has("estudiante"):
		candidato = ""
		token = datos.token
		fallo_guardado = not Local.guardar(url, token)
		origen = url
		estudiante = datos.estudiante
		_volver()
		_consultar_progreso()
	elif accion == "sesion" and codigo == 200:
		if not candidato.is_empty():
			token = candidato
			origen = url
			candidato = ""
		estudiante = datos
		_mostrar(false)
		_consultar_progreso()
	elif accion == "checkpoint" and codigo == 200:
		Progreso.recibir(datos)
		_mostrar(false)
		if fallo_guardado:
			_avisar("No se pudo recordar la sesión en este dispositivo.")
	else:
		_avisar("No se pudo completar la operación.")
