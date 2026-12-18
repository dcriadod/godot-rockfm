extends SceneTree
## Hornea las mallas de los gladiadores en res://assets/meshes/ (se ejecuta en el PC, no en las gafas).
## Uso: godot --headless --xr-mode off --path . --script tools/bake_gladiators.gd [-- <voxel_m>]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var voxel := float(args[0]) if args.size() > 0 else 0.016
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(GladiatorAnatomy.MESH_DIR))
	var total := 0
	for kind in [0, 1]:
		for part in GladiatorAnatomy.PARTS:
			var t0 := Time.get_ticks_msec()
			var mesh := GladiatorAnatomy.build(kind, part, voxel)
			var tris := 0
			for s in mesh.get_surface_count():
				tris += mesh.surface_get_array_index_len(s) / 3
			total += tris
			var err := ResourceSaver.save(mesh, GladiatorAnatomy.mesh_path(kind, part), ResourceSaver.FLAG_COMPRESS)
			print("%s tipo %d %-6s %6d triángulos  %5d ms" % ["OK  " if err == OK else "FAIL", kind, part, tris, Time.get_ticks_msec() - t0])
	print("total: %d triángulos (dos gladiadores completos)" % total)
	quit()
