extends Node2D
const INK = Color("101928")
const PAPER = Color("f5f6ea")
const MUTE = Color("a4b9cd")
const TILE = Color("22344b")
const LIME = Color("bcf563")
const COLORS = [Color("ff9167"), Color("ffd361"), Color("82baff"), Color("c9a0ff"),
	Color("54eadc"), Color("ff86af"), LIME, Color("fff3dc")]
var art_region: int = 0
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
	if i < 6 and art_region != 0 and not (art_region == 4 and i < 2):
		draw_set_transform(p,0,Vector2.ONE*s)
		_goods(art_region,i,COLORS[i])
		draw_set_transform(Vector2.ZERO)
		return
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
		6, 7:
			poly([-31,-10,0,-29,31,-10,31,25,-31,25],c)
			draw_rect(Rect2(-21,-6,42,31),INK)
			for y in [-1,9,19]: draw_rect(Rect2(-16,y,32,6),h)
	draw_set_transform(Vector2.ZERO)

# Isometric coordinates share one 2:1 projection so adjacent structures meet.
func _iso(x: float, y: float, z: float) -> Vector2:
	return Vector2(x-y, 0.48*(x+y)-z)

func _prism(x: float, y: float, z: float, w: float, d: float, height: float, color: Color):
	var a = _iso(x,y,z+height)
	var b = _iso(x+w,y,z+height)
	var c = _iso(x+w,y+d,z+height)
	var e = _iso(x,y+d,z+height)
	var h = Vector2(0,height)
	draw_colored_polygon([e,c,c+h,e+h],color.darkened(0.11))
	draw_colored_polygon([c,b,b+h,c+h],color.darkened(0.36))
	draw_colored_polygon([a,b,c,e],color.lightened(0.25))

func _stack(x: float, y: float, z: float, c: Color):
	_prism(x,y,0,9,9,z,c)
	_prism(x,y,z-15,9,9,6,PAPER)
	_prism(x-1,y-1,z,11,11,4,c)
	_prism(x+1,y+1,z+4,7,7,0.5,INK)

func _windows(x: float, y: float, z: float, count: int, lit: Color):
	for j in count:
		var p = _iso(x+8*j,y,z)
		draw_line(p,p+Vector2(0,7),lit,4,true)

