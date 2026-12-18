extends Node
## Cloud save, guest first: the game signs in silently as an anonymous Firebase user and keeps
## a copy of the notebook (as a save code) in Firestore at saves/<uid>. Linking Google/Apple
## sign-in comes later, on top of the same guest account.
## Hall of Fame: alongside each backup, the furthest page goes to scores/<uid> under a made-up
## guest name ("Sleepy Pencil #4821"), unless the player hid it in Settings.
## Off until data/cloud.json has a Firebase API key and project id (docs/cloud_save_setup.md),
## and always off in headless runs. It talks to Firebase over plain HTTPS (REST), so it works the
## same on the web, Android and iOS with no plugin.

signal status_changed

const CONFIG_PATH := "res://data/cloud.json"
const ACCOUNT_PATH := "user://cloud_account.json"

enum State { OFF, SIGNING_IN, READY, ERROR }

var state := State.OFF
var status := "" ## A short line for Settings: "Backed up 2 minutes ago", "Can't reach the cloud".
var last_backup := 0.0 ## Unix time of the last successful upload.
var config: Dictionary = {}
var uid := ""
var _id_token := ""
var _refresh_token := ""
var _token_expires := 0.0
var _timer := 0.0
var _busy := false
var _posted_score := {} ## The last score sent to scores/<uid>, to skip resending the same one.

const NAME_ADJECTIVES := ["Sleepy", "Brave", "Wobbly", "Speedy", "Sticky", "Fuzzy", "Jolly", "Sneaky",
	"Mighty", "Tiny", "Grumpy", "Lucky", "Dizzy", "Bold", "Quiet", "Clever", "Shiny", "Messy", "Swift", "Cosy"]
const NAME_NOUNS := ["Pencil", "Eraser", "Crayon", "Quill", "Marker", "Doodle", "Sketch", "Inkwell",
	"Notebook", "Sharpener", "Ruler", "Stapler", "Highlighter", "Paperclip", "Compass", "Smudge"]


func _ready() -> void:
	config = load_config()
	if not is_configured() or DisplayServer.get_name() == "headless":
		return
	_load_account()
	Settings.changed.connect(func() -> void: if state == State.READY: post_score())
	start.call_deferred()


