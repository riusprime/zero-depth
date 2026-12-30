extends RefCounted
## Opt-in 60 Hz gameplay capture for the review scripts. The stream is a
## sequence of full frames. For playback, encode at the same rate with
## ffmpeg -framerate 60 -f mjpeg -i in.mjpg -pix_fmt yuv420p -c:v libx264 out.mp4.
## Only the inspection copy reads back pixels. Never use these runs for timings.

var recording := false
var frames := 0
var _tag := ""
var _path := ""
var _stream: FileAccess
var _size := Vector2i.ZERO


func begin(folder: String, tag: String) -> void:
	finish()
	if not OS.get_cmdline_user_args().has("--film"):
		return
	_path = folder.path_join(tag + ".mjpg")
	_tag = tag
	frames = 0
	_size = Vector2i.ZERO
	_stream = FileAccess.open(_path, FileAccess.WRITE)
	if not _stream:
		push_error("Cannot record " + _path)
		return
	recording = true


func write(view: Viewport) -> void:
	if not recording:
		return
	var img := view.get_texture().get_image()
	if frames == 0:
		_size = img.get_size()
	if img.get_size() != _size:
		push_error("A review clip changed size in the middle of " + _tag)
		finish()
		return
	img.convert(Image.FORMAT_RGB8)
	var bytes := img.save_jpg_to_buffer(0.962)
	if bytes.is_empty() or not _stream.store_buffer(bytes):
		push_error("Failed to store a frame of " + _tag)
		finish()
		return
	frames += 1


func finish() -> void:
	if not recording:
		return
	_stream.close()
	_stream = null
	recording = false
	print("CAPTURE ", _tag, " ", frames, " frames ", _size, " ", _path)
	if frames == 0:
		push_error("No frames in " + _tag)
