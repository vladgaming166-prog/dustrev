class_name DirectoryClient
extends Node

signal listed(rows: Array, error: String)
signal registered(ok: bool, info: Dictionary, error: String)
signal looked_up(ok: bool, info: Dictionary, error: String)
signal removed(ok: bool, error: String)

var http: HTTPRequest
var _queue: Array = []
var _busy := false
var _job := {}


func _ready() -> void:
	http = HTTPRequest.new()
	http.timeout = 4.0
	add_child(http)
	http.request_completed.connect(_completed)


static func base_url() -> String:
	return SettingsManager.s("directory_url").strip_edges().trim_suffix("/")


static func offline_message() -> String:
	if base_url() == "":
		return "Public server discovery is unavailable. Set Directory URL in Settings. LAN join with an IP and room code still works."
	return ""


static func join_allowed(row: Dictionary) -> bool:
	if str(row.get("visibility", "")) != "public":
		return false
	if str(row.get("status", "online")) != "online":
		return false
	if int(row.get("players", 0)) >= int(row.get("max_players", 0)):
		return false
	var seen := int(row.get("last_seen", 0))
	if seen > 0 and Time.get_unix_time_from_system() - seen > 12:
		return false
	return str(row.get("host", "")) != "" and int(row.get("port", 0)) > 0


static func visible_public(rows: Array, query: String, mode: String) -> Array:
	var needle := query.strip_edges().to_lower()
	var wanted := ""
	if mode != "" and mode != "any":
		wanted = MatchRules.normalize(mode)
	var out: Array = []
	for row in rows:
		if not (row is Dictionary):
			continue
		var info: Dictionary = row
		if str(info.get("visibility", "")) != "public":
			continue
		if str(info.get("status", "online")) == "offline":
			continue
		var seen := int(info.get("last_seen", 0))
		if seen > 0 and Time.get_unix_time_from_system() - seen > 12:
			continue
		if wanted != "" and MatchRules.normalize(str(info.get("mode", ""))) != wanted:
			continue
		if needle != "" and not str(info.get("name", "")).to_lower().contains(needle):
			continue
		out.append(info)
	return out


func list_public(query: String, mode: String) -> void:
	if offline_message() != "":
		listed.emit([], offline_message())
		return
	var path := "/v1/servers?q=%s&mode=%s" % [query.uri_encode(), mode.uri_encode()]
	_enqueue(HTTPClient.METHOD_GET, path, "", "list")


func register(payload: Dictionary) -> void:
	if offline_message() != "":
		registered.emit(false, {}, offline_message())
		return
	_enqueue(HTTPClient.METHOD_POST, "/v1/servers", JSON.stringify(payload), "register")


func heartbeat(server_id: String, token: String, players: int) -> void:
	if base_url() == "" or server_id == "":
		return
	_enqueue(HTTPClient.METHOD_POST, "/v1/servers/%s/heartbeat" % server_id.uri_encode(), JSON.stringify({"token": token, "players": players}), "heartbeat")


func lookup(code: String) -> void:
	if offline_message() != "":
		looked_up.emit(false, {}, offline_message())
		return
	_enqueue(HTTPClient.METHOD_GET, "/v1/rooms/%s" % code.uri_encode(), "", "lookup")


func remove(server_id: String, token: String) -> void:
	if base_url() == "" or server_id == "":
		removed.emit(true, "")
		return
	_enqueue(HTTPClient.METHOD_DELETE, "/v1/servers/%s" % server_id.uri_encode(), JSON.stringify({"token": token}), "remove")


func _enqueue(method: int, path: String, body: String, kind: String) -> void:
	_queue.append({"method": method, "path": path, "body": body, "kind": kind})
	_pump()


func _pump() -> void:
	if _busy or _queue.is_empty() or http == null:
		return
	_busy = true
	_job = _queue.pop_front()
	var err := http.request(base_url() + str(_job["path"]), PackedStringArray(["Content-Type: application/json", "Accept: application/json"]), int(_job["method"]), str(_job["body"]))
	if err != OK:
		_busy = false
		_fail("Could not reach the server directory.")
		_pump()


func _completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	var kind := str(_job.get("kind", ""))
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	var info: Dictionary = parsed if parsed is Dictionary else {}
	if result != HTTPRequest.RESULT_SUCCESS:
		_fail("The server directory did not respond.")
	elif code >= 200 and code < 300:
		_ok(kind, info)
	else:
		_fail(str(info.get("error", "Directory request failed (%d)." % code)))
	_job = {}
	_pump()


func _ok(kind: String, info: Dictionary) -> void:
	match kind:
		"list":
			var rows: Array = []
			var raw = info.get("servers", [])
			if raw is Array:
				rows = raw
			listed.emit(rows, "")
		"register":
			registered.emit(true, info, "")
		"lookup":
			looked_up.emit(true, info, "")
		"remove":
			removed.emit(true, "")
		_:
			pass


func _fail(message: String) -> void:
	var kind := str(_job.get("kind", ""))
	match kind:
		"list":
			listed.emit([], message)
		"register":
			registered.emit(false, {}, message)
		"lookup":
			looked_up.emit(false, {}, message)
		"remove":
			removed.emit(false, message)
		_:
			pass
