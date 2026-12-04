# GLB Auto Embed Uncompressed

A lightweight Godot 4 editor plugin that automates the texture import workflow for `.glb` 3D models.

By default, Godot extracts embedded images from `.glb` files into separate `.png`, `.jpg`, or `.webp` files in your project directory. This plugin eliminates that folder clutter by automatically switching `.glb` import settings to **Embed as Uncompressed** and cleaning up leftover extracted image files.

## Features

* **Automatic Import Conversion:** Listens to Godot’s filesystem signals in the background. Whenever you drop a new `.glb` file into your project, the plugin immediately updates its `.import` configuration to `Embed as Uncompressed` (`gltf/embedded_image_handling = 3`) and triggers a reimport.
* **Automatic Texture Cleanup:** Deletes the extracted `.png`, `.jpg`, `.jpeg`, and `.webp` files (along with their `.import` metadata files) generated during Godot’s initial default import pass. It safely targets only files matching the `<model_name>_<texture_name>` pattern in the same directory so your standalone project textures remain untouched.
* **One-Click Batch Reimport:** Adds a **Reimport GLBs (Uncompressed)** button to the top editor toolbar. Clicking it scans your entire `res://` directory, converts any unconverted `.glb` files, removes their extracted textures, and skips models that are already converted.
* **Dedicated Leftover Texture Cleaner:** Adds a **Clean GLB Textures** button to the top toolbar to purge leftover extracted textures from `.glb` models that were converted earlier. For safety, it ignores unconverted `.glb` files that still rely on external textures.
* **Summary Popups:** Displays a clear dialog box after manual runs or automatic imports showing exactly how many `.glb` files were converted, how many were skipped, and how many leftover textures were deleted.

## Installation

1. Download or clone this repository.
2. Copy the `addons/glb_auto_embed/` folder into your Godot project's `res://addons/` directory.
3. Open your project in Godot 4.
4. Go to **Project > Project Settings > Plugins**.
5. Find **GLB Auto Embed Uncompressed** and check **Enable**.

## Usage

* **Automatic Mode:** Simply drag and drop any `.glb` file into your FileSystem dock. The plugin will automatically convert it, remove extracted textures, and display a confirmation popup.
* **Manual Batch Convert:** Click **Reimport GLBs (Uncompressed)** in the top toolbar to scan and convert existing `.glb` files across your project.
* **Cleanup Only:** Click **Clean GLB Textures** in the top toolbar to remove leftover extracted textures from previously converted `.glb` files.

## Compatibility

* Tested on **Godot 4.0 through 4.4+**.

## License

This project is licensed under the MIT License - see the [LICENSE.md](LICENSE.md) file for details.
