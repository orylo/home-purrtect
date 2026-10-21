extends RefCounted
## Audio mixing uses wall time even when physics uses --fixed-fps.
## Stop streams and allow the audio thread to release playbacks before exit.
static func stop_audio(n: Node) -> void:
	for c in n.get_children():
		stop_audio(c)
	if n is AudioStreamPlayer or n is AudioStreamPlayer2D:
		n.stop()
		n.stream = null
static func finish(tree: SceneTree, code: int = 0) -> void:
	stop_audio(tree.root)
	await tree.process_frame
	OS.delay_msec(100)
	tree.quit(code)
