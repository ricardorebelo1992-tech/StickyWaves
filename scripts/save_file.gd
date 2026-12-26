class_name SaveFile
## Safe reading and writing of the game's JSON files (save, till, ad counts).
## Writes go to a temp file first and are renamed over the old one, so a crash or a full
## disk mid-write never leaves half a file. The readers below turn whatever a damaged or
## hand-edited file holds into the type the game expects, so loading never stops halfway.


## The biggest count the game keeps (shavings, Ink, stats, prices): far below int64's 9.2e18, so
## adding two of them can't wrap round to a negative number. Endless Last Page rewards grow
## exponentially and used to overflow (a save at Book 103 showed -5654.3Q shavings).
const MAX_COUNT := 4000000000000000000


## A float amount as a count: rounded down, clamped to +-MAX_COUNT (NaN is 0). `int()` of a
## float past int64 gives a huge negative number instead.
static func count(x: float) -> int:
	if is_nan(x):
		return 0
	return int(clampf(floorf(x), -MAX_COUNT, MAX_COUNT))


## `a + b` for counts, clamped to +-MAX_COUNT instead of wrapping round.
static func add(a: int, b: int) -> int:
	if b > 0 and a > MAX_COUNT - b:
		return MAX_COUNT
	if b < 0 and a < -MAX_COUNT - b:
		return -MAX_COUNT
	return clampi(a + b, -MAX_COUNT, MAX_COUNT)


## Writes `data` as JSON to `path` atomically. True if it worked.
static func write_json(path: String, data: Variant) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_string(JSON.stringify(data))
	f.close()
	if not ok:
		DirAccess.remove_absolute(_abs(tmp))
		return false
	return DirAccess.rename_absolute(_abs(tmp), _abs(path)) == OK


## The dictionary in the JSON file at `path`, or {} if it's missing or unreadable. Falls
## back to a leftover temp file if the main one is gone (a write cut off before its rename).
static func read_json(path: String) -> Dictionary:
	for p: String in [path, path + ".tmp"]:
		if FileAccess.file_exists(p):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
			if parsed is Dictionary:
				return parsed
	return {}


## True if there's anything at `path` to read (the file or its leftover temp file).
static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".tmp")


## Removes the file at `path` and any leftover temp file.
static func remove(path: String) -> void:
	for p: String in [path, path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(_abs(p))


static func _abs(path: String) -> String:
	return ProjectSettings.globalize_path(path)


## `v` if it's a dictionary, else {}.
static func dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


## `v` if it's an array, else [].
static func arr(v: Variant) -> Array:
	return v if v is Array else []


## `v` as a whole number if it's a finite number, else `fallback`.
static func num(v: Variant, fallback := 0) -> int:
	if v is int:
		return v
	if v is float and is_finite(v):
		return int(clampf(v, -9.0e18, 9.0e18))
	return fallback


## `v` as a float if it's a finite number, else `fallback`.
static func real(v: Variant, fallback := 0.0) -> float:
	if (v is float and is_finite(v)) or v is int:
		return float(v)
	return fallback


## `v` if it's text, else `fallback`.
static func text(v: Variant, fallback := "") -> String:
	return String(v) if v is String or v is StringName else fallback


## `v` if it's true/false (or a number: 0 is false), else `fallback`.
static func flag(v: Variant, fallback := false) -> bool:
	if v is bool:
		return v
	if v is int or v is float:
		return v != 0
	return fallback


## The text items of `v` (anything else in it is dropped; not an array gives []).
static func strings(v: Variant) -> Array:
	var out: Array = []
	for x: Variant in arr(v):
		if x is String or x is StringName:
			out.append(String(x))
	return out