func _industrial(i: int, c: Color, phase: float, running: bool):
	match i:
		0: # Open pit and headframe
			_prism(-21,-17,0,16,19,10,c.darkened(0.2))
			_prism(-21,1,0,36,13,6,c)
			_prism(-19,-8,10,14,10,6,c)
			for x in [0,19]:
				_prism(x,-16,0,5,6,36,MUTE)
			_prism(-2,-18,35,28,10,6,c)
			draw_line(_iso(2,-13,10),_iso(21,-13,35),PAPER,4,true)
			_prism(0,-17,0,20,14,9,INK)
			_prism(-9,6,6,18,10,8,c.darkened(0.3))
		1: # Blast furnaces
			_stack(-19,-18,31,c.darkened(0.2))
			_stack(-2,-18,42,c)
			_prism(-20,-3,0,36,19,21,c)
			_prism(-22,-5,20,40,23,4,c)
			_prism(-12,16,0,17,1,16,INK)
			_prism(-9,17,1,11,1,10,Color("ff743d"))
			_prism(-6,18,1,6,1,6+sin(phase*8) if running else 5,PAPER)
			_windows(10,16,17,1,INK)
		2: # Stamping press
			_prism(-19,-17,0,15,32,31,c)
			_prism(8,-17,0,13,32,31,c)
			_prism(-21,-19,30,44,36,5,c)
			_prism(-8,-11,35,19,17,7,PAPER)
			_prism(-5,-9,0,15,20,7,MUTE)
			var stroke = 16 + 7*cos(phase*5) if running else 18.0
			_prism(-4,-6,stroke,12,16,30-stroke,MUTE)
			_prism(-7,-8,stroke-3,18,22,4,c)
			_windows(-15,15,21,1,INK)
		3: # Quartz seam
			_prism(-20,-16,0,37,32,5,c.darkened(0.35))
			for data in [[-24,0,28],[4,-9,37],[20,5,22],[-7,12,23]]:
				var x = data[0]
				var y = data[1]
				var z = data[2]
				poly([x-9,y,x-9,y-z+10,x,y-z,x+9,y-z+10,x+9,y,x,y+5],c)
				poly([x,y+5,x,y-z,x+9,y-z+10,x+9,y],c.darkened(0.25))
				poly([x-9,y-z+10,x,y-z,x+9,y-z+10,x,y-z+15],c.lightened(0.65))
		4: # Glassworks
			_stack(3,-17,41,c)
			_prism(-19,-14,0,36,31,20,c.darkened(0.22))
			for x in [-20,-6,8]:
				_prism(x,-15,20,10,33,8,c)
			_windows(-15,17,16,4,PAPER)
		5: # Robotic assembly arm
			_prism(-19,-17,0,37,35,8,c)
			_prism(-17,-8,8,14,13,9,c.darkened(0.26))
			var a = Vector2(-14,-14)
			var b = Vector2(-21,-36)
			var end = Vector2(15,-31+6*sin(phase*4) if running else -31)
			draw_polyline([a,b,end],c,11,true)
			for p in [a,b,end]:
				draw_circle(p,8,c)
				draw_circle(p,4,INK)
			for sign_x in [-1,1]:
				draw_line(end+Vector2(3*sign_x,5),end+Vector2(7*sign_x,16),PAPER,4,true)
			_prism(5,1,8,12,11,9,PAPER)
		6: # Freight depot
			_prism(-21,-18,0,42,37,23,c)
			_prism(-15,19,0,27,1,18,INK)
			for z in [7,12,17]: _prism(-14,20,z,25,1,2,PAPER)
			var top = _iso(0,-21,34)
			var front = _iso(0,21,34)
			var left = _iso(-24,21,23)
			var right = _iso(24,21,23)
			draw_colored_polygon([left,right,front],c)
			draw_colored_polygon([left,front,top,_iso(-24,-21,23)],c.lightened(0.35))
			draw_colored_polygon([front,right,_iso(24,-21,23),top],c.darkened(0.16))
		7: # City shops
			_prism(0,-17,0,20,29,39,c)
			for z in [34,23,12]: _windows(4,12,z,2,INK)
			_prism(-21,-15,0,21,34,21,c)
			_prism(-14,19,0,8,1,14,INK)
			for j in 4:
				_prism(-22+6*j,16,15,6,9,6,Color("f56564") if j%2==0 else PAPER)

func building(i: int, p: Vector2, s := 1.0, activity := 0.0, blocked := false, queued := 0, phase := 0.0):
	var c = COLORS[i]
	draw_set_transform(p+Vector2(0,10*s),0,Vector2.ONE*s)
	var pulse = 0.5+0.5*sin(phase*5)
	var alert = Color("ff675c")
	if blocked:
		draw_circle(Vector2(0,-10),43+4*pulse,Color(alert,0.17+0.12*pulse))
	_prism(-26,-26,-5,52,52,5,alert if blocked else Color("4c6886"))
	if not _regional_site(i,c,phase,activity>0 and not blocked):
		_industrial(i,c,phase,activity>0 and not blocked)
	for n in mini(queued,3):
		_prism(-26+n*10,17,0,8,8,8,alert if blocked else c)
	if blocked:
		draw_circle(Vector2(-38,-31),15,alert)
		draw_line(Vector2(-38,-40),Vector2(-38,-30),INK,5,true)
		draw_circle(Vector2(-38,-24),2.6,INK)
	draw_set_transform(Vector2.ZERO)
	if i<6:
		var badge = p+Vector2(36,21)*s
		draw_circle(badge,19*s,INK)
		icon(i,badge,0.45*s)

