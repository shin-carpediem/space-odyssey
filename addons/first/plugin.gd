@tool
extends EditorPlugin
# Web に書き出すたびに、先に組み立てる描き方の表 (web/first.gz) を隣に置く。手で書き出しても、確認用でも、公開でも、忘れずに入る (README の「読み込みを縮める仕掛け」)
class Table extends EditorExportPlugin:
	func _get_name() -> String: return "first"
	func _export_begin(features: PackedStringArray, _debug: bool, path: String, _flags: int) -> void:
		if "web" in features and DirAccess.copy_absolute("res://web/first.gz", path.get_base_dir().path_join("first.gz")) != OK: push_error("web/first.gz を置けない")
var _table := Table.new()
func _enter_tree() -> void: add_export_plugin(_table)
func _exit_tree() -> void: remove_export_plugin(_table)
