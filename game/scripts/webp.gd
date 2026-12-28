class_name MovingPicture extends RefCounted
## Puts single WebP pictures into one moving WebP. The file is a simple container, so no library is needed.
## Layout: developers.google.com/speed/webp/docs/riff_container

static func _n(b: PackedByteArray, v: int, bytes: int) -> void: for i in bytes: b.append((v >> (8 * i)) & 255)
static func _chunk(o: PackedByteArray, id: String, d: PackedByteArray) -> void:
	o.append_array(id.to_ascii_buffer()); _n(o, d.size(), 4); o.append_array(d)
	if d.size() % 2: o.append(0)

## the picture data inside a single WebP file, with its own small head
static func _inside(w: PackedByteArray) -> PackedByteArray:
	var i := 12
	while i + 8 <= w.size():
		var id := w.slice(i, i + 4).get_string_from_ascii(); var n := w.decode_u32(i + 4); var end := i + 8 + n + n % 2
		if id == "VP8 " or id == "VP8L": return w.slice(i, mini(end, w.size()))
		i = end
	return PackedByteArray()

## pictures: WebP files of the same size; ms: how long each one shows. Repeats without end
static func join(pictures: Array, ms: PackedInt32Array, size: Vector2i) -> PackedByteArray:
	var body := "WEBP".to_ascii_buffer(); var x := PackedByteArray([2, 0, 0, 0]); _n(x, size.x - 1, 3); _n(x, size.y - 1, 3); _chunk(body, "VP8X", x); _chunk(body, "ANIM", PackedByteArray([0, 0, 0, 255, 0, 0])); var used := 0
	for i in pictures.size():
		var p := _inside(pictures[i]) if pictures[i] is PackedByteArray else PackedByteArray(); if p.is_empty(): continue
		var f := PackedByteArray(); _n(f, 0, 3); _n(f, 0, 3); _n(f, size.x - 1, 3); _n(f, size.y - 1, 3); _n(f, ms[i], 3); f.append(2); f.append_array(p); _chunk(body, "ANMF", f); used += 1
	if used == 0: return PackedByteArray()
	var o := "RIFF".to_ascii_buffer(); _n(o, body.size(), 4); o.append_array(body); return o