# Top-down vehicle. Freight glyphs stay upright as the cab turns.
func truck(i: int, p: Vector2, heading: float, s := 1.0):
	var c = COLORS[i]
	draw_set_transform(p,heading,Vector2.ONE*s)
	for x in [-16,10]:
		for y in [-14,9]:
			draw_rect(Rect2(x,y,9,5),Color("050910"))
	draw_rect(Rect2(-22,-12,44,24),INK)
	draw_rect(Rect2(-21,-11,25,22),c)
	draw_rect(Rect2(-19,-9,21,18),INK)
	poly([6,-10,17,-10,22,-6,22,6,17,10,6,10],PAPER)
	draw_rect(Rect2(12,-7,5,14),Color("294359"))
	draw_rect(Rect2(18,-5,4,10),c)
	draw_set_transform(Vector2.ZERO)
	icon(i,p-Vector2.from_angle(heading)*8*s,0.29*s)

func _goods(region: int, i: int, c: Color):
	var h = c.lightened(0.5)
	var d = c.darkened(0.28)
	var key = 10*region+i
	match key:
		10: # Wheat
			draw_line(Vector2(0,29),Vector2(0,-24),c,5,true)
			for y in [-12,3,18]:
				for side in [-1,1]:
					poly([0,y,16*side,y-17,20*side,y-7,0,y+7],h if side==1 else c)
			poly([0,-31,7,-21,0,-12,-7,-21],h)
		11: # Flour sack
			poly([-14,-29,14,-29,10,-16,23,2,24,21,15,26,-15,26,-24,21,-23,2,-10,-16],c)
			draw_rect(Rect2(-13,-19,26,6),INK)
			draw_circle(Vector2(0,7),12,h)
			draw_line(Vector2(-4,12),Vector2(4,2),d,4,true)
		12: # Bread
			box(Rect2(-30,-18,60,39),c,17)
			for x in [-15,0,15]:
				draw_line(Vector2(x,-15),Vector2(x-5,-2),h,6,true)
		13: # Milk carton
			poly([-19,-12,-10,-28,11,-28,19,-12,19,25,-19,25],c)
			draw_rect(Rect2(-19,-11,38,27),h)
			draw_circle(Vector2(0,3),8,d)
		14: # Cheese
			poly([-27,-8,-4,-22,27,0,27,22,-27,15],c)
			poly([-27,-8,-4,-22,27,0],h)
			for point in [Vector2(-16,4),Vector2(1,9),Vector2(18,12)]:
				draw_circle(point,4,d)
		15: # Sandwich
			for y in [12,4,-4,-12]:
				var color = LIME if y==4 else h if y==-12 else c
				poly([-29,y,-3,y-14,29,y,3,y+15],color)
		20: # Copper
			for x in [-14,12]:
				draw_circle(Vector2(x,4),15,c)
				draw_circle(Vector2(x,4),10,d)
			draw_circle(Vector2(0,-11),15,h)
			draw_circle(Vector2(0,-11),10,c)
		21: # Coil
			for y in [10,0,-10]:
				draw_arc(Vector2(0,y),17,0,TAU,24,c if y!=0 else d,7,true)
			draw_line(Vector2(15,9),Vector2(28,16),h,6,true)
		22,24: # Board / integrated circuit
			if key==24:
				for x in [-14,0,14]:
					draw_rect(Rect2(x-3,-30,6,60),h)
					draw_rect(Rect2(-30,x-3,60,6),h)
			box(Rect2(-23,-23,46,46),c,5)
			if key==24:
				draw_rect(Rect2(-13,-13,26,26),INK)
				draw_circle(Vector2(-6,-6),3,h)
			else:
				draw_polyline([Vector2(-13,-15),Vector2(-13,4),Vector2(11,4),Vector2(11,14)],INK,5,true)
				draw_circle(Vector2(9,-9),6,INK)
		23: # Wafer
			draw_circle(Vector2.ZERO,25,c)
			for x in [-7,7]:
				draw_line(Vector2(x,-20),Vector2(x,20),d,4,true)
				draw_line(Vector2(-20,x),Vector2(20,x),d,4,true)
		25: # Computer
			box(Rect2(-30,-23,60,41),c,6)
			draw_rect(Rect2(-23,-17,46,28),INK)
			draw_rect(Rect2(-4,14,8,9),c)
			draw_rect(Rect2(-16,22,32,5),h)
			draw_line(Vector2(-13,0),Vector2(-3,-10),h,4,true)
		30: # Oil
			poly([0,-31,18,-4,20,10,14,21,0,27,-14,21,-20,10,-18,-4],c)
			draw_arc(Vector2(0,6),13,1.8,3.2,8,h,5,true)
		31: # Resin barrel
			box(Rect2(-20,-26,40,52),c,7)
			for y in [-16,11]: draw_rect(Rect2(-23,y,46,6),d)
			draw_circle(Vector2.ZERO,6,h)
		32: # Polymer pellets
			for point in [Vector2(-14,12),Vector2(14,12),Vector2(0,-13)]:
				draw_circle(point,13,c)
				draw_circle(point-Vector2(3,3),5,h)
		33: # Salt
			_prism(-13,-11,-13,21,21,26,c)
			_prism(2,-3,-12,13,13,15,h)
		34: # Chlorine flask
			poly([-8,-26,8,-26,8,-6,25,19,20,25,-20,25,-25,19,-8,-6],h)
			poly([-10,5,10,5,18,19,-18,19],d)
			draw_rect(Rect2(-13,-28,26,6),c)
		35: # Pipes
			for y in [-11,11]:
				draw_line(Vector2(-15,y+6),Vector2(16,y-6),c,18,true)
				draw_circle(Vector2(16,y-6),9,h)
				draw_circle(Vector2(16,y-6),5,INK)
		42,45: # Chassis / finished car
			poly([-30,11,-30,-4,-19,-9,-10,-21,11,-21,19,-8,29,-5,29,11],c)
			poly([-12,-8,-6,-17,7,-17,12,-8],INK)
			for x in [-16,16]:
				draw_circle(Vector2(x,11),9,INK)
				if key==45: draw_circle(Vector2(x,11),6,h)
		43: # Rubber tree leaf
			poly([-21,24,-25,6,-13,-18,24,-26,20,7,5,22],c)
			draw_line(Vector2(-25,26),Vector2(12,-14),d,5,true)
		44: # Tire
			draw_circle(Vector2.ZERO,26,c)
			draw_circle(Vector2.ZERO,13,INK)
			draw_arc(Vector2.ZERO,20,PI,1.53*PI,12,h,5,true)
		50: # Log
			poly([-24,-3,9,-25,23,-4,-11,19],d)
			draw_circle(Vector2(16,-14),12,d)
			draw_circle(Vector2(-17,8),13,h)
			draw_circle(Vector2(-17,8),7,c)
		51,52: # Boards / pallet
			if key==52:
				for x in [-19,11]: draw_rect(Rect2(x,-26,8,52),d)
			for y in [-17,-3,11]: draw_rect(Rect2(-27,y,54,10),h if y==-17 else c)
		53: # Paper
			poly([-20,-26,6,-26,20,-13,20,26,-20,26],c)
			poly([6,-26,20,-13,6,-13],h)
			for y in [-6,5,16]: draw_rect(Rect2(-12,y,23,4),d)
		54,55: # Parcel / cargo container
			if key==54:
				_prism(-14,-13,-14,27,26,28,c)
				poly([-20,-17,-14,-20,14,-7,8,-4],h)
			else:
				draw_rect(Rect2(-30,-20,60,40),c)
				for x in range(-23,24,11): draw_rect(Rect2(x,-16,4,32),d)

