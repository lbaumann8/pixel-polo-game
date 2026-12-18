extends RefCounted
## The phone's Back (NOTIFICATION_WM_GO_BACK_REQUEST) while a dialog is open: it must never leave
## that dialog stranded over another screen (a modal layer on Game.overlay takes every tap, so
## the new screen would be dead under it). A new career's hub opens with WELCOME, COACH.
##   godot --headless --path game -- --test back_dialog

var r

func run(runner) -> void:
	r = runner
	print("back with a dialog open")
	Store.reset_for_tests()
	var tree: SceneTree = r.get_tree()
	Game.career = Career.new_game("WAGN", "Back", "Coach", 4242)
	Game.goto("hub")
	for _i in 3:
		await tree.process_frame
	var before := _dialogs()
	r.check(before.size() > 0, "a new career's hub opens with a dialog (%d)" % before.size())
	var scr := Game.current_screen
	var name_before := Game.current_name
	scr.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	for _i in 3:
		await tree.process_frame
	var after := _dialogs()
	r.check(Game.current_name == name_before or after.is_empty(),
		"Back with a dialog open: no dialog left over another screen (%s -> %s, %d open)" % [name_before, Game.current_name, after.size()])
	for d in _dialogs():
		d.queue_free()
	Game.career = null
	Game.goto("title")
	await tree.process_frame

## Game.dialog's layers still open on the overlay.
func _dialogs() -> Array:
	return Game.overlay.get_children().filter(func(n): return n is Control and not n.is_queued_for_deletion() and n.find_child("Popup", true, false) != null)
