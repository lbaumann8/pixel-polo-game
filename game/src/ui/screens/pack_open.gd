extends Control
## OPENING A RECRUIT PACK (from the Polo Points Shop's RECRUIT PACKS tab). The pack was already
## bought, its recruits made, signed and saved (RecruitPacks.purchase) before this screen opens: this
## only SHOWS them (PackOpening). Every upgrade tap and every card shown is written to the career
## (RecruitPacks.mark_tap / mark_shown) and the opening is closed (finish) and saved at the summary,
## so a game closed halfway comes back as UNOPENED in the shop, at the tap it was on.
##   params  open: the opening's id (Career.pack_opens). Missing or unknown: the oldest unfinished
##           one; none at all: straight back to the shop.
## Back (Esc, the phone's back): before the summary, SKIP (everything shown at once); at the summary,
## the shop.

var c: Career
var o := {}
var op: PackOpening
var _open_id := ""
var _left := false

func setup(params: Dictionary) -> void:
	_open_id = String(params.get("open", ""))

func _ready() -> void:
	c = Game.career
	name = "PackOpen"
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	if c != null:
		o = RecruitPacks.find_open(c, _open_id) if _open_id != "" else {}
		if o.is_empty() or bool(o.get("done", false)):
			o = RecruitPacks.pending(c)
	if c == null or o.is_empty():
		_leave.call_deferred("store", {"tab": "PACKS"})
		return
	var id := String(o.id)
	op = PackOpening.new()
	op.name = "Opening"
	add_child(op)
	op.tapped.connect(func(i: int): RecruitPacks.mark_tap(c, id, i))
	op.shown.connect(func(i: int): RecruitPacks.mark_shown(c, id, i))
	op.done.connect(_on_done)
	op.action.connect(_on_action)
	op.start(c, o)

func _on_done() -> void:
	RecruitPacks.finish(c, String(o.id))
	if not Game.save_career():
		Game.toast("Couldn't save just now: your recruits are signed and will be saved with your next save.", UI.WARN)

func _on_action(n: String) -> void:
	match n:
		"view":
			_leave("recruiting", {"tab": "INCOMING"})
		"team":
			_leave("roster", {})
		"again":
			_leave("store", {"tab": "PACKS", "pack": String(o.get("pack", ""))})
		_:
			_leave("store", {"tab": "PACKS"})

## Away from the opening without leaving it in the history (Back from where it goes never returns to
## a finished opening): going back to the shop, the shop it was bought in is taken off too, so Back
## from the shop is the hub (as from the recruits and the team: their Back is the hub).
func _leave(target: String, params: Dictionary) -> void:
	if _left:
		return
	_left = true
	Sfx.play("click")
	if not Game.history.is_empty() and Game.history.back() == "store" and target == "store":
		Game.history.pop_back()
	Game.goto(target, params, false)

func on_back() -> void:
	if op != null and op.stage != "summary":
		Sfx.play("back")
		op._skip()
		return
	_leave("store", {"tab": "PACKS"})

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and not e.is_echo():
		get_viewport().set_input_as_handled()
		on_back()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		on_back()
