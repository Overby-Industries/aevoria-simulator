extends RefCounted

## The two scrolling logs on the HUD. Each keeps a fixed number of lines, and
## one line past that used to freeze the whole game.

const ConsoleLogPanel = preload("res://scripts/console_log_panel.gd")
const ViolationLog = preload("res://scripts/cur_violation_log.gd")

var runner

func test_system_log_makes_room() -> void:
	var panel = ConsoleLogPanel.new()
	runner.add_child(panel)
	await runner.get_tree().process_frame
	for i in ConsoleLogPanel.MAX_VISIBLE_LINES + 10:
		SystemLog.log("line %d" % i)
	var lines = panel._lines_vbox.get_children()
	runner.check_equal(lines.size(), ConsoleLogPanel.MAX_VISIBLE_LINES, "lines kept")
	runner.check(lines[-1].text.ends_with("line %d" % (ConsoleLogPanel.MAX_VISIBLE_LINES + 9)), "the newest is last")
	await runner.get_tree().process_frame
	panel.queue_free()
	await runner.get_tree().process_frame

## Seven rows fill the log without a scrollbar. If one of them only just fits
## its width, a scrollbar makes it wrap, and that used to crash the game. If
## it's back, the whole run stops here.
func test_a_line_that_only_just_fits() -> void:
	for length in range(30, 42):
		var panel = ConsoleLogPanel.new()
		panel.light_theme = true
		runner.add_child(panel)
		for line in panel._lines_vbox.get_children():
			panel._lines_vbox.remove_child(line)
			line.queue_free()
		for i in 3:
			await runner.get_tree().process_frame
		for text in ["x", "x", "x", "x", "x", "x", "abcdefghi ".repeat(5) + "i".repeat(length)]:
			panel._on_message_logged({"time": "00:00:00", "text": text})
		await runner.get_tree().process_frame
		runner.check_equal(panel._lines_vbox.get_child_count(), 7, "still here")
		panel.queue_free()
		await runner.get_tree().process_frame

func test_violation_log_makes_room() -> void:
	var panel = ViolationLog.new()
	runner.add_child(panel)
	await runner.get_tree().process_frame
	for i in panel.max_entries + 10:
		panel._on_violation_detected("entity %d" % i, "V%d" % i, "citation")
	var rows = panel._list_vbox.get_children()
	runner.check_equal(rows.size(), panel.max_entries, "violations kept")
	runner.check(rows[0].text.contains("entity %d" % (panel.max_entries + 9)), "the newest is first")
	await runner.get_tree().process_frame
	panel.queue_free()
	await runner.get_tree().process_frame
