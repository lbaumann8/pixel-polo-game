class_name ChallengeShow
extends Control
## THE COACHING CHALLENGE RESULT (the Coaching Challenge Results Animation update): a statistical
## challenge you set in a COACHING EVENT (CoachEvents), settled by the game just played, shown
## one at a time, in HEATING UP!'s and the Weekly Award Celebration's spirit:
##   top      CHALLENGE COMPLETE! (gold, green accents) / CHALLENGE FAILED (muted red, a small
##            red flash and shake) / LEGENDARY CHALLENGE COMPLETE! (a rare 3X made: bigger,
##            more sparkles, a shine); the coaching event's name under it
##   left     his portrait (Portrait: the same face as everywhere), green or red framed
##   right    his name, number and position; the GOAL; what he did (ACTUAL, with its parts for a
##            combined stat); a bar filling to it (full at the target, never past); and, for a
##            challenge with a result too (THE LEARNING EXPERIENCE, a LEGENDARY LEADER), each
##            condition ticked or crossed
##   bottom   REWARD EARNED / SPECIAL CHALLENGE COMPLETE!: exactly what was applied (the result's
##            `applied`: its Polo Points; CHALLENGE MISSED: NO BONUS. An older save's challenge:
##            fixed XP, the multiplier he got, or none, and a HOT STAR gain or loss)
##   CONTINUE (usable at once: a tap anywhere else finishes the animation)
## It only REPORTS: everything comes from the settled result (Career.coach_results), written once
## by CoachEvents.award_game from his real line. Nothing here grants, takes or decides anything.

const HotBadge := preload("res://src/ui/hot_badge.gd")

signal finished
signal dismissed(r: Dictionary)   # (each one, as it's closed: the caller marks it shown)

const GOLD := Color("ffd83d")
const GREEN := Color("5ee36a")
const RED := Color("e0564f")
const NAVY := Color("071b3f")
const CYAN := Color("5cc8ff")
const T_HEAD := 0.05
const T_PORTRAIT := 0.25
const T_GOAL := 0.42
const T_BAR := 0.58
const BAR_TIME := 0.45
const T_REWARD := 1.1
const T_DONE := 1.45
const PORTRAIT := Vector2i(78, 87)
const UNITS := {"g": ["GOALS", "GOALS"], "a": ["ASSISTS", "ASSISTS"], "ga": ["GOALS + ASSISTS", "GOALS + ASSISTS"], "sv": ["SAVES", "SAVES"],
	"st": ["STEALS", "STEALS"], "bl": ["BLOCKS", "BLOCKS"], "stbl": ["STEALS + BLOCKS", "STEALS + BLOCKS"],
	"and_ga": ["GOALS + ASSISTS", "GOALS + ASSISTS"], "and_stbl": ["STEALS + BLOCKS", "STEALS + BLOCKS"], "": ["WIN", "WIN"]}

var recs: Array = []
var i := 0
var t := 0.0
var c: Career
var motion := true
var tag := ""          # a mark across the top (Developer Mode's preview)
var cont: Button
var _sound := false

## Plays the settled results over `parent`; `done` once the last one is closed.
static func play(parent: Node, car: Career, list: Array, done: Callable = Callable(), with_motion: Variant = null, mark: String = "") -> ChallengeShow:
	var w := ChallengeShow.new()
	w.c = car
	w.recs = list
	w.tag = mark
	w.motion = Juice.enabled() if with_motion == null else bool(with_motion)
	w.set_anchors_preset(Control.PRESET_FULL_RECT)
	w.mouse_filter = Control.MOUSE_FILTER_STOP
	w.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if done.is_valid():
		w.finished.connect(done)
	parent.add_child(w)
	w._build()
	return w

func _build() -> void:
	cont = Deck.button("CONTINUE  >", _next, "primary", 150, 22)
	cont.name = "Continue"
	add_child(cont)
	resized.connect(_place)
	_place()
	_start()

func _place() -> void:
	var pr := _panel()
	cont.position = Vector2(floorf(pr.get_center().x - cont.size.x * 0.5), pr.end.y - cont.size.y - 6)