static func load_config() -> Dictionary:
	if not FileAccess.file_exists(CONFIG_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	return parsed if parsed is Dictionary else {}


func is_configured() -> bool:
	return String(config.get("firebase_api_key", "")) != "" and String(config.get("firebase_project_id", "")) != ""


func _process(delta: float) -> void:
	if state != State.READY:
		return
	_timer += delta
	if _timer >= float(config.get("upload_every_seconds", 120)):
		backup()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if state == State.READY:
			backup()


# --- The flow ---------------------------------------------------------------------

## Signs in (as a new guest the first time), then compares with the cloud copy: a cloud copy
## that's further along is loaded, otherwise this device's notebook is backed up.
func start() -> void:
	_set_state(State.SIGNING_IN, "Connecting…")
	if not await _ensure_token():
		_set_state(State.ERROR, "Can't reach the cloud. Your game still saves on this device.")
		return
	var remote := await download()
	if remote.has("error"):
		_set_state(State.ERROR, "Can't read your cloud save right now.")
		return
	_set_state(State.READY, "Connected")
	if not remote.is_empty() and SaveGame.is_ahead(remote, SaveGame.snapshot()):
		SaveGame.replace_with(remote)
		GameState.announce("Loaded your notebook from the cloud")
	await backup()


## Uploads this notebook now.
func backup() -> bool:
	_timer = 0.0
	if _busy or state != State.READY:
		return false
	_busy = true
	var ok := false
	if await _ensure_token():
		var data := SaveGame.snapshot()
		var res := await _request(_doc_url(), HTTPClient.METHOD_PATCH, JSON.stringify(firestore_doc(data)))
		ok = res["ok"]
	_busy = false
	if ok:
		last_backup = Time.get_unix_time_from_system()
		_set_state(State.READY, "Backed up")
		await post_score()
	else:
		_set_state(State.READY, "Couldn't back up just now; trying again soon.")
	return ok


## The cloud copy: {} if there's none yet, {"error": …} if it couldn't be read.
func download() -> Dictionary:
	if not await _ensure_token():
		return {"error": "auth"}
	var res := await _request(_doc_url(), HTTPClient.METHOD_GET)
	if res["code"] == 404:
		return {}
	if not res["ok"]:
		return {"error": res["code"]}
	return from_firestore_doc(res["body"])


## Deletes the cloud copy and the guest account (stores require this to be possible in-app).
## The notebook on this device stays.
func delete_account() -> bool:
	if not await _ensure_token():
		return false
	await _request(_doc_url(), HTTPClient.METHOD_DELETE)
	await _request(_score_url(), HTTPClient.METHOD_DELETE)
	# The token goes in the body only: identitytoolkit refuses a Firebase token as a Bearer header.
	var res := await _request(_auth_url("accounts:delete"), HTTPClient.METHOD_POST, JSON.stringify({"idToken": _id_token}), false)
	if res["ok"]:
		uid = ""
		_id_token = ""
		_refresh_token = ""
		if FileAccess.file_exists(ACCOUNT_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(ACCOUNT_PATH))
		_set_state(State.OFF, "Cloud save deleted.")
	return res["ok"]


# --- Hall of Fame -------------------------------------------------------------------

## Sends this player's furthest page to the Hall of Fame (or takes it down if they hid it).
func post_score() -> void:
	if state != State.READY or not await _ensure_token():
		return
	if not Settings.hall_of_fame:
		if _posted_score.get("hidden") != true:
			await _request(_score_url(), HTTPClient.METHOD_DELETE)
			_posted_score = {"hidden": true}
		return
	var doc := score_doc(uid, SaveGame.snapshot())
	if doc == _posted_score:
		return
	var res := await _request(_score_url(), HTTPClient.METHOD_PATCH, JSON.stringify(doc))
	if res["ok"]:
		_posted_score = doc


## The best players, furthest page first: {"top": [{uid, name, best_line, edition}…], "rank": your
## place (0 if you're not listed)}, or {"error": …}.
func fetch_hall_of_fame(count := 25) -> Dictionary:
	if state != State.READY or not await _ensure_token():
		return {"error": "offline"}
	var query := {"structuredQuery": {"from": [{"collectionId": "scores"}],
		"orderBy": [{"field": {"fieldPath": "best_line"}, "direction": "DESCENDING"}], "limit": count}}
	var res := await _request(_documents_url() + ":runQuery", HTTPClient.METHOD_POST, JSON.stringify(query))
	if not res["ok"]:
		return {"error": res["code"]}
	var top := scores_from_query(res["body"].get("_list", []))
	var rank := 0
	if Settings.hall_of_fame:
		var mine: int = SaveGame.progress(SaveGame.snapshot())[0]
		var count_query := {"structuredAggregationQuery": {
			"structuredQuery": {"from": [{"collectionId": "scores"}], "where": {"fieldFilter": {
				"field": {"fieldPath": "best_line"}, "op": "GREATER_THAN", "value": {"integerValue": str(mine)}}}},
			"aggregations": [{"alias": "ahead", "count": {}}]}}
		var c := await _request(_documents_url() + ":runAggregationQuery", HTTPClient.METHOD_POST, JSON.stringify(count_query))
		if c["ok"]:
			rank = count_from_aggregation(c["body"].get("_list", [])) + 1
	return {"top": top, "rank": rank}


## A made-up guest name that's always the same for the same account: "Sleepy Pencil #4821".
static func guest_name(for_uid: String) -> String:
	var h := absi(for_uid.hash())
	return "%s %s #%04d" % [NAME_ADJECTIVES[h % NAME_ADJECTIVES.size()],
		NAME_NOUNS[(h / NAME_ADJECTIVES.size()) % NAME_NOUNS.size()], (h / 1000) % 10000]


## The Hall of Fame document for a player.
static func score_doc(for_uid: String, data: Dictionary) -> Dictionary:
	var p := SaveGame.progress(data)
	return {"fields": {
		"name": {"stringValue": guest_name(for_uid)},
		"best_line": {"integerValue": str(p[0])},
		"edition": {"integerValue": str(p[1])},
		"kills": {"integerValue": str(int(data.get("sketchbook", {}).get("stats", {}).get("kills", 0)))},
	}}


## Rows from a Firestore runQuery answer (a list of {"document": …}).
static func scores_from_query(rows: Array) -> Array:
	var out := []
	for r: Variant in rows:
		if not (r is Dictionary and r.has("document")):
			continue
		var doc: Dictionary = r["document"]
		var f: Dictionary = doc.get("fields", {})
		out.append({"uid": String(doc.get("name", "")).get_file(),
			"name": String(f.get("name", {}).get("stringValue", "A Doodler")),
			"best_line": int(f.get("best_line", {}).get("integerValue", "1")),
			"edition": int(f.get("edition", {}).get("integerValue", "1"))})
	return out


## The count from a Firestore runAggregationQuery answer.
static func count_from_aggregation(rows: Array) -> int:
	for r: Variant in rows:
		if r is Dictionary and r.has("result"):
			return int(r["result"].get("aggregateFields", {}).get("ahead", {}).get("integerValue", "0"))
	return 0


# --- Firestore document shape (pure, so tests can check it) -----------------------

## The Firestore document for a save: the save code, plus a few plain fields to read at a glance.
static func firestore_doc(data: Dictionary) -> Dictionary:
	var p := SaveGame.progress(data)
	return {"fields": {
		"code": {"stringValue": SaveGame.encode(data)},
		"best_line": {"integerValue": str(p[0])},
		"edition": {"integerValue": str(p[1])},
		"saved_at": {"integerValue": str(int(p[3]))},
	}}


## The save inside a Firestore document ({} if it holds none).
static func from_firestore_doc(doc: Dictionary) -> Dictionary:
	var code := String(doc.get("fields", {}).get("code", {}).get("stringValue", ""))
	return SaveGame.decode(code) if code != "" else {}


# --- Firebase Auth (anonymous guest + token refresh) ------------------------------

func _ensure_token() -> bool:
	if _id_token != "" and Time.get_unix_time_from_system() < _token_expires - 60.0:
		return true
	var res: Dictionary
	if _refresh_token != "":
		res = await _request("https://securetoken.googleapis.com/v1/token?key=" + String(config["firebase_api_key"]),
			HTTPClient.METHOD_POST, "grant_type=refresh_token&refresh_token=" + _refresh_token.uri_encode(), false,
			"application/x-www-form-urlencoded")
		if res["ok"]:
			_id_token = String(res["body"].get("id_token", ""))
			_refresh_token = String(res["body"].get("refresh_token", _refresh_token))
			uid = String(res["body"].get("user_id", uid))
			_token_expires = Time.get_unix_time_from_system() + float(res["body"].get("expires_in", 3600))
			_save_account()
			return true
	# No account yet (or it's gone): sign up as a new guest.
	res = await _request(_auth_url("accounts:signUp"), HTTPClient.METHOD_POST, JSON.stringify({"returnSecureToken": true}), false)
	if not res["ok"]:
		return false
	_id_token = String(res["body"].get("idToken", ""))
	_refresh_token = String(res["body"].get("refreshToken", ""))
	uid = String(res["body"].get("localId", ""))
	_token_expires = Time.get_unix_time_from_system() + float(res["body"].get("expiresIn", 3600))
	_save_account()
	return uid != ""


func _auth_url(action: String) -> String:
	return "https://identitytoolkit.googleapis.com/v1/%s?key=%s" % [action, String(config["firebase_api_key"])]


func _documents_url() -> String:
	return "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents" % String(config["firebase_project_id"])


func _doc_url() -> String:
	return _documents_url() + "/saves/" + uid


func _score_url() -> String:
	return _documents_url() + "/scores/" + uid


func _save_account() -> void:
	var f := FileAccess.open(ACCOUNT_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"uid": uid, "refresh_token": _refresh_token}))


func _load_account() -> void:
	if not FileAccess.file_exists(ACCOUNT_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ACCOUNT_PATH))
	if parsed is Dictionary:
		uid = String(parsed.get("uid", ""))
		_refresh_token = String(parsed.get("refresh_token", ""))


# --- HTTP ---------------------------------------------------------------------------

## One request; returns {"ok", "code", "body"} once it's done.
func _request(url: String, method: int, body := "", auth := true, content_type := "application/json") -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 20.0
	add_child(http)
	var headers := PackedStringArray(["Content-Type: " + content_type])
	if auth and _id_token != "":
		headers.append("Authorization: Bearer " + _id_token)
	if http.request(url, headers, method, body) != OK:
		http.queue_free()
		return {"ok": false, "code": 0, "body": {}}
	var result: Array = await http.request_completed
	http.queue_free()
	var code := int(result[1])
	var parsed: Variant = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
	return {"ok": int(result[0]) == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300, "code": code,
		"body": parsed if parsed is Dictionary else ({"_list": parsed} if parsed is Array else {})}


func _set_state(s: State, text: String) -> void:
	state = s
	status = text
	status_changed.emit()
