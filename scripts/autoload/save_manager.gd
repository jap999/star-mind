extends Node
## Menyimpan progres per profil ke user://profil_<nama>.json.
## Kode progres = JSON terkompresi lalu base64, untuk pindah perangkat tanpa server.

const PREFIX := "user://profil_"


func slug(profile: String) -> String:
	var out := ""
	for ch in profile.strip_edges().to_lower():
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	return out if out != "" else "pemain"


func path_for(profile: String) -> String:
	return PREFIX + slug(profile) + ".json"


## Memuat profil bila ada; bila belum, membuat profil baru. Mengembalikan true bila memuat.
func load_or_create(profile: String) -> bool:
	GameState.player_name = profile.strip_edges().substr(0, 20)
	var path := path_for(profile)
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary and parsed.has("nodes"):
			var fresh := GameState.fresh_profile()
			for k in fresh:
				if not parsed.has(k):
					parsed[k] = fresh[k]
			GameState.data = parsed
			GameState.stats_changed.emit()
			return true
	GameState.data = GameState.fresh_profile()
	GameState.stats_changed.emit()
	return false


func save_current() -> void:
	if GameState.player_name == "":
		return
	var f := FileAccess.open(path_for(GameState.player_name), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(GameState.data))


func delete_profile(profile: String) -> void:
	var path := path_for(profile)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func export_code() -> String:
	var raw := JSON.stringify({"n": GameState.player_name, "d": GameState.data}).to_utf8_buffer()
	var packed := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	return "SI2.%d.%s" % [raw.size(), Marshalls.raw_to_base64(packed)]


func import_code(code: String) -> bool:
	var parts := code.strip_edges().split(".", false, 2)
	if parts.size() != 3 or parts[0] != "SI2" or not parts[1].is_valid_int():
		return false
	var raw := Marshalls.base64_to_raw(parts[2]).decompress(int(parts[1]), FileAccess.COMPRESSION_DEFLATE)
	var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if not (parsed is Dictionary) or not parsed.has("d") or not (parsed["d"] is Dictionary):
		return false
	var fresh := GameState.fresh_profile()
	for k in fresh:
		if not parsed["d"].has(k):
			parsed["d"][k] = fresh[k]
	GameState.player_name = String(parsed["n"]).substr(0, 20)
	GameState.data = parsed["d"]
	save_current()
	GameState.stats_changed.emit()
	return true