func _regional_site(i: int, c: Color, phase: float, running: bool) -> bool:
	var key = art_region*10+i
	match key:
		10,11,13,30,31,34,43: # Farm silos and cylindrical storage tanks
			for x in [-17,10]:
				var y = -8 if x<0 else 0
				draw_rect(Rect2(x-13,y-25,26,31),c)
				draw_rect(Rect2(x+5,y-25,8,31),c.darkened(0.25))
				draw_rect(Rect2(x-13,y-7,26,5),PAPER)
				poly([x-15,y-25,x,y-37,x+15,y-25],c.lightened(0.47))
				if key==11:
					var centre = Vector2(x,y-17)
					for n in 4:
						var arm = Vector2.from_angle(n*PI/2+(phase if running else 0.3))
						draw_line(centre,centre+arm*17,PAPER,5,true)
					draw_circle(centre,4,INK)
		12,14,15,51: # Pitched roofs
			_industrial(6,c,phase,running)
			_stack(-14,-7,29,c.darkened(0.16))
		20,21,22,23,24,32,35,42,52,53,54,55:
			_prism(-21,-18,0,41,34,19,c)
			_windows(-15,16,15,4,INK)
			_prism(-17,-13,19,25,20,9,PAPER)
			if art_region==2:
				_prism(-13,-10,28,14,12,4,c)
				draw_line(Vector2(18,-12),Vector2(18,-40),MUTE,4,true)
				draw_circle(Vector2(18,-40),4,PAPER)
			else:
				for x in [-10,2,14]: _prism(x,-12,27,6,12,5,c)
		44: # Wheel workshop
			_industrial(2,c,phase,running)
			draw_circle(Vector2(-15,-10),10,INK)
			draw_circle(Vector2(-15,-10),5,c)
		50: # Forest
			for x in [-21,0,19]:
				var y = -11 if x==0 else 0
				draw_rect(Rect2(x-3,y-6,6,12),c)
				for k in [0,-12]:
					poly([x-16,y+k,x,y+k-27,x+16,y+k],LIME.darkened(0.28 if k==0 else 0.09))
		_: return false
	return true

