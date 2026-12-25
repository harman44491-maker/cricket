extends SceneTree
## Runs a scene or a script inside the project with the autoloads loaded.
##   godot --headless --path . --script tools/run.gd -- res://scenes/Match.tscn --auto-match
##   godot --headless --path . --script tools/run.gd -- res://tests/foo.gd arg1
## A SceneTree-script is never the "current scene", so command line user
## arguments work here (they do not with --script tools of type SceneTree that
## call set_current_scene).

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var target := ""
	for a in args:
		if a.begins_with("res://") or a.begins_with("user://"):
			target = a
			break
	if target == "":
		printerr("run.gd: no target given")
		quit(2)
		return
	if target.ends_with(".tscn"):
		var ps := load(target)
		if ps == null:
			printerr("run.gd: cannot load " + target)
			quit(2)
			return
		change_scene_to_packed(ps)
	else:
		var sc = load(target)
		if sc == null:
			printerr("run.gd: cannot load " + target)
			quit(2)
			return
		var inst = sc.new()
		if inst is Node:
			root.add_child(inst)