func _start() -> void:
	t = 0.0 if motion else done_at()
	_sound = false
	queue_redraw()

func rec() -> Dictionary:
	return recs[i] if i < recs.size() else {}

## The three looks: "legend" (a SPECIAL CHALLENGE made), "ok", "fail" (missed, or a LEGENDARY
## LEADER's win without his target: no bonus).
static func look(r: Dictionary) -> String:
	if String(r.get("outcome", "")) == "ok":
		return "legend" if bool(r.get("special", false)) else "ok"
	return "fail"

static func title_of(r: Dictionary) -> String:
	match look(r):
		"legend": return "LEGENDARY CHALLENGE COMPLETE!"
		"ok": return "CHALLENGE COMPLETE!"
	return "CHALLENGE FAILED"

## When the picture is finished (a made special one pauses a moment longer).
func done_at() -> float:
	return T_DONE + (0.25 if look(rec()) == "legend" else 0.0)

func _process(dt: float) -> void:
	if recs.is_empty():
		return
	t += dt
	if not _sound and t >= T_HEAD:
		_sound = true
		Sfx.play("levelup" if look(rec()) != "fail" else "error")
	queue_redraw()

func _gui_input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
		accept_event()
		t = maxf(t, done_at())   # (a tap: straight to the finished picture)

## CONTINUE: the next result, or done.
func _next() -> void:
	dismissed.emit(rec())
	i += 1
	if i >= recs.size():
		set_process(false)
		finished.emit()
		queue_free()
		return
	_start()

func _panel() -> Rect2:
	return UI.inset_rect(size, 14, 8, 14, 8)   # (clear of the notch / home indicator)

# ------------------------------------------------------------------ the words (static: tested)
## The objective: "SCORE 2 GOALS", "MAKE 8 SAVES", "RECORD 2 GOALS + ASSISTS"; a team's: its own
## words ("WIN BY 3 OR MORE").
static func goal_text(r: Dictionary) -> String:
	if is_team(r):
		var lb := String(r.get("label", "WIN NEXT GAME"))
		return lb if lb != "" else "WIN NEXT GAME"
	return CoachEvents.target_label(String(r.get("stat", "")), int(r.get("n", 0)))

## A team challenge's result (the team's, no one player): its logo and the score.
static func is_team(r: Dictionary) -> bool:
	return bool(r.get("team_ch", false)) and not r.has("stat")

## What actually happened: "5 GOALS + ASSISTS"; a team's "WON 12-9" / "LOST 9-12".
static func actual_text(r: Dictionary) -> String:
	if is_team(r):
		var sc: Array = r.get("score", [])
		var w := "WON" if bool(r.get("won", false)) else "LOST"
		if sc.size() < 2:
			return w
		match String(r.get("need", "")):
			"margin": return "%s %d-%d (BY %d)" % [w, int(sc[0]), int(sc[1]), int(sc[0]) - int(sc[1])]
			"hold": return "ALLOWED %d (%s %d-%d)" % [int(sc[1]), w, int(sc[0]), int(sc[1])]
		return "%s %d-%d" % [w, int(sc[0]), int(sc[1])]
	var parts := parts_text(r)
	return "%d %s%s" % [int(r.get("have", 0)), String(UNITS.get(String(r.get("stat", "")), ["", ""])[0]), ("  (%s)" % parts) if parts != "" else ""]

## Every reward earned, one each: [[text, "xp" | "hot" | "pp"]] (none for a miss). From what was
## really paid (`paid`), never what was hoped for.
static func rewards_of(r: Dictionary) -> Array:
	if not r.has("paid"):
		var ap: Dictionary = r.get("applied", {})
		return [[CoachEvents.pp_words(int(ap.pp)), "pp"]] if String(ap.get("kind", "")) == "pp" else []
	var pd: Dictionary = r.paid
	var out := CoachEvents.reward_rows(int(pd.get("xp", 0)), int(pd.get("hot", 0)), int(pd.get("pp", 0)), int(pd.get("max_pp", 0)))
	if int(pd.get("cap", 0)) > 0 and int(pd.get("max_pp", 0)) <= 0:
		# (his potential: the XP that didn't fit, said, never turned into anything else)
		out.append(["%d XP OVER HIS POTENTIAL'S CAP" % int(pd.cap) if int(pd.get("xp", 0)) > 0 else "NO XP: FULLY DEVELOPED", "info"])
	return out

