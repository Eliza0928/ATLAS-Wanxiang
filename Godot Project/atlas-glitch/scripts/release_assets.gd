extends Node

# Only the source checkout needs the companion art pack. The Windows build
# already contains these resources and an artist checkout can supply raw GLBs.
func _init() -> void:
	mount()

static func mount() -> void:
	var pack := "res://release_assets.pck"
	if not FileAccess.file_exists("res://release_ids.txt") and FileAccess.file_exists(pack):
		if not ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(pack), false):
			push_error("无法加载 v1.0.0 运行资源包")
	if not FileAccess.file_exists("res://release_ids.txt"): return
	for line in FileAccess.get_file_as_string("res://release_ids.txt").split("\n", false):
		var split := line.find(" ")
		var token := line.left(split)
		var uid := ResourceUID.text_to_id(token) if token.begins_with("uid://") else token.to_int()
		if not ResourceUID.has_id(uid):
			ResourceUID.add_id(uid, line.substr(split + 1))
