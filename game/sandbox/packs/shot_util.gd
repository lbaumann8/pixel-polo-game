class_name PackShot
extends RefCounted
## Sandbox helper: `-- --shot <png>` saves the screen after `wait` seconds and quits (screenshots
## for review); `-- --hold <s>` keeps a scene up that long before quitting (recordings).

static func arg(name: String, fallback: String = "") -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(name)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

static func maybe_shoot(node: Node, wait: float) -> void:
	var path := arg("--shot")
	if path == "":
		return
	await node.get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	node.get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)
	node.get_tree().quit()

## A throwaway career for the sandbox (never saved: Game.career stays as it was).
static func demo_career(seed_value: int = 77) -> Career:
	var c := Career.new_game("CULA", "COACH", "DEMO", seed_value)
	c.queue.clear()
	c.sandbox = true
	return c