## His number against it, always ONE count: "4 / 3 GOALS + ASSISTS", "2 / 4 SAVES".
static func progress_text(r: Dictionary) -> String:
	return "%d / %d %s" % [int(r.get("have", 0)), int(r.get("n", 0)), String(UNITS.get(String(r.get("stat", "")), ["", ""])[1])]

## A combined stat's parts, from his line: "2 GOALS + 2 ASSISTS", "2 STEALS + 1 BLOCK" ("" otherwise).
static func parts_text(r: Dictionary) -> String:
	var ln: Dictionary = r.get("line", {})
	var one := func(n: int, w: String) -> String: return "%d %s%s" % [n, w, "" if n == 1 else "S"]
	match String(r.get("stat", "")):
		"ga": return "%s + %s" % [one.call(int(ln.get("g", 0)), "GOAL"), one.call(int(ln.get("a", 0)), "ASSIST")]
		"stbl": return "%s + %s" % [one.call(int(ln.get("st", 0)), "STEAL"), one.call(int(ln.get("bl", 0)), "BLOCK")]
	return ""

## How full the bar is: his number over the target, never past full.
static func fill(r: Dictionary) -> float:
	return clampf(float(r.get("have", 0)) / maxf(1.0, float(r.get("n", 1))), 0.0, 1.0)

## Each condition and whether it was met: [[text, met], ...] (a result too: the team's first).
static func conditions(r: Dictionary) -> Array:
	var out: Array = []
	if r.has("cond"):
		var lose := String(r.cond) == "lose"
		out.append(["THE TEAM %s" % ("LOSES" if lose else "WINS"), bool(r.get("won", false)) != lose])
	out.append([goal_text(r), int(r.get("have", 0)) >= int(r.get("n", 0))])
	return out

## The consequence as applied: [heading, the big line, the small one].
static func consequence(r: Dictionary) -> Array:
	var ap: Dictionary = r.get("applied", {})
	var head := "PENALTY APPLIED"
	match look(r):
		"legend": head = "SPECIAL CHALLENGE COMPLETE!"
		"ok": head = "REWARD EARNED"
	var big := "NORMAL GAME XP"
	var small := ""
	if r.has("pp"):
		# a decision made now: what it paid (every reward: rewards_of), or no bonus (never a penalty)
		var rows := rewards_of(r)
		if look(r) != "fail" and not rows.is_empty():
			return [head if look(r) == "legend" else "REWARDS EARNED", String(rows[0][0]), ""]
		return ["CHALLENGE MISSED", "NO BONUS", ""]
	match String(ap.get("kind", "none")):
		"xp":
			if int(ap.get("pp", 0)) > 0:   # (fully developed: the Polo Points paid instead)
				big = "+%d POLO POINT%s" % [int(ap.pp), "" if int(ap.pp) == 1 else "S"]
			else:
				big = ("+%d XP" % int(ap.xp)) if int(ap.xp) > 0 else "NO XP: FULLY DEVELOPED"
		"mult":
			big = "%s GAME XP" % CoachEvents.mx(float(ap.mult))
			small = "%d -> %d XP" % [int(ap.base), int(ap.xp)]
			if not is_equal_approx(float(ap.mult), float(ap.get("intended", ap.mult))):
				small += "  (%s APPLIED INSTEAD: ONE A GAME)" % CoachEvents.mx(float(ap.mult))
	if look(r) == "fail" and String(ap.get("kind", "none")) == "none":
		head = "NO BONUS"
	for ln in r.get("lines", []):
		if String(ln[0]).contains("HOT STAR PROGRESS") and String(ln[1]) in ["bad", "good"]:
			small = (small + "   " if small != "" else "") + String(ln[0]).to_upper()
	return [head, big, small]

