@tool
extends EditorPlugin

const EMBED_UNCOMPRESSED := 3
const EXTRACTED_EXTENSIONS := ["png", "jpg", "jpeg", "webp"]

var reimport_button: Button
var cleanup_button: Button
var status_dialog: AcceptDialog
var _is_auto_reimporting := false

func _enter_tree() -> void:
	var theme := EditorInterface.get_editor_theme()
	
	# 1. Create the toolbar button for manual batch reimports
	reimport_button = Button.new()
	reimport_button.text = "Reimport GLBs (Uncompressed)"
	reimport_button.tooltip_text = "Converts unconverted .glb files to 'Embed as Uncompressed', deletes extracted textures, and reimports."
	reimport_button.icon = theme.get_icon("Reload", "EditorIcons")
	reimport_button.pressed.connect(_on_manual_reimport_pressed)
	add_control_to_container(EditorPlugin.CONTAINER_TOOLBAR, reimport_button)
	
	# 2. Create the toolbar button to clean up leftover textures on already-converted GLBs
	cleanup_button = Button.new()
	cleanup_button.text = "Clean GLB Textures"
	cleanup_button.tooltip_text = "Deletes leftover extracted .png/.jpg/.webp textures belonging to already-converted .glb files."
	cleanup_button.icon = theme.get_icon("Remove", "EditorIcons")
	cleanup_button.pressed.connect(_on_cleanup_textures_pressed)
	add_control_to_container(EditorPlugin.CONTAINER_TOOLBAR, cleanup_button)
	
	# 3. Create the status popup dialog
	status_dialog = AcceptDialog.new()
	status_dialog.title = "GLB Tool Summary"
	EditorInterface.get_base_control().add_child(status_dialog)
	
	# 4. Listen for newly imported or modified files dropped into the project
	var fs := EditorInterface.get_resource_filesystem()
	fs.resources_reimported.connect(_on_resources_reimported)

func _exit_tree() -> void:
	var fs := EditorInterface.get_resource_filesystem()
	if fs.resources_reimported.is_connected(_on_resources_reimported):
		fs.resources_reimported.disconnect(_on_resources_reimported)
		
	if is_instance_valid(reimport_button):
		remove_control_from_container(EditorPlugin.CONTAINER_TOOLBAR, reimport_button)
		reimport_button.queue_free()
		
	if is_instance_valid(cleanup_button):
		remove_control_from_container(EditorPlugin.CONTAINER_TOOLBAR, cleanup_button)
		cleanup_button.queue_free()
		
	if is_instance_valid(status_dialog):
		status_dialog.queue_free()

# Triggered automatically when files are dropped into the project or reimported
func _on_resources_reimported(resources: PackedStringArray) -> void:
	if _is_auto_reimporting:
		return
		
	var glb_candidates: PackedStringArray = []
	for path in resources:
		if path.get_extension().to_lower() == "glb":
			glb_candidates.append(path)
			
	if not glb_candidates.is_empty():
		_process_glb_files(glb_candidates, true)

# Triggered when clicking the "Reimport GLBs (Uncompressed)" button
func _on_manual_reimport_pressed() -> void:
	var all_glbs: PackedStringArray = []
	_find_glb_files("res://", all_glbs)
	_process_glb_files(all_glbs, false)

# Triggered when clicking the "Clean GLB Textures" button
func _on_cleanup_textures_pressed() -> void:
	var all_glbs: PackedStringArray = []
	_find_glb_files("res://", all_glbs)
	
	if all_glbs.is_empty():
		_show_popup("No .glb files were found in the project.")
		return
		
	var deleted_textures_count := 0
	var skipped_unconverted := 0
	
	for glb_path in all_glbs:
		var import_path := glb_path + ".import"
		var config := ConfigFile.new()
		
		if config.load(import_path) == OK:
			var current_setting = config.get_value("params", "gltf/embedded_image_handling", 1)
			# Only delete textures if the GLB is already set to Embed as Uncompressed (3)
			if current_setting == EMBED_UNCOMPRESSED:
				deleted_textures_count += _cleanup_extracted_textures(glb_path)
			else:
				skipped_unconverted += 1
				
	if deleted_textures_count > 0:
		EditorInterface.get_resource_filesystem().scan()
		var msg := "Deleted %d leftover extracted texture(s) from converted .glb files." % deleted_textures_count
		if skipped_unconverted > 0:
			msg += "\nSkipped %d unconverted .glb file(s) that still rely on extracted textures." % skipped_unconverted
		_show_popup(msg)
	else:
		var msg := "No leftover extracted textures found for converted .glb files."
		if skipped_unconverted > 0:
			msg += "\n(Skipped %d unconverted .glb file(s) that still use extracted textures.)" % skipped_unconverted
		_show_popup(msg)

