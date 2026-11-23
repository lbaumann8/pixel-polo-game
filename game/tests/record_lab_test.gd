extends RefCounted
## RECORD CELEBRATIONS (RecordShow): records broken are reported exactly as before and handed
## to the summary.
##   godot --headless --path game -- --test record_lab

var r

func run(runner) -> void:
	r = runner
	print("record celebrations")
	Store.reset_for_tests()
	_breaks()
	await _summary_data()
	Game.career = null
	Game.goto("title")
	await r.get_tree().process_frame

func _frames(n := 2) -> void:
	for _i in n:
		await r.get_tree().process_frame

func _breaks() -> void:
	var c := Career.new_game("SJCU", "A", "B", 61)
	var nb: Dictionary = Records.ncsa_book(c).duplicate(true)
	var sb: Dictionary = Records.school_book(c, c.school).duplicate(true)
	var out := Records.breaks(c, "game_goals", 30, "R. TEST", c.school)
	r.check(out.size() == 2 and out[0].level == "ncsa" and out[1].level == "school", "a mark past both books: an NCSA and a school record, the NCSA's first")
	r.check(int(out[0].prev.v) == int(nb.game_goals.v) and int(out[1].prev.v) == int(sb.game_goals.v), "each carries the mark it beat")
	r.check(String(out[0].line).begins_with("NCSA RECORD! Goals in a game: 30") and String(out[1].line) == "SCHOOL RECORD! Goals in a game: 30, R. TEST", "the news lines as ever (%s)" % str(out.map(func(e): return e.line)))
	r.check(int(Records.ncsa_book(c).game_goals.v) == 30, "the book updated")
	r.check(Records.check(c, "game_goals", 31, "R. TEST", c.school).size() == 2 and Records.check(c, "game_goals", 5, "R. TEST", c.school).is_empty(), "check() still returns the lines, nothing for a mark short of the book")
	var other: String = c.teams.keys().filter(func(id): return id != c.school)[0]
	var theirs := Records.breaks(c, "game_saves", 99, "X. OTHER", other)
	r.check(theirs.size() == 1 and theirs[0].level == "ncsa", "another school's record: its NCSA mark reported, its school book kept quietly (as before)")

func _summary_data() -> void:
	var c := Career.new_game("SJCU", "A", "B", 62)
	c.queue.clear()
	Records.ncsa_book(c)
	for k in c.records.ncsa:
		c.records.ncsa[k].v = 0   # (every mark falls)
	c.records.school.erase(c.school)
	Records.school_book(c, c.school)
	for k in c.records.school[c.school]:
		c.records.school[c.school][k].v = 0
	var sm := c.sim_my_game()
	var rec: Array = sm.get("records", [])
	r.check(not rec.is_empty() and rec.all(func(e): return String(e.line) in (sm.lines as Array)), "a game's records go to the summary (%d), each also in its lines" % rec.size())
