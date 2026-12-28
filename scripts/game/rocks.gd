extends RefCounted
## Turns "how far from the rock is this point?" into a rock wall: for the caves and for the rocks round their mouths (caves.gd).
## d > 0 is air, d < 0 is rock. The points of the net sit where the two meet ("surface nets"), so it's all soft and lumpy.

const CHUNK := 20                 # squares along each side of one piece (so what you can't see isn't drawn)


## size: how many points along x, y, z. d: PackedFloat32Array, [x + size.x * (y + size.y * z)]. col: Callable(point) -> Color.
## low, high: for each (x + size.x * z) the first and last level worth looking at (high < low: nothing there).
## Returns [{mesh, faces}] in the box's own space (point * cell + from).
static func net(size: Vector3i, d: PackedFloat32Array, low: PackedInt32Array, high: PackedInt32Array, from: Vector3, cell: float, col: Callable) -> Array:
	var sx := size.x
	var sy := size.y
	var row := sx * sy
	var chunks := {}
	var at := {}                      # cell -> which point of its chunk's mesh it is, by chunk: [chunk, number]
	var pts := PackedVector3Array()   # every point of the net
	var nrm := PackedVector3Array()
	var cols := PackedColorArray()
	for z in size.z - 1:
		for x in sx - 1:
			var c := x + sx * z
			var lo := mini(mini(low[c], low[c + 1]), mini(low[c + sx], low[c + sx + 1]))
			var hi := maxi(maxi(high[c], high[c + 1]), maxi(high[c + sx], high[c + sx + 1]))
			for y in range(maxi(lo, 0), mini(hi, sy - 1)):
				var i := x + sx * y + row * z
				var a := d[i]
				var b := d[i + 1]
				var e := d[i + sx]
				var f := d[i + sx + 1]
				var g := d[i + row]
				var h := d[i + row + 1]
				var j := d[i + row + sx]
				var k := d[i + row + sx + 1]
				var n := int(a > 0.0) + int(b > 0.0) + int(e > 0.0) + int(f > 0.0) + int(g > 0.0) + int(h > 0.0) + int(j > 0.0) + int(k > 0.0)
				if n == 0 or n == 8:
					continue
				var p := Vector3.ZERO
				var m := 0
				# where each of the 12 edges goes through the surface
				if (a > 0.0) != (b > 0.0):
					p += Vector3(a / (a - b), 0, 0)
					m += 1
				if (e > 0.0) != (f > 0.0):
					p += Vector3(e / (e - f), 1, 0)
					m += 1
				if (g > 0.0) != (h > 0.0):
					p += Vector3(g / (g - h), 0, 1)
					m += 1
				if (j > 0.0) != (k > 0.0):
					p += Vector3(j / (j - k), 1, 1)
					m += 1
				if (a > 0.0) != (e > 0.0):
					p += Vector3(0, a / (a - e), 0)
					m += 1
				if (b > 0.0) != (f > 0.0):
					p += Vector3(1, b / (b - f), 0)
					m += 1
				if (g > 0.0) != (j > 0.0):
					p += Vector3(0, g / (g - j), 1)
					m += 1
				if (h > 0.0) != (k > 0.0):
					p += Vector3(1, h / (h - k), 1)
					m += 1
				if (a > 0.0) != (g > 0.0):
					p += Vector3(0, 0, a / (a - g))
					m += 1
				if (b > 0.0) != (h > 0.0):
					p += Vector3(1, 0, b / (b - h))
					m += 1
				if (e > 0.0) != (j > 0.0):
					p += Vector3(0, 1, e / (e - j))
					m += 1
				if (f > 0.0) != (k > 0.0):
					p += Vector3(1, 1, f / (f - k))
					m += 1
				var v := from + (Vector3(x, y, z) + p / m) * cell
				at[i] = pts.size()
				pts.append(v)
				nrm.append(Vector3(b + f + h + k - a - e - g - j, e + f + j + k - a - b - g - h, g + h + j + k - a - b - e - f).normalized())
				cols.append(col.call(v))
	# a square across every edge that goes through it
	for i: int in at:
		var x := i % sx
		var y := (i / sx) % sy
		var z := i / row
		var a := d[i] > 0.0
		var key := (x / CHUNK) + 1000 * (z / CHUNK)
		if y > 0 and z > 0 and (d[i + 1] > 0.0) != a:
			_square(chunks, key, at, i, i - sx, i - sx - row, i - row, a)
		if x > 0 and z > 0 and (d[i + sx] > 0.0) != a:
			_square(chunks, key, at, i, i - row, i - row - 1, i - 1, a)
		if x > 0 and y > 0 and (d[i + row] > 0.0) != a:
			_square(chunks, key, at, i, i - 1, i - 1 - sx, i - sx, a)
	var out: Array = []
	for key: int in chunks:
		var idx: PackedInt32Array = chunks[key]
		var here := {}
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var ix := PackedInt32Array()
		var faces := PackedVector3Array()
		for q in idx:
			if not here.has(q):
				here[q] = v.size()
				v.append(pts[q])
				n.append(nrm[q])
				c.append(cols[q])
			ix.append(here[q])
			faces.append(pts[q])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = ix
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.append({"mesh": mesh, "faces": faces})
	return out


static func _square(chunks: Dictionary, key: int, at: Dictionary, a: int, b: int, c: int, d: int, flip: bool) -> void:
	if not (at.has(b) and at.has(c) and at.has(d)):
		return
	if not chunks.has(key):
		chunks[key] = PackedInt32Array()
	var p: int = at[a]
	var q: int = at[b]
	var r: int = at[c]
	var s: int = at[d]
	var idx: PackedInt32Array = chunks[key]
	if not flip:
		idx.append_array(PackedInt32Array([p, r, q, p, s, r]))
	else:
		idx.append_array(PackedInt32Array([p, q, r, p, r, s]))
	chunks[key] = idx


## A rock (or a heap of them) from a rule: shape(point) -> d. In the box lo..hi.
static func lump(lo: Vector3, hi: Vector3, cell: float, shape: Callable, col: Callable) -> Array:
	var size := Vector3i(((hi - lo) / cell).ceil()) + Vector3i.ONE
	var d := PackedFloat32Array()
	d.resize(size.x * size.y * size.z)
	var i := 0
	for z in size.z:
		for y in size.y:
			for x in size.x:
				d[i] = shape.call(lo + Vector3(x, y, z) * cell)
				i += 1
	var low := PackedInt32Array()
	var high := PackedInt32Array()
	low.resize(size.x * size.z)
	high.resize(size.x * size.z)
	high.fill(size.y - 1)
	return net(size, d, low, high, lo, cell, col)
