extends SceneTree
## Repack imported meshes in an isolated exported game, never in the editor.
## Retain the original nodes, materials, skinning and collision resources.
var embedded := 0
var shadows := 0
var compacted := 0
var old_vertices := 0
var kept_vertices := 0
var seen := {}
var ok := true


func shrink_material(mat: Material) -> void:
	if not mat is StandardMaterial3D:
		return
	for slot in BaseMaterial3D.TEXTURE_MAX:
		var tex := (mat as StandardMaterial3D).get_texture(slot)
		if not tex is ImageTexture or seen.has(tex):
			continue
		seen[tex] = true
		var img := tex.get_image()
		if not img:
			ok = false
			return
		var edge := maxi(img.get_width(), img.get_height())
		if edge > 512:
			var scale := 512.0 / edge
			img.resize(maxi(1, roundi(img.get_width()*scale)), maxi(1, roundi(img.get_height()*scale)), Image.INTERPOLATE_LANCZOS)
			tex.set_image(img)
			embedded += 1


func gather(data: PackedByteArray, start: int, stride: int, indices: PackedInt32Array) -> PackedByteArray:
	var result := PackedByteArray()
	if stride > 0:
		for i in indices:
			var begin := start + i * stride
			result.append_array(data.slice(begin, begin+stride))
	return result


func compact(s: Dictionary) -> bool:
	var n := int(s.vertex_count)
	if n < 8000 or not s.has("lods") or not s.has("index_data") or s.has("blend_shapes") or s.has("meshlet_data"):
		return false
	var lods: Array = s.lods
	var level := -1
	# Use only built-in detail levels with a small distance threshold.
	var limit := (s.aabb as AABB).size.length() * 0.008
	for j in range(0, lods.size(), 2):
		if float(lods[j]) <= limit:
			level = j
	if level == -1:
		return false
	var width := RenderingServer.mesh_surface_get_format_index_stride(s.format, n)
	var pos := RenderingServer.mesh_surface_get_format_vertex_stride(s.format, n)
	var normal := RenderingServer.mesh_surface_get_format_normal_tangent_stride(s.format, n)
	var attr := RenderingServer.mesh_surface_get_format_attribute_stride(s.format, n)
	var skin := RenderingServer.mesh_surface_get_format_skin_stride(s.format, n)
	if (width != 2 and width != 4) or s.vertex_data.size() != (pos + normal) * n:
		return false
	if (attr > 0 and s.attribute_data.size() != attr*n) or (skin > 0 and s.skin_data.size() != skin*n):
		return false
	var used := PackedInt32Array()
	var remap := PackedInt32Array()
	remap.resize(n)
	remap.fill(-1)
	var buffers := []
	for j in range(level+1, lods.size(), 2):
		var data: PackedByteArray = lods[j]
		var ids := PackedInt32Array()
		for off in range(0, data.size(), width):
			var idx := data.decode_u16(off) if width == 2 else data.decode_u32(off)
			if idx >= n:
				return false
			if remap[idx] == -1:
				remap[idx] = used.size()
				used.append(idx)
			ids.append(remap[idx])
		buffers.append(ids)
	var count := used.size()
	if count == 0 or count > n * 0.92:
		return false
	var newwidth := RenderingServer.mesh_surface_get_format_index_stride(s.format, count)
	var smaller := []
	for j in buffers.size():
		var data := PackedByteArray()
		var ids: PackedInt32Array = buffers[j]
		if newwidth == 2:
			data.resize(2*ids.size())
			for k in ids.size():
				data.encode_u16(k*2,ids[k])
		else:
			data = ids.to_byte_array()
		if j == 0:
			s.index_data = data
			s.index_count = ids.size()
		else:
			smaller.append(lods[level+2*j])
			smaller.append(data)
	s.erase("lods")
	if not smaller.is_empty():
		s.lods = smaller
	var vertices := gather(s.vertex_data,0,pos,used)
	vertices.append_array(gather(s.vertex_data,n*pos,normal,used))
	s.vertex_data = vertices
	if attr > 0:
		s.attribute_data = gather(s.attribute_data,0,attr,used)
	if skin > 0:
		s.skin_data = gather(s.skin_data,0,skin,used)
	s.vertex_count = count
	old_vertices += n
	kept_vertices += count
	compacted += 1
	return true


func process_mesh(mesh: ArrayMesh) -> void:
	if seen.has(mesh):
		return
	seen[mesh] = true
	if mesh.shadow_mesh:
		mesh.shadow_mesh = null
		shadows += 1
	var surfaces: Array = mesh.get("_surfaces")
	var changed := false
	for surface in surfaces:
		shrink_material(surface.get("material"))
		if not mesh.get_blend_shape_count() and compact(surface):
			changed = true
	if changed:
		mesh.clear_surfaces()
		mesh.set("_surfaces",surfaces)
		if mesh.get_surface_count() != surfaces.size():
			ok = false


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not FileAccess.file_exists("res://release_ids.txt"):
		quit(2)
		return
	var dest := args[0]
	var saved := 0
	for f in DirAccess.get_files_at("res://.godot/imported"):
		if not f.ends_with(".scn"):
			continue
		var path := "res://.godot/imported/" + f
		var original := FileAccess.open(path,FileAccess.READ)
		if original.get_length() < 150000:
			continue
		var scene: PackedScene = load(path)
		var state := scene.get_state()
		var before := embedded + shadows + compacted
		seen.clear()
		for i in state.get_node_count():
			for j in state.get_node_property_count(i):
				var value = state.get_node_property_value(i,j)
				if value is ArrayMesh:
					process_mesh(value)
				elif value is StandardMaterial3D:
					shrink_material(value)
		if embedded + shadows + compacted == before:
			continue
		var out_path := dest.path_join(f)
		if not ok or ResourceSaver.save(scene, out_path, ResourceSaver.FLAG_COMPRESS) != OK:
			printerr("Failed to pack ", f)
			quit(2)
			return
		var copy: PackedScene = ResourceLoader.load(out_path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE)
		if not copy or copy.get_state().get_node_count() != state.get_node_count():
			printerr("Scene round trip failed ", f)
			quit(3)
			return
		saved += 1
	seen.clear()
	print("ATLAS_LITE scenes=",saved," images=",embedded," shadows=",shadows," compacted=",compacted," vertices=",old_vertices," -> ",kept_vertices)
	quit(0 if embedded == 22 and compacted > 0 else 4)