# ------------------------------------------------------------------ the picture
func _draw() -> void:
	var r := rec()
	if r.is_empty():
		return
	var lk := look(r)
	var acc: Color = GOLD if lk != "fail" else RED
	var edge: Color = GREEN if lk != "fail" else RED
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.1, 0.8))
	var pr := _panel()
	# a failure: a small red flash, the panel nudged
	if lk == "fail" and motion and t < 0.3:
		pr.position.x += roundf(sin(t * 70.0) * 3.0 * (1.0 - t / 0.3))
		draw_rect(Rect2(Vector2.ZERO, size), Color(RED, 0.18 * (1.0 - t / 0.3)))
	draw_rect(Rect2(pr.position + Vector2(3, 3), pr.size), Color(0, 0, 0, 0.45))
	draw_rect(pr, NAVY if lk != "fail" else Color("12122e"))
	draw_rect(pr, acc, false, 4.0 if lk == "legend" else 3.0)
	draw_rect(pr.grow(-4), Color(edge, 0.6), false, 1.0)
	var cx := pr.get_center().x
	if tag != "":
		UI.text(self, Vector2(pr.position.x + 8, pr.position.y + 10), tag, 8, CYAN, "caps")
	# the verdict, popping in; the event's name under it
	if t >= T_HEAD:
		var s := t - T_HEAD
		var pop := BarHit.pop(s) * (1.12 if lk == "legend" else 1.0) if s < BarHit.OUT_AT and motion else 1.0
		var word := title_of(r)
		var fs := BarHit.word_fs(word, pop, pr.size.x - 40.0)
		if lk == "fail":
			fs = mini(fs, 24)
			BarHit.lettering(self, Vector2(cx, pr.position.y + 24), word, fs, 1.0, Color("ff8a80"), RED.darkened(0.3), RED.darkened(0.65))
		else:
			BarHit.lettering(self, Vector2(cx + (BarHit.shake_x(s) if motion and lk == "legend" else 0.0), pr.position.y + 24), word, fs, 1.0, GOLD, BarHit.ORANGE, BarHit.RED)
		var sub := String(r.get("title", "")) + ("  -  SPECIAL CHALLENGE" if bool(r.get("special", false)) else "")
		UI.text(self, Vector2(pr.position.x, pr.position.y + 49), sub, 8, CYAN, "caps", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x)
	var top := pr.position.y + 56
	var p := c.team().find_id(int(r.get("pid", -1))) if c != null else null
	# the portrait, sliding in from the left
	if t >= T_PORTRAIT:
		var k := _ease(clampf((t - T_PORTRAIT) / 0.22, 0.0, 1.0))
		var box := Rect2(Vector2(pr.position.x + 22 - (1.0 - k) * 40.0, top + 2), Vector2(PORTRAIT))
		box.position = box.position.round()
		draw_rect(box.grow(3), Color(edge, k))
		draw_rect(box.grow(1), Color(NAVY, k))
		draw_rect(box, Color("081650"))
		var team := is_team(r)
		if team and c != null:
			# the team's own logo, its pixels kept: the biggest whole fit, centred in the frame
			var tex := TeamLogo.art_within(c.team(), Vector2i(PORTRAIT.x - 10, PORTRAIT.y - 10))
			if tex != null:
				var tsz := tex.get_size()
				draw_texture_rect(tex, Rect2((box.position + (box.size - tsz) * 0.5).floor(), tsz), false, Color(1, 1, 1, k))
		elif p != null:
			var col: Array = Portrait.colors_ours(p, c.team())
			draw_texture_rect(Portrait.texture_zoomed(p, col[0], col[1], PORTRAIT), box, false, Color(1, 1, 1, k))
		var ix := pr.position.x + 22 + PORTRAIT.x + 14
		var iw := pr.end.x - 22 - ix
		var name := (("%s %s" % [p.first, p.last]) if p != null else "").to_upper()
		if team and c != null:
			name = Colleges.display_name(c.team().name).to_upper()
		var ns := 16 if Deck.text_w(name, 16, "big") <= iw else 8
		Deck.text(self, ix, top + 10, Deck.fit(name, iw, ns, "big" if ns == 16 else "caps"), ns, Color(UI.TEXT, k), "big" if ns == 16 else "caps")
		if team:
			Deck.text(self, ix, top + 24, "TEAM CHALLENGE  -  TEAM: %s" % name, 8, Color(CYAN, k))
		elif p != null:
			Deck.text(self, ix, top + 24, "#%d  -  %s" % [p.number, Deck.pos_tag(p)], 8, Color(CYAN, k))
		# the goal, then what he did, a bar filling to it
		if t >= T_GOAL:
			var kg := clampf((t - T_GOAL) / 0.12, 0.0, 1.0)
			Deck.text(self, ix, top + 38, "GOAL: " + goal_text(r), 8, Color(UI.TEXT, kg))
			Deck.text(self, ix, top + 50, Deck.fit(("RESULT: " if team else "ACTUAL: ") + actual_text(r), iw, 8, "caps"), 8, Color(UI.ACCENT, kg))
		if t >= T_BAR:   # (ONE bar, always: a combined total fills the same bar)
			var kb := clampf((t - T_BAR) / BAR_TIME, 0.0, 1.0) if motion else 1.0
			var bar := Rect2(Vector2(ix, top + 58), Vector2(minf(150.0, iw - 70.0), 8))
			draw_rect(bar.grow(1), UI.BORDER)
			draw_rect(bar, Color("0b1d5c"))
			var f := fill(r) * _ease(kb)
			var met := int(r.get("have", 0)) >= int(r.get("n", 0))
			draw_rect(Rect2(bar.position, Vector2(floorf(bar.size.x * f), bar.size.y)), GREEN if met else RED)
			draw_rect(Rect2(bar.position, Vector2(floorf(bar.size.x * f), 2)), Color(1, 1, 1, 0.3))
			Deck.text(self, bar.end.x + 6, top + 63, progress_text(r), 8, GREEN if met else Color("ff8a80"))
			# a challenge with a result too: each condition
			var conds := conditions(r)
			if conds.size() > 1 and kb >= 1.0:
				var x := ix
				for cd in conds:
					var txt := "%s %s" % ["+" if cd[1] else "x", String(cd[0])]
					Deck.text(self, x, top + 80, txt, 8, GREEN if cd[1] else Color("ff8a80"))
					x += Deck.text_w(txt) + 12
	# the consequence, exactly as applied
	if t >= T_REWARD:
		var kr := clampf((t - T_REWARD) / 0.15, 0.0, 1.0)
		var cq := consequence(r)
		var by := top + PORTRAIT.y + 10
		var rows := rewards_of(r) if r.has("pp") and lk != "fail" else []
		if not rows.is_empty():
			_draw_rewards(Rect2(Vector2(pr.position.x + 60, by), Vector2(pr.size.x - 120, REW_HEAD + REW_PITCH * rows.size() + 3)), String(cq[0]), rows, acc, kr)
		else:
			_draw_consequence(Rect2(Vector2(pr.position.x + 60, by), Vector2(pr.size.x - 120, 44)), cq, lk, acc, kr)
	_draw_finish(lk)

