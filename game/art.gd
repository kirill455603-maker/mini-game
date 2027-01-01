extends Node2D
const INK = Color("101928")
const PAPER = Color("f5f6ea")
const MUTE = Color("a4b9cd")
const TILE = Color("22344b")
const LIME = Color("bcf563")
const COLORS = [Color("ff9167"), Color("ffd361"), Color("82baff"), Color("c9a0ff"),
	Color("54eadc"), Color("ff86af"), LIME]
var font = ThemeDB.fallback_font

func box(r: Rect2, color: Color, radius := 18, stroke := Color.TRANSPARENT, width := 0):
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_border_width_all(width)
	s.border_color = stroke
	draw_style_box(s, r)

func label(t: String, p: Vector2, size: int, color := PAPER, align := 0, cap := 660):
	while font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > cap and size > 13:
		size -= 1
	var w = font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	p.x += (align - 1) * w / 2
	p.y += (font.get_ascent(size) - font.get_descent(size)) / 2
	draw_string(font,p.round(),t,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func poly(coords: Array, color: Color):
	var points = PackedVector2Array()
	for i in range(0,coords.size(),2):
		points.append(Vector2(coords[i],coords[i+1]))
	draw_colored_polygon(points,color)

func icon(i: int, p: Vector2, s := 1.0):
	var c = COLORS[i]
	var d = c.darkened(0.27)
	var h = c.lightened(0.48)
	draw_set_transform(p,0,Vector2.ONE*s)
	match i:
		0:
			poly([-28,9,-18,-17,5,-27,23,-14,29,12,8,25,-18,22],c)
			poly([-28,9,-4,4,8,25,-18,22],d)
			poly([-18,-17,5,-27,-4,4,-28,9],h)
			poly([5,-27,23,-14,-4,4],c.lightened(0.2))
			poly([23,-14,29,12,8,25],d)
		1:
			poly([-32,-3,8,-23,27,-15,33,5,-7,26,-32,15],c)
			poly([-32,-3,8,-23,27,-15,-12,6],h)
			poly([-32,-3,-12,6,-7,26,-32,15],d)
			poly([1,-3,8,-7,12,10,5,14],h)
		2:
			for n in 8:
				draw_set_transform(p,n*PI/4,Vector2.ONE*s)
				draw_rect(Rect2(-6,-30,12,15),c)
			draw_circle(Vector2.ZERO,23,c)
			draw_circle(Vector2.ZERO,12,d)
			draw_circle(Vector2.ZERO,9,INK)
		3:
			poly([-26,8,-18,-13,0,-31,22,-16,28,5,0,30],c)
			poly([-26,8,-18,-13,0,-31,-6,9],h)
			poly([-6,9,22,-16,28,5,0,30],d)
			poly([-26,8,-6,9,0,30],c.lightened(0.22))
		4:
			poly([-27,-15,15,-26,27,-17,27,17,-15,28,-27,19],d)
			poly([-27,-15,15,-26,27,-17,-15,-6],h)
			poly([-15,-6,27,-17,27,17,-15,28],c)
			poly([-11,17,5,-7,12,-9,-4,15],h)
		5:
			draw_line(Vector2(0,-16),Vector2(0,-29),c,5)
			draw_circle(Vector2(0,-29),5,h)
			box(Rect2(-32,-7,64,18),d,5)
			box(Rect2(-26,-20,52,44),c,10)
			box(Rect2(-20,-12,40,23),INK,8)
			for x in [-9,9]: draw_circle(Vector2(x,0),4,h)
			draw_line(Vector2(-6,17),Vector2(6,17),INK,3)
		6:
			poly([-31,-10,0,-29,31,-10,31,25,-31,25],c)
			draw_rect(Rect2(-21,-6,42,31),INK)
			for y in [-1,9,19]: draw_rect(Rect2(-16,y,32,6),h)
	draw_set_transform(Vector2.ZERO)