# Shared logic to filter, delete extracted textures, update .import files, and reimport
func _process_glb_files(glb_paths: PackedStringArray, is_automatic: bool) -> void:
	if glb_paths.is_empty():
		if not is_automatic:
			_show_popup("No .glb files were found in the project.")
		return

	var files_to_reimport: PackedStringArray = []
	var skipped_count := 0
	var deleted_textures_count := 0

	for glb_path in glb_paths:
		var import_path := glb_path + ".import"
		var config := ConfigFile.new()
		
		if config.load(import_path) == OK:
			var current_setting = config.get_value("params", "gltf/embedded_image_handling", 1)
			
			if current_setting == EMBED_UNCOMPRESSED:
				skipped_count += 1
				continue
			
			deleted_textures_count += _cleanup_extracted_textures(glb_path)
			
			config.set_value("params", "gltf/embedded_image_handling", EMBED_UNCOMPRESSED)
			config.save(import_path)
			files_to_reimport.append(glb_path)
		else:
			push_warning("Could not load .import file for: " + glb_path)

	if not files_to_reimport.is_empty():
		_is_auto_reimporting = true
		var fs := EditorInterface.get_resource_filesystem()
		fs.reimport_files(files_to_reimport)
		
		if deleted_textures_count > 0:
			fs.scan()
		_is_auto_reimporting = false
		
		var msg := "Converted and reimported %d .glb file(s) with uncompressed embedded textures." % files_to_reimport.size()
		if deleted_textures_count > 0:
			msg += "\nDeleted %d leftover extracted texture(s)." % deleted_textures_count
		if skipped_count > 0:
			msg += "\nSkipped %d file(s) that were already converted." % skipped_count
		_show_popup(msg)
	elif not is_automatic:
		_show_popup("All %d .glb file(s) in the project are already converted.\nNo reimport needed." % skipped_count)

# Removes <glb_basename>_*.png / .jpg / .jpeg / .webp and their .import files in the same folder
func _cleanup_extracted_textures(glb_path: String) -> int:
	var base_dir := glb_path.get_base_dir()
	var prefix := glb_path.get_file().get_basename() + "_"
	var dir := DirAccess.open(base_dir)
	var removed_count := 0
	
	if not dir:
		return 0
		
	dir.list_dir_begin()
	var file_name := dir.get_next()
	
	while file_name != "":
		if not dir.current_is_dir() and file_name.begins_with(prefix):
			var ext := file_name.get_extension().to_lower()
			if ext in EXTRACTED_EXTENSIONS:
				var tex_path := base_dir.path_join(file_name)
				if DirAccess.remove_absolute(tex_path) == OK:
					removed_count += 1
					var tex_import := tex_path + ".import"
					if FileAccess.file_exists(tex_import):
						DirAccess.remove_absolute(tex_import)
		file_name = dir.get_next()
		
	return removed_count

func _show_popup(message: String) -> void:
	if is_instance_valid(status_dialog):
		status_dialog.dialog_text = message
		status_dialog.popup_centered()

func _find_glb_files(dir_path: String, file_list: PackedStringArray) -> void:
	var dir := DirAccess.open(dir_path)
	if not dir:
		return

	dir.list_dir_begin()
	var file_name := dir.get_next()
	
	while file_name != "":
		if not file_name.begins_with("."):
			var full_path := dir_path.path_join(file_name)
			if dir.current_is_dir():
				_find_glb_files(full_path, file_list)
			elif file_name.get_extension().to_lower() == "glb":
				file_list.append(full_path)
		file_name = dir.get_next()
