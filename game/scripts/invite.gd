class_name Invite extends RefCounted
## Joining from outside the game: an invite code of 8 letters, and links such as esdac://join/7KQ2M9XA that a web page can open.
## Whatever arrives here comes from a stranger. Only a code in exactly the right shape gets through; everything else is ignored.
const LETTERS := "23456789ABCDEFGHJKMNPQRSTUVWXYZ" ## without 0 O 1 I L, which look alike
const HANDOVER := "user://join.txt"
const KEY := "HKEY_CURRENT_USER\\Software\\Classes\\esdac"

static func make() -> String:
	var c := Crypto.new(); var o := ""
	while o.length() < 8: for b in c.generate_random_bytes(16): if b < 248 and o.length() < 8: o += LETTERS[b % 31]
	return o
static func clean(s: String) -> String:
	var t := s.strip_edges().to_upper(); if t.length() != 8: return ""
	for ch in t: if not ch in LETTERS: return ""
	return t
static func is_link(args: PackedStringArray) -> bool: return args.size() > 0 and args[0].to_lower().begins_with("esdac:")
static func from_args(args: PackedStringArray) -> String:
	if not is_link(args): return ""
	var u := args[0].to_lower(); return clean(u.trim_prefix("esdac://join/").trim_suffix("/")) if u.begins_with("esdac://join/") else ""

## Windows: which program opens esdac: links. One entry in the player's own part of the registry, no administrator needed.
static func entry(exe: String) -> String:
	var e := exe.replace("/", "\\").replace("\\", "\\\\"); return "Windows Registry Editor Version 5.00\r\n\r\n[%s]\r\n@=\"URL:E.S.D.A.C. invite\"\r\n\"URL Protocol\"=\"\"\r\n\r\n[%s\\shell\\open\\command]\r\n@=\"\\\"%s\\\" -- \\\"%%1\\\"\"\r\n" % [KEY, KEY, e]
static func register(on: bool) -> bool:
	if OS.get_name() != "Windows" or OS.has_feature("editor"): return false
	if not on: return OS.execute("reg", ["delete", KEY.replace("HKEY_CURRENT_USER", "HKCU"), "/f"]) == 0
	var p := "user://join-links.reg"; var f := FileAccess.open(p, FileAccess.WRITE); if f == null: return false
	f.store_buffer(PackedByteArray([0xFF, 0xFE])); f.store_buffer(entry(OS.get_executable_path()).to_utf16_buffer()); f.close(); return OS.execute("reg", ["import", ProjectSettings.globalize_path(p).replace("/", "\\")]) == 0

## a second copy of the game hands the code to the one that already runs. True when it was taken
static func hand_over(code: String, tree: SceneTree) -> bool:
	var f := FileAccess.open(HANDOVER, FileAccess.WRITE); if f == null: return false
	f.store_string(code); f.close(); var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 2500:
		await tree.process_frame
		if not FileAccess.file_exists(HANDOVER): return true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(HANDOVER)); return false
static func take() -> String:
	if not FileAccess.file_exists(HANDOVER): return ""
	var s := FileAccess.get_file_as_string(HANDOVER).left(40); DirAccess.remove_absolute(ProjectSettings.globalize_path(HANDOVER)); return clean(s)
