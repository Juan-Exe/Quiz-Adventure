extends RefCounted
## Un único registro por perfil de Windows. DPAPI se ejecuta con el usuario actual.
static var ruta := "user://sesion_windows.dat"
const PROGRAMA := """
$ErrorActionPreference = 'Stop'
try {
    Add-Type -AssemblyName System.Security
    $modo = [Console]::ReadLine()
    $datos = [Convert]::FromBase64String([Console]::ReadLine())
    if ($modo -eq 'guardar') {
        $resultado = [Security.Cryptography.ProtectedData]::Protect($datos, $null, 'CurrentUser')
    } else {
        $resultado = [Security.Cryptography.ProtectedData]::Unprotect($datos, $null, 'CurrentUser')
    }
    [Console]::WriteLine([Convert]::ToBase64String($resultado))
} catch { [Console]::WriteLine('') }
"""

static func transformar(modo: String, datos: String) -> String:
	if OS.get_name() != "Windows":
		return ""
	# Nunca pasar credenciales en los argumentos del proceso.
	var exe := OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	var proceso := OS.execute_with_pipe(exe, ["-NoLogo", "-NoProfile", "-NonInteractive", "-Command", PROGRAMA])
	if proceso.is_empty():
		return ""
	var canal: FileAccess = proceso.stdio
	canal.store_line(modo)
	canal.store_line(datos)
	return canal.get_line().strip_edges()

static func borrar() -> void:
	if FileAccess.file_exists(ruta):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))

static func guardar(url: String, token: String) -> bool:
	borrar()
	var contenido := JSON.stringify({"url":url, "token":token})
	var cifrado := transformar("guardar", Marshalls.utf8_to_base64(contenido))
	if cifrado.is_empty():
		return false
	var archivo := FileAccess.open(ruta, FileAccess.WRITE)
	return archivo != null and archivo.store_string(cifrado)

static func leer(url: String) -> String:
	if not FileAccess.file_exists(ruta):
		return ""
	var archivo := FileAccess.open(ruta, FileAccess.READ)
	if archivo == null or archivo.get_length() > 4096:
		return ""
	var cifrado := archivo.get_line()
	if cifrado.is_empty():
		return ""
	var claro := transformar("leer", cifrado)
	if claro.is_empty():
		return ""
	var datos = JSON.parse_string(Marshalls.base64_to_utf8(claro))
	if datos is Dictionary and datos.get("url") == url and datos.get("token") is String:
		return datos.token
	return ""
