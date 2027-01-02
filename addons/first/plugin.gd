@tool
extends EditorPlugin
# Web に書き出すたびに、先に組み立てる描き方の表 (web/first.gz) と、読み込みの画面 (web/cover) を隣に置く。手で書き出しても、確認用でも、公開でも、忘れずに入る (README の「読み込みを縮める仕掛け」「読み込みの画面」)
class Table extends EditorExportPlugin:
	func _get_name() -> String: return "first"
	func _export_begin(features: PackedStringArray, _debug: bool, path: String, _flags: int) -> void:
		if not "web" in features: return
		var to := path.get_base_dir(); DirAccess.make_dir_recursive_absolute(to.path_join("cover"))
		for f in ["first.gz"] + Array(DirAccess.get_files_at("res://web/cover")).map(func(n): return "cover/" + n):
			if DirAccess.copy_absolute("res://web/" + f, to.path_join(f)) != OK: push_error("web/%s を置けない" % f)
var _table := Table.new()
func _enter_tree() -> void: add_export_plugin(_table)
func _exit_tree() -> void: remove_export_plugin(_table)