func _draw_consequence(box: Rect2, cq: Array, lk: String, acc: Color, kr: float) -> void:
	if box.size.x > 0.0:
		draw_rect(box, Color(Deck.NAVY_HEAD, kr))
		draw_rect(box, Color(acc, kr), false, 1.0)
		UI.text(self, Vector2(box.position.x, box.position.y + 10), String(cq[0]), 8, Color(acc if lk != "fail" else Color("ff8a80"), kr), "caps", HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
		var sc := 1.0 + (0.25 * (1.0 - kr) if motion else 0.0)
		UI.text(self, Vector2(box.position.x, box.position.y + 26), String(cq[1]), roundi(16 * sc) if sc > 1.01 else 16, Color(GOLD if lk != "fail" else Color("ff8a80"), kr), "big", HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
		if String(cq[2]).contains("HOT STAR"):   # (the burning star in place of its words)
			var sw := ChallengeArt.words_w(String(cq[2]))
			ChallengeArt.words(self, roundf(box.get_center().x - sw * 0.5), box.position.y + 35, String(cq[2]), UI.DIM)
		elif String(cq[2]) != "":
			UI.text(self, Vector2(box.position.x, box.position.y + 38), String(cq[2]), 8, Color(UI.DIM, kr), "caps", HORIZONTAL_ALIGNMENT_CENTER, box.size.x)

const REW_HEAD := 17.0     # the REWARDS EARNED line
const REW_PITCH := 14.0    # a reward a row
const XP_COL := Color("4fb3ff")

## REWARDS EARNED: every reward on its own centred row, as the coaching card shows them: XP in the
## XP bars' blue, the game's burning Hot Star before +10% HEATING UP, Polo Points with the coin.
func _draw_rewards(box: Rect2, head: String, rows: Array, acc: Color, kr: float) -> void:
	draw_rect(box, Color(Deck.NAVY_HEAD, kr))
	draw_rect(box, Color(acc, kr), false, 1.0)
	UI.text(self, Vector2(box.position.x, box.position.y + 10), head, 8, Color(acc, kr), "caps", HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
	var cx := box.get_center().x
	for j in rows.size():
		var t := String(rows[j][0])
		var kind := String(rows[j][1])
		var ym := roundf(box.position.y + REW_HEAD + REW_PITCH * j + REW_PITCH * 0.5)
		match kind:
			"hot":
				var w := 9.0 + 4.0 + Deck.text_w(t, 16, "big")
				var x := roundf(cx - w * 0.5)
				HotBadge.one(self, Vector2(x, ym - 5.0))
				Deck.text(self, x + 13.0, ym, t, 16, Color(GREEN, kr), "big")
			"max":
				# MAX XP (+3 POLO POINTS): the words in the XP blue, the Polo Points in gold
				var cut := t.find(" (")
				var lead := t.substr(0, cut) if cut >= 0 else t
				var tail := (t.substr(cut) if cut >= 0 else "")
				var hw := Deck.text_w(lead, 16, "big")
				var tw := Deck.text_w(tail, 16, "big")
				var mx := roundf(cx - (hw + tw) * 0.5)
				Deck.text(self, mx, ym, lead, 16, Color(XP_COL, kr), "big")
				Deck.text(self, mx + hw, ym, tail, 16, Color(UI.GOLD, kr), "big")
			"pp":
				var pt := t + "{coin}"
				CreditCoin.draw_text(self, roundf(cx - CreditCoin.text_w(pt, 16, "big") * 0.5), ym, pt, 16, Color(GREEN, kr), "big")
			"info":
				Deck.text(self, roundf(cx - Deck.text_w(t, 8, "caps") * 0.5), ym, t, 8, Color(UI.DIM, kr))
			_:
				Deck.text(self, roundf(cx - Deck.text_w(t, 16, "big") * 0.5), ym, t, 16, Color(XP_COL, kr), "big")

func _draw_finish(lk: String) -> void:
	var pr := _panel()
	var cx := pr.get_center().x
	# sparkles for a success (more for a legend), a shine across the verdict
	if lk != "fail" and t >= done_at() - 0.2 and motion:
		var n := 10 if lk == "legend" else 5
		for j in n:
			var a := t * 1.6 + j * TAU / n
			var sp := Vector2(cx + cos(a) * pr.size.x * 0.42, pr.position.y + 26 + sin(a) * 14.0)
			_sparkle(sp.round(), Color(GOLD, 0.5 + 0.5 * sin(t * 6.0 + j)))
	if lk == "legend" and motion:
		var sh := t - T_HEAD - 0.3
		if sh > 0.0 and sh < 0.5:
			var x := pr.position.x + 20 + (sh / 0.5) * (pr.size.x - 40)
			draw_colored_polygon(PackedVector2Array([Vector2(x, pr.position.y + 10), Vector2(x + 10, pr.position.y + 10),
				Vector2(x + 2, pr.position.y + 36), Vector2(x - 8, pr.position.y + 36)]), Color(1, 1, 1, 0.35))

func _sparkle(p: Vector2, col: Color) -> void:
	draw_rect(Rect2(p + Vector2(-1, 0), Vector2(3, 1)), col)
	draw_rect(Rect2(p + Vector2(0, -1), Vector2(1, 3)), col)

static func _ease(x: float) -> float:
	return 1.0 - pow(1.0 - x, 3.0)