# Muted landmarks sit behind interactive routes. No landmark represents a playable link.
func landscape():
	var blue = Color("192839")
	var line = Color("24374a")
	match art_region:
		0:
			for n in 3:
				draw_arc(Vector2(6,588),46+22*n,-1.7,1.65,24,line,3,true)
				draw_arc(Vector2(716,775),58+21*n,1.6,4.7,24,line,3,true)
		1:
			for x in [0,566]:
				for y in [465,810]:
					box(Rect2(x,y,154,83),Color("1a3132"),8)
					for n in 7:
						draw_line(Vector2(x+14+n*21,y+9),Vector2(x+14+n*21,y+74),Color("24403a"),6)
		2:
			for n in 3:
				var y = 480+22*n
				draw_polyline([Vector2(0,y),Vector2(158,y),Vector2(214,y+56)],line,5,true)
				draw_circle(Vector2(214,y+56),9,line)
				draw_polyline([Vector2(720,y+281),Vector2(612,y+281),Vector2(532,y+361)],line,5,true)
				draw_circle(Vector2(532,y+361),9,line)
		3:
			for x in [13,707]:
				draw_line(Vector2(x,325),Vector2(x,971),blue,18)
				for n in 9: draw_rect(Rect2(x-15,338+n*76,30,8),line)
		4:
			for y in [516,776]:
				draw_line(Vector2(0,y),Vector2(720,y),blue,28)
				draw_dashed_line(Vector2(0,y),Vector2(720,y),line,4,21)
		5:
			for y in [516,776]:
				for x in range(0,720,25): draw_rect(Rect2(x,y-16,6,32),blue)
				for dy in [-9,9]: draw_line(Vector2(0,y+dy),Vector2(720,y+dy),line,4)
