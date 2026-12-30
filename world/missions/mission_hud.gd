class_name MissionHud
extends CanvasLayer

## Heads-up display of a long operation run (the "operations" system).
##
## The panel on the left lists every station of the run: number, title and a
## short status. The current station is gold and carries a progress bar,
## finished stations are dimmed and marked with a tick, upcoming ones stay
## grey. Under the list sits the active task with its progress in percent
## and the surprise modifiers of the current station. The operation name,
## its difficulty and the mission timer sit in the top right corner, short
## messages pop up at the bottom centre.
##
## Everything on this layer ignores the mouse, so the combat HUD underneath
## keeps receiving every click.

const PANEL_LEFT: float = 12.0
const PANEL_TOP: float = 36.0
const PANEL_WIDTH: float = 226.0
const PANEL_BOTTOM: float = 196.0
const MESSAGE_LIFETIME: float = 3.0

const COL_DIM: Color = Color(0.62, 0.62, 0.58)
const COL_PENDING: Color = Color(0.75, 0.78, 0.8)

var _last_stratagem_ui_key: String = ""


## Marker in front of a station: the number of the station, or a drawn tick
## when the station is done. The tick is drawn by hand, the theme font has no
## check glyph.
class StationMark extends Control:
	var text: String = ""
	var col: Color = Color.WHITE
	var show_tick: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(22.0, 16.0)

	func set_mark(value: String, color: Color, tick: bool) -> void:
		text = value
		col = color
		show_tick = tick
		queue_redraw()

	func _draw() -> void:
		if show_tick:
			draw_polyline(PackedVector2Array([
				Vector2(3.0, 9.0), Vector2(7.0, 13.0), Vector2(17.0, 3.0)
			]), col, 2.0, true)
			return
		draw_string(VietnamTheme.FONT_BOLD, Vector2(0.0, 12.0), text,
				HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, col)

# Public handles, so the run controller (and the verification test) can read
# what the HUD currently shows.
var station_panel: PanelContainer = null
var station_count_label: Label = null
var operation_label: Label = null
var difficulty_label: Label = null
var timer_label: Label = null
var active_task_label: Label = null
var active_desc_label: Label = null
var progress_label: Label = null
var progress_bar: ProgressBar = null
var modifier_box: HFlowContainer = null
var message_box: VBoxContainer = null
## The compass that shows the way to the task.
## index -> {"title": Label, "status": Label, "bar": ProgressBar, "mark": StationMark}
var station_rows: Dictionary = {}
var optional_rows:Dictionary={}
var tracked_side_index:int=-1
var tracked_main_index:int=-1
var tracked_find_id:=""

class MissionMinimap extends Control:
	const ZoneArt = preload("res://ui/objective_zone_visual.gd")
	var map_size: Vector2 = Vector2(3600.0, 3600.0)
	var player_positions: Array[Vector2] = []
	var player_slots: Array[int] = []
	var local_slot:int=0
	var objective_data: Array[Dictionary] = []
	var tracked_side_index:int=-1
	var tracked_main_index:int=-1
	var tracked_find_id:=""
	var extract_pos: Vector2 = Vector2.ZERO
	var landing_pos: Vector2 = Vector2.ZERO
	var extraction_open: bool = false
	var enemy_positions: Array[Vector2] = []
	var dirt_patches: Array = []
	var water_bodies: Array = []
	var trenches: Array = []
	var obstacles: Array = []
	var chunk_grid: Array = []
	var relief: ImageTexture
	var map_rivers: Array = []
	var map_trails: Array = []
	var map_massifs: Array = []
	var sector_tex_path: String = ""
	var biome: String = "jungle"
	var show_labels: bool = false
	var is_local_radar: bool = false
	var local_view_radius: float = 880.0
	const TROPHY_RADAR_RADIUS: float = 300.0
	var trophy_radar_radius:float=TROPHY_RADAR_RADIUS
	var trophies: Array = []
	var pings: Array = []
	static var _chunk_tex_cache: Dictionary = {}

	static func is_trophy_visible_on_radar(trophy_pos: Vector2, viewer_pos: Vector2, radius: float = TROPHY_RADAR_RADIUS) -> bool:
		return trophy_pos.distance_to(viewer_pos) <= radius

	# Use the same visibility predicate for drawing and map hit-testing.
	func finding_visible(tr:Dictionary)->bool:
		if bool(tr.get("surveyed",false)) or bool(tr.get("discovered",false)):return true
		if tr.has("discovered"):return false
		for pp in player_positions:
			if is_trophy_visible_on_radar(Vector2(tr.pos),pp,trophy_radar_radius):return true
		return false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR

	static func _get_chunk_tex(path: String) -> Texture2D:
		if path.is_empty():
			return null
		if _chunk_tex_cache.has(path):
			return _chunk_tex_cache[path] as Texture2D
		var tex := load(path) as Texture2D
		if tex != null:
			_chunk_tex_cache[path] = tex
		return tex

	func set_terrain(b: String, water: Array, tr: Array, obs: Array, patches: Array = [], l_pos: Vector2 = Vector2.ZERO, c_grid: Array = [], sector_path: String = "") -> void:
		biome = b
		water_bodies = water
		trenches = tr
		obstacles = obs
		dirt_patches = patches
		landing_pos = l_pos
		chunk_grid = c_grid
		sector_tex_path = sector_path
		queue_redraw()

	func set_data(
			m_size: Vector2,
			p_pos: Array[Vector2],
			objs: Array[Dictionary],
			ex_pos: Vector2,
			ex_open: bool,
			e_pos: Array[Vector2], slots:Array[int]=[], viewer_slot:int=0) -> void:
		map_size = m_size if m_size.x > 0.0 and m_size.y > 0.0 else Vector2(3600.0, 3600.0)
		player_positions = p_pos
		player_slots=slots.duplicate()
		local_slot=viewer_slot
		objective_data = objs
		extract_pos = ex_pos
		extraction_open = ex_open
		enemy_positions = e_pos
		queue_redraw()

	func _world_to_map(world_pos: Vector2, view_center: Vector2, view_half: float) -> Vector2:
		if is_local_radar:
			var rel := (world_pos - view_center) / maxf(view_half, 1.0)
			return size * 0.5 + rel * (minf(size.x, size.y) * 0.5)
		return Vector2(world_pos.x * (size.x / map_size.x), world_pos.y * (size.y / map_size.y))


	# Stable squad slots are not inferred from the filtered alive-player list.
	# Nearby icons share a compact label, including players sitting in one jeep.
	func _player_marker_groups(center:Vector2,half:float)->Array[Dictionary]:
		var groups:Array[Dictionary]=[]
		for i in player_positions.size():
			var point:=_world_to_map(player_positions[i],center,half)
			var slot:int=player_slots[i] if i<player_slots.size() else 0
			var own:bool=slot>0 and slot==local_slot
			var target:Dictionary={}
			for group in groups:
				if Vector2(group.pos).distance_to(point)<13.:
					target=group;break
			if target.is_empty():
				target={"pos":point,"slots":PackedInt32Array(),"local":false}
				groups.append(target)
			if slot>0 and not target.slots.has(slot):
				var members:PackedInt32Array=target.slots
				members.append(slot);members.sort();target.slots=members
			if own:target.local=true;target.pos=point
		return groups

	func _viewer_center()->Vector2:
		if local_slot>0 and player_slots.has(local_slot):
			var idx:=player_slots.find(local_slot)
			if idx>=0 and idx<player_positions.size():return player_positions[idx]
		return player_positions[0] if not player_positions.is_empty() else map_size*.5

	func _map_label(anchor:Vector2,text:String,font_size:int,col:Color,dy:float=3.)->void:
		if text.is_empty():return
		var width:=VietnamTheme.FONT_BOLD.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
		var x:=anchor.x+8.
		if x+width>size.x-3.:x=anchor.x-8.-width
		x=clampf(x,3.,maxf(3.,size.x-width-3.))
		var y:=clampf(anchor.y+dy,float(font_size)+2.,size.y-3.)
		var pos:=Vector2(x,y)
		draw_string_outline(VietnamTheme.FONT_BOLD,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,2,Color("#151b12"))
		draw_string(VietnamTheme.FONT_BOLD,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,col)

	# A field chart, not a live satellite view. Use only the generated relief
	# and large geographic features; sprite animations and lighting cannot
	# leak onto the chart. The existing objective overlay is independent.
	func set_field_chart(height:Image,rivers:Array,trails:Array,massifs:Array)->void:
		map_rivers=rivers
		map_trails=trails
		map_massifs=massifs
		relief=null
		if height!=null and not height.is_empty():
			var low:Image=height.duplicate()
			low.resize(48,48,Image.INTERPOLATE_BILINEAR)
			low.resize(144,144,Image.INTERPOLATE_BILINEAR)
			var img:=Image.create(144,144,false,Image.FORMAT_RGB8)
			var base:=Color("#4c5036")
			match biome:
				"rice_paddy":base=Color("#53543a")
				"swamp":base=Color("#454f3d")
				"rocks":base=Color("#565345")
			for y in 144:
				for x in 144:
					var v:=low.get_pixel(x,y).r
					var band:=floorf(v*7.)
					var lower:=floorf(low.get_pixel(maxi(0,x-1),y).r*7.)
					var upper:=floorf(low.get_pixel(x,maxi(0,y-1)).r*7.)
					var col:=base.lerp(Color("#837c55"),clampf((band-1.)/6.,0.,1.)*.45)
					if band!=lower or band!=upper:col=col.darkened(.085)
					img.set_pixel(x,y,col)
			relief=ImageTexture.create_from_image(img)
		queue_redraw()

	func _chart_points(points:PackedVector2Array,center:Vector2,half:float,offset:=Vector2.ZERO)->PackedVector2Array:
		var result:=PackedVector2Array()
		for p in points:result.append(_world_to_map(p+offset,center,half))
		return result

	func _draw_field_terrain(center:Vector2,half:float,scale_x:float)->void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("#4c5036"))
		if relief:
			var origin:=_world_to_map(Vector2.ZERO,center,half)
			var finish:=_world_to_map(map_size,center,half)
			draw_texture_rect(relief,Rect2(origin,finish-origin),false)
		# Only contiguous wooded districts, no individual trees or rocks.
		for district in map_massifs:
			var poly:PackedVector2Array=district.get("poly",PackedVector2Array())
			if poly.size()<3:continue
			var mapped:=_chart_points(poly,center,half)
			draw_colored_polygon(mapped,Color("#293b2a").lerp(Color(0.22,0.27,0.17,0.6),.5))
		for route in map_trails:
			if route.size()<2:continue
			var line:=_chart_points(route,center,half)
			draw_polyline(line,Color("#343726"),2.7,true)
			draw_polyline(line,Color("#7b7350"),1.15,true)
		var water:=Color("#344e50")
		var shore:=Color("#263b38")
		for body in water_bodies:
			var points:PackedVector2Array=body.get("pts",PackedVector2Array())
			if points.size()<3:continue
			var mapped:=_chart_points(points,center,half,Vector2(body.get("pos",Vector2.ZERO)))
			draw_colored_polygon(mapped,water)
			mapped.append(mapped[0])
			draw_polyline(mapped,shore,1.15,true)
		for river in map_rivers:
			var points:PackedVector2Array=river.get("points",PackedVector2Array())
			if points.size()<2:continue
			var line:=_chart_points(points,center,half)
			var width:=maxf(2.4,float(river.get("width",90.))*scale_x)
			draw_polyline(line,shore,width+1.6,true)
			draw_polyline(line,water,width,true)
			# Known crossings mark actual walkable connections, not decoration.
			for crossing in river.get("crossings",[]):
				if not crossing.get("is_bridge",false) or not crossing.has("bridge_entry") or not crossing.has("bridge_exit"):continue
				var a:=_world_to_map(crossing.bridge_entry,center,half)
				var b:=_world_to_map(crossing.bridge_exit,center,half)
				draw_line(a,b,Color("#292d23"),3.6,true)
				draw_line(a,b,Color("#a99a6e"),1.65,true)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 2.0 or h <= 2.0:
			return

		var view_center := _viewer_center()
		var view_half := local_view_radius
		var sx := (minf(w, h) * 0.5) / view_half if is_local_radar else (w / map_size.x)
		var sy := sx if is_local_radar else (h / map_size.y)

		_draw_field_terrain(view_center,view_half,sx)
		# Subtle survey grid, not a second high-contrast layer.
		var grid_col := Color(0.16, 0.15, 0.10, 0.18)
		for g in range(1, MissionGenerator.GRID_COLS):
			var gx := w * float(g) / float(MissionGenerator.GRID_COLS)
			var gy := h * float(g) / float(MissionGenerator.GRID_ROWS)
			draw_line(Vector2(gx, 0.0), Vector2(gx, h), grid_col, 1.0)
			draw_line(Vector2(0.0, gy), Vector2(w, gy), grid_col, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(ZoneArt.RING,.66), false, 1.6)

		# Enemies
		for ep in enemy_positions:
			var p := _world_to_map(ep, view_center, view_half)
			if p.x >= -4.0 and p.x <= w + 4.0 and p.y >= -4.0 and p.y <= h + 4.0:
				draw_circle(p, 2.5 if not show_labels else 3.2, Color(0.95, 0.20, 0.18, 0.92))

		# Extraction pad (clamp onto radar edge if off-radar)
		var ex := _world_to_map(extract_pos, view_center, view_half)
		var ex_col := Color(ZoneArt.MAP_EVAC, .96 if extraction_open else .62)
		var ex_clamped := Vector2(clampf(ex.x, 8.0, w - 8.0), clampf(ex.y, 8.0, h - 8.0))
		var ex_r := 6.0 if show_labels else 4.5
		draw_arc(ex_clamped, ex_r + 2.0, 0.0, TAU, 24, Color(ZoneArt.INK,.9), 3.2,true)
		draw_arc(ex_clamped, ex_r + 2.0, 0.0, TAU, 24, ex_col, 1.8,true)
		draw_circle(ex_clamped, ex_r * 0.55, ex_col)
		if show_labels:
			_map_label(ex_clamped,"ЭВАК",12,ex_col)

		# Objectives (clamp incomplete markers to radar edge on local radar)
		for obj in objective_data:
			var pos: Vector2 = obj.get("pos", Vector2.ZERO)
			var op := _world_to_map(pos, view_center, view_half)
			var done:=bool(obj.get("done",false))
			var failed:=bool(obj.get("failed",false))
			var active:=bool(obj.get("active",false))
			var resource_ready:=bool(obj.get("resource_available",false))
			if is_local_radar and ((done and not resource_ready) or failed):
				if op.x < 0.0 or op.x > w or op.y < 0.0 or op.y > h:
					continue
			var draw_p := Vector2(clampf(op.x, 8.0, w - 8.0), clampf(op.y, 8.0, h - 8.0)) if is_local_radar else op
			var col := Color(ZoneArt.MAP_DONE,.74) if done else (ZoneArt.MAP_ACTIVE if active else ZoneArt.MAP_IDLE)
			var r := (7.0 if show_labels else 5.6) if active else (5.8 if show_labels else 4.4)
			if bool(obj.get("reserve_evac",false)):
				col=ZoneArt.MAP_EVAC
				draw_arc(draw_p,r+2.,0.,TAU,24,Color(ZoneArt.INK,.9),3.2,true)
				draw_arc(draw_p,r+2.,0.,TAU,24,col,1.8,true)
				draw_circle(draw_p,r*.5,col)
			elif bool(obj.get("optional_area",false)):
				# Approximate field reconnaissance area, not precise POI.
				col=ZoneArt.MAP_OPTIONAL
				var rr:=maxf(10.,float(obj.get("area_radius",420.))*minf(w/map_size.x,h/map_size.y))
				for arc in 4:
					var angle:=float(arc)*PI*.5+.15
					draw_arc(draw_p,rr,angle,angle+PI*.30,10,Color(ZoneArt.INK,.85),3.0,true)
					draw_arc(draw_p,rr,angle,angle+PI*.30,10,col,1.3,true)
				var marked:=int(obj.get("side_index",-1))==tracked_side_index and tracked_side_index>=0
				draw_circle(draw_p,2.4,ZoneArt.MAP_ACTIVE if marked else col)
			elif bool(obj.get("signal_area",false)):
				# A friendly, explicitly deployed game area, not enemy intel.
				col=Color("#b9c9a0")
				var rr:=maxf(9.,float(obj.get("area_radius",91.))*minf(w/map_size.x,h/map_size.y))
				for arc in 4:
					var angle:=float(arc)*PI*.5+.14
					draw_arc(draw_p,rr,angle,angle+PI*.30,9,Color(ZoneArt.INK,.85),3.,true)
					draw_arc(draw_p,rr,angle,angle+PI*.30,9,col,1.4,true)
				draw_circle(draw_p,2.2,col)
			elif bool(obj.get("search_area",false)):
				# A broad map area, not the precise concealed object.
				col=ZoneArt.MAP_IDLE
				var rr:=maxf(8.,MissionObjective.SEARCH_SECTOR_RADIUS*minf(w/map_size.x,h/map_size.y))
				# Broken survey marks printed in the same ink as the other field-map symbols.
				for arc in 4:
					var angle:=float(arc)*PI*.5+.13
					var width:=PI*(.25 if arc%2==0 else .19)
					draw_arc(draw_p,rr,angle,angle+width,9,Color(ZoneArt.INK,.82),3.3,true)
					draw_arc(draw_p,rr,angle,angle+width,9,col,1.4,true)
				if show_labels:
					var num:=str(obj.get("codename","")).get_slice(" ",1)
					if num.is_empty():num="?"
					var nw:=VietnamTheme.FONT_BOLD.get_string_size(num,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x
					draw_string_outline(VietnamTheme.FONT_BOLD,draw_p+Vector2(-nw*.5,3.),num,HORIZONTAL_ALIGNMENT_LEFT,-1,10,2,Color("151b12"))
					draw_string(VietnamTheme.FONT_BOLD,draw_p+Vector2(-nw*.5,3.),num,HORIZONTAL_ALIGNMENT_LEFT,-1,10,col)
			elif bool(obj.get("coop",false)):
				col=ZoneArt.MAP_COOP
				draw_rect(Rect2(draw_p-Vector2.ONE*r,Vector2.ONE*r*2.),col,false,1.8,true)
			elif bool(obj.get("optional",false)):
				col=Color(ZoneArt.MAP_OPTIONAL,.64 if done and not resource_ready else .94)
				draw_arc(draw_p,r,0.,TAU,16,col,1.8,true)
				if resource_ready:
					if str(obj.get("resource_kind","stock"))=="rest":
						# Small clock face in the existing optional marker.
						draw_line(draw_p,draw_p+Vector2(0,-3.),col,1.6,true)
						draw_line(draw_p,draw_p+Vector2(2.5,1.5),col,1.6,true)
					else:
						draw_line(draw_p+Vector2(-3,0),draw_p+Vector2(3,0),col,1.6,true)
						draw_line(draw_p+Vector2(0,-3),draw_p+Vector2(0,3),col,1.6,true)
				elif done:draw_line(draw_p+Vector2(-2,0),draw_p+Vector2(2,0),col,1.6,true)
				if (not done or resource_ready) and int(obj.get("side_index",-1))==tracked_side_index and tracked_side_index>=0:
					for corner in 4:
						var d:=Vector2.from_angle(PI*.25+float(corner)*PI*.5)
						var p:=draw_p+d*(r+4.)
						draw_polyline(PackedVector2Array([p-d*3.+d.orthogonal()*3.,p,p-d*3.-d.orthogonal()*3.]),Color(ZoneArt.INK,.94),3.2,true)
						draw_polyline(PackedVector2Array([p-d*3.+d.orthogonal()*3.,p,p-d*3.-d.orthogonal()*3.]),ZoneArt.MAP_ACTIVE,1.2,true)
			elif failed:
				col=ZoneArt.MAP_FAILED
				draw_line(draw_p-Vector2.ONE*r*.65,draw_p+Vector2.ONE*r*.65,col,1.8,true)
				draw_line(draw_p+Vector2(-1,1)*r*.65,draw_p+Vector2(1,-1)*r*.65,col,1.8,true)
			elif done:
				draw_circle(draw_p, r * 0.75, col)
			else:
				var diamond := PackedVector2Array([
					draw_p + Vector2(0.0, -r),
					draw_p + Vector2(r, 0.0),
					draw_p + Vector2(0.0, r),
					draw_p + Vector2(-r, 0.0)
				])
				draw_colored_polygon(diamond,Color(ZoneArt.INK,.86))
				var perimeter:=diamond.duplicate()
				perimeter.append(diamond[0])
				draw_polyline(perimeter,Color(ZoneArt.INK,.9),3.0,true)
				draw_polyline(perimeter,col,1.5,true)
				if active:draw_circle(draw_p,2.0,col)
			if not done and not failed and tracked_main_index>=0 and int(obj.get("main_index",-1))==tracked_main_index:
				for corner in 4:
					var d:=Vector2.from_angle(PI*.25+float(corner)*PI*.5)
					var p:=draw_p+d*(r+4.)
					var points:=PackedVector2Array([p-d*3.+d.orthogonal()*3.,p,p-d*3.-d.orthogonal()*3.])
					draw_polyline(points,Color(ZoneArt.INK,.94),3.2,true)
					draw_polyline(points,ZoneArt.MAP_ACTIVE,1.2,true)
			# A tiny printed register glyph sits INSIDE the already-existing
			# marker. It changes only while an actual terminal awaits input.
			var terminal_ready:bool=bool(obj.get("terminal_ready",false)) and not done and not failed
			if terminal_ready:
				var glyph_size:=Vector2(7.,9.) if show_labels else Vector2(5.,7.)
				var paper:=Rect2(draw_p-glyph_size*.5,glyph_size)
				draw_rect(paper.grow(1.),Color(ZoneArt.INK,.95))
				draw_rect(paper,col,false,1.2)
				draw_line(paper.position+Vector2(1.5,2.5),Vector2(paper.end.x-1.5,paper.position.y+2.5),col,1.,true)
				draw_line(paper.position+Vector2(1.5,4.5),Vector2(paper.end.x-1.5,paper.position.y+4.5),col,1.,true)
			if show_labels and not bool(obj.get("search_area",false)):
				var label := str(obj.get("terminal_caption", "")) if terminal_ready else str(obj.get("codename", ""))
				_map_label(draw_p,label,12,col,-9. if terminal_ready else 3.)
				if bool(obj.get("mod_revealed", false)):
					var badges: Array = obj.get("mod_badges", [])
					if not badges.is_empty():
						var badge_str := ""
						for b in badges:
							badge_str += "[%s]" % str(b)
						_map_label(draw_p,badge_str,10,ZoneArt.MAP_IDLE,15. if draw_p.y<size.y-20. else -9.)

		# Findings: normal proximity or a completed civilian route survey.
		for tr in trophies:
			var t_pos: Vector2 = tr.get("pos", Vector2.ZERO)
			if not finding_visible(tr):continue
			var tp := _world_to_map(t_pos, view_center, view_half)
			var t_type := String(tr.get("type", "dogtag"))
			if bool(tr.get("surveyed",false)):
				draw_arc(tp,6.,0.,PI*.7,8,ZoneArt.MAP_IDLE,1.3,true)
				draw_arc(tp,6.,PI,PI*1.7,8,ZoneArt.MAP_IDLE,1.3,true)
			match t_type:
				"field_cache":
					var c:=ZoneArt.MAP_IDLE
					var pack:=PackedVector2Array([tp+Vector2(-5,-2),tp+Vector2(0,-5),tp+Vector2(5,-2),tp+Vector2(5,3),tp+Vector2(0,5),tp+Vector2(-5,3)])
					draw_colored_polygon(pack,Color(ZoneArt.INK,.95));pack.append(pack[0]);draw_polyline(pack,c,1.3,true)
					draw_line(tp+Vector2(-5,-2),tp+Vector2(0,1),c,1.,true)
					draw_line(tp+Vector2(0,1),tp+Vector2(5,-2),c,1.,true)
					if show_labels:_map_label(tp,"ПРИПАСЫ",9,c)
				"intel":
					var d := PackedVector2Array([
						tp + Vector2(0.0, -3.5),
						tp + Vector2(3.5, 0.0),
						tp + Vector2(0.0, 3.5),
						tp + Vector2(-3.5, 0.0)
					])
					draw_colored_polygon(d, Color.WHITE)
				"blackbox":
					draw_rect(Rect2(tp - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color.WHITE, true)
				_:
					draw_circle(tp, 3.0, Color(0.86, 0.90, 0.94))
			if not tracked_find_id.is_empty() and str(tr.get("find_id",""))==tracked_find_id:
				# Same gold corner brackets as a selected optional objective.
				for corner in 4:
					var d:=Vector2.from_angle(PI*.25+float(corner)*PI*.5)
					var point:=tp+d*10.
					var angle_points:=PackedVector2Array([point-d*3.+d.orthogonal()*3.,point,point-d*3.-d.orthogonal()*3.])
					draw_polyline(angle_points,Color(ZoneArt.INK,.94),3.2,true)
					draw_polyline(angle_points,ZoneArt.MAP_ACTIVE,1.2,true)

		# Players: local operative is cream, team is soft green. Stable slot
		# numbers agree with the squad list and remain when a teammate dies.
		for group in _player_marker_groups(view_center,view_half):
			var pl:Vector2=group.pos
			var own:bool=group.local
			var col:=Color("#f0e7cb") if own else Color("#a5c280")
			if group.slots.is_empty():col=Color.WHITE
			draw_circle(pl, 5.0 if show_labels else 4.0, Color(0.05, 0.06, 0.07, 1.0))
			draw_circle(pl, 2.8, col)
			draw_arc(pl, 6.5 if show_labels else 5.2, 0.0, TAU, 12, col, 1.3)
			if show_labels and not group.slots.is_empty():
				var tags:PackedStringArray=[]
				for slot in group.slots:tags.append(str(slot))
				_map_label(pl,"/".join(tags)+(" · ВЫ" if own else ""),11,col,-4.)

		# Pings (F8)
		for pg in pings:
			if pg is Dictionary:
				var p_world: Vector2 = pg.get("pos", Vector2.ZERO)
				var p_kind: String = str(pg.get("kind", "ground"))
				var p_col := Color(0.95, 0.85, 0.25)
				if p_kind == "enemy":
					p_col = Color(1.0, 0.25, 0.20)
				elif p_kind == "trophy":
					p_col = Color(0.25, 0.95, 0.88)
				elif p_kind=="signal":
					p_col=Color("#b9c9a0")
				var pm := _world_to_map(p_world, view_center, view_half)
				var pm_c := Vector2(clampf(pm.x, 6.0, w - 6.0), clampf(pm.y, 6.0, h - 6.0)) if is_local_radar else pm
				if p_kind=="signal":
					var diamond:=PackedVector2Array([pm_c+Vector2(0,-6),pm_c+Vector2(6,0),pm_c+Vector2(0,6),pm_c+Vector2(-6,0),pm_c+Vector2(0,-6)])
					draw_polyline(diamond,Color(ZoneArt.INK,.9),3.,true);draw_polyline(diamond,p_col,1.5,true)
				else:
					draw_arc(pm_c, 6.5, 0.0, TAU, 12, p_col, 2.0)
					draw_circle(pm_c, 2.5, p_col)
				var slot:=int(pg.get("player_index",0))
				if show_labels and slot>0:_map_label(pm_c,str(slot),12,p_col)


class TeammateIndicatorsLayer extends Control:
	var indicators: Array[Dictionary] = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		for ind in indicators:
			var pos: Vector2 = ind.get("screen_pos", Vector2.ZERO)
			var ang: float = float(ind.get("angle", 0.0))
			var col: Color = ind.get("color", Color(0.3, 0.85, 1.0))
			var label: String = str(ind.get("name", ""))
			var dir := Vector2(cos(ang), sin(ang))
			var perp := Vector2(-dir.y, dir.x)
			var tip := pos + dir * 12.0
			var left := pos - dir * 8.0 + perp * 7.0
			var right := pos - dir * 8.0 - perp * 7.0
			draw_colored_polygon(PackedVector2Array([tip, left, right]), col)
			draw_polyline(PackedVector2Array([tip, left, right, tip]), Color.BLACK, 1.5, true)
			if not label.is_empty():
				draw_string(VietnamTheme.FONT_BOLD, pos + Vector2(-36.0, -14.0), label,
						HORIZONTAL_ALIGNMENT_CENTER, 72.0, 11, Color.BLACK)
				draw_string(VietnamTheme.FONT_BOLD, pos + Vector2(-37.0, -15.0), label,
						HORIZONTAL_ALIGNMENT_CENTER, 72.0, 11, col)


var _root: Control = null
var command_surface:Control
var _cinematic_fade:=preload("res://ui/cinematic_hud_fade.gd").new()
var _insertion_hud_alpha:=1.
var _stations_list: VBoxContainer = null
var _messages: Array = []
var _total: int = 0
var _active_index: int = -1
signal map_visibility_changed(open: bool)
signal map_ping_requested(world_pos:Vector2)

var minimap: MissionMinimap = null
var tactical_map: MissionMinimap = null
var _support_map_label:Label
const SQUAD_PREPARATION:=preload("res://scripts/squad_preparation.gd")
var _tactical_panel: Control = null
var _minimap_corner: Control = null
var _map_overview:SubViewport
var _operation_header:VBoxContainer
var _map_layout_queued:=false
var _comms_jammed: bool = false
var _stratagem_panel: PanelContainer = null
var _stratagem_list: VBoxContainer = null
var _modifier_banner: PanelContainer = null
var _modifier_banner_vbox: VBoxContainer = null
var _modifier_banner_ttl: float = 0.0
var reinforcements_label: Label = null
var _teammate_layer: TeammateIndicatorsLayer = null
var active_teammate_indicators: Array[Dictionary] = []


func _ready() -> void:
	layer = 12
	_build_ui()

func set_insertion_hud_alpha(alpha:float)->void:
	# Keep important transient notices readable; both normal and future
	# operation layouts can use this same root-level presentation hook.
	_insertion_hud_alpha=alpha
	if is_instance_valid(command_surface):command_surface.set_reveal(alpha)
	_cinematic_fade.apply(_root,alpha,[message_box,_modifier_banner,command_surface])



# ==============================================================================
# PUBLIC API
# ==============================================================================

## Name of the running operation and the title of its difficulty level.
func enable_command_surface(world:Node,combat_hud:InGameHUD)->void:
	if is_instance_valid(command_surface):return
	command_surface=preload("res://ui/operation_command_surface.gd").new()
	command_surface.name="CommandSurface"
	_root.add_child(command_surface)
	command_surface.configure(world,self)
	command_surface.set_reveal(_insertion_hud_alpha)
	var emphasis := preload("res://ui/focus_vignette.gd").new()
	emphasis.name = "FocusVignette"
	emphasis.configure(world,self,combat_hud)
	add_child(emphasis)
	# These carry actual text/state for the new surface and map, but are no
	# longer rendered as duplicate cards.
	station_panel.hide();_operation_header.hide();message_box.hide()
	if is_instance_valid(combat_hud):
		combat_hud.use_command_surface=true
		combat_hud.tactical_status_panel.hide()
		if is_instance_valid(combat_hud.inventory_container):combat_hud.inventory_container.hide()
		if is_instance_valid(combat_hud.operation_slot_panel):combat_hud.operation_slot_panel.hide()

func set_operation(op_name: String, difficulty_title: String) -> void:
	if operation_label:
		operation_label.text = "ОПЕРАЦИЯ: %s" % op_name.to_upper()
	if difficulty_label:
		difficulty_label.text = "СЛОЖНОСТЬ: %s" % difficulty_title.to_upper()


## Replaces the station list. Every entry is
## {"index": int, "title": String, "desc": String}.
func set_stations(stations: Array) -> void:
	if _stations_list == null:
		return
	for child in _stations_list.get_children():
		_stations_list.remove_child(child)
		child.queue_free()
	station_rows.clear()
	optional_rows.clear()
	_total = stations.size()
	_active_index = -1

	for i in range(stations.size()):
		var st: Dictionary = stations[i]
		var idx := int(st.get("index", i))
		var title := str(st.get("title", ""))
		var desc := str(st.get("desc", ""))
		var row := _make_station_row(idx, title, desc)
		_stations_list.add_child(row["root"])
		station_rows[idx] = row

	_refresh_header()
	# The first station of a fresh run is the current one.
	if _total > 0:
		set_station_state(0, "active", "")

func set_optional_stations(rows:Array)->void:
	if _stations_list==null:return
	for row in optional_rows.values():
		if is_instance_valid(row.root):row.root.queue_free()
	optional_rows.clear()
	for i in rows.size():
		var st:Dictionary=rows[i]
		var row:=_make_station_row(i,"+ "+str(st.title),str(st.desc))
		_stations_list.add_child(row.root)
		optional_rows[i]=row
		set_optional_state(i,false,"ОСМОТР",0.)

func set_optional_intel(index:int,title:String,reward:int,benefit:String="")->void:
	if not optional_rows.has(index):return
	var row:Dictionary=optional_rows[index]
	row.title.text="+ "+title
	row.desc="Необязательно · +%d XP при эвакуации"%reward if reward>=0 else "Разведданные неточны · осмотрите район"
	if reward>=0 and not benefit.is_empty():row.desc+=" · "+benefit

func set_optional_state(index:int,done:bool,status:String,fraction:float)->void:
	if not optional_rows.has(index):return
	var row:Dictionary=optional_rows[index]
	var pct:=clampf(fraction,0.,1.)*100.
	# Theme overrides trigger Control theme/layout invalidation. Do not
	# repeat them for the same completed/active state every HUD tick.
	if not row.has("optional_done_cached") or bool(row.optional_done_cached)!=done:
		row.optional_done_cached=done
		var col:=COL_DIM if done else Color("#d0bd7c")
		row.mark.set_mark("+",col,done)
		row.title.add_theme_color_override("font_color",col)
		row.status.add_theme_color_override("font_color",col)
	if row.status.text!=status:row.status.text=status
	row.done=done
	var show_bar:=not done and fraction>0.
	if row.bar.visible!=show_bar:row.bar.visible=show_bar
	if not is_equal_approx(float(row.bar.value),pct):row.bar.value=pct


## Marks one station. "state" is "done", "active" or "pending",
## "status" is a short progress string ("2/5", "80%", "ГОТОВO").
func set_station_state(index: int, state: String, status: String) -> void:
	if not station_rows.has(index):
		return
	var row: Dictionary = station_rows[index]
	if row.get("last_state","")==state and row.get("last_status","")==status and (state!="active" or _active_index==index):return
	row["last_state"]=state;row["last_status"]=status
	var mark: StationMark = row["mark"]
	var title: Label = row["title"]
	var status_lbl: Label = row["status"]
	var bar: ProgressBar = row["bar"]
	status_lbl.text = status
	row["done"] = state == "done"

	match state:
		"done":
			mark.set_mark("", COL_DIM, true)
			title.add_theme_color_override("font_color", COL_DIM)
			status_lbl.add_theme_color_override("font_color", COL_DIM)
			bar.visible = false
			bar.value = 100.0
		"failed":
			var failed_col:=Color("#d68770")
			mark.set_mark("×",failed_col,false)
			title.add_theme_color_override("font_color",failed_col)
			status_lbl.add_theme_color_override("font_color",failed_col)
			bar.visible=false;bar.value=0.
			if _active_index==index:_active_index=-1
		"active":
			# The description belongs to the station: it is only replaced when
			# the squad moves to another one.
			var station_changed := _active_index != index
			_active_index = index
			mark.set_mark("%d." % (index + 1), Color.WHITE, false)
			title.add_theme_color_override("font_color", Color.WHITE)
			status_lbl.add_theme_color_override("font_color", VietnamTheme.COL_CREAM)
			bar.visible = true
			bar.value = _percent_from_status(status)
			if active_task_label:
				active_task_label.text = title.text
			if station_changed and active_desc_label:
				active_desc_label.text = str(row.get("desc", ""))
			_update_progress()
		_:
			mark.set_mark("%d." % (index + 1), COL_PENDING, false)
			title.add_theme_color_override("font_color", COL_PENDING)
			status_lbl.add_theme_color_override("font_color", COL_PENDING)
			bar.visible = false
			bar.value = 0.0

	_refresh_header()


## The authoritative route-wide fraction is not always encoded in status text
## (e.g. "Доставка" or a stage countdown).
func set_station_progress(index: int, fraction: float) -> void:
	if not station_rows.has(index):
		return
	var pct := clampf(fraction, 0.0, 1.0) * 100.0
	var bar:ProgressBar=station_rows[index].bar
	if not is_equal_approx(bar.value,pct):bar.value=pct
	if _active_index == index:
		if progress_bar and not is_equal_approx(progress_bar.value,pct):progress_bar.value=pct
		if progress_label:
			var label_text:="%d%%" % roundi(pct)
			if progress_label.text!=label_text:progress_label.text=label_text
			var show:=pct>0. and pct<100.
			if progress_label.get_parent().visible!=show:progress_label.get_parent().visible=show


## The names of the modifiers are never shown: the player sees only what
## they do (night, fog, swamp), never how they are called.
func set_modifiers(_list: Array) -> void:
	if modifier_box == null:
		return
	for child in modifier_box.get_children():
		modifier_box.remove_child(child)
		child.queue_free()
	modifier_box.visible = false


## What the station of the squad asks for. It stays empty until the squad
## reached the station, then the task of the station becomes visible.
func set_active_desc(text: String) -> void:
	if active_desc_label:
		var clean := text.strip_edges()
		if active_desc_label.text!=clean:active_desc_label.text=clean
		var show:=not clean.is_empty()
		if active_desc_label.visible!=show:active_desc_label.visible=show


## Remaining seconds of the current task. Values of zero or less hide it.
func set_timer(seconds: float) -> void:
	if timer_label == null:
		return
	if seconds <= 0.0:
		if timer_label.visible:timer_label.visible=false
		return
	if not timer_label.visible:timer_label.visible=true
	var total:=ceili(seconds)
	var label_text:="%02d:%02d" % [total / 60,total % 60]
	if timer_label.text!=label_text:timer_label.text=label_text


## Shows a short line at the bottom centre, it fades out on its own.
func add_message(text: String) -> void:
	if message_box == null:
		return
	var clean := text.strip_edges()
	if clean.is_empty():
		return
	# Repeated patrol/mission notices should not stack a wall over the playfield.
	for entry in _messages:
		if is_instance_valid(entry.node) and entry.node.text==clean:
			entry.ttl=MESSAGE_LIFETIME
			return
	while _messages.size()>=3:
		var old:Dictionary=_messages.pop_front()
		if is_instance_valid(old.node):message_box.remove_child(old.node);old.node.queue_free()

	var lbl := _mk_label(clean, 13, VietnamTheme.COL_CREAM)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(250.0, 0.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	message_box.add_child(lbl)
	_messages.append({"node": lbl, "ttl": MESSAGE_LIFETIME})





## Removes every message at once.
func clear_messages() -> void:
	if message_box:
		for child in message_box.get_children():
			message_box.remove_child(child)
			child.queue_free()
	_messages.clear()


# ==============================================================================
# BUILDING
# ==============================================================================

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "MissionHUDRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_build_station_panel()
	_build_operation_header()
	_build_minimap()
	_build_message_box()
	_build_modifier_banner()
	get_viewport().size_changed.connect(_queue_operation_layout)
	station_panel.resized.connect(_queue_operation_layout)
	_operation_header.resized.connect(_queue_operation_layout)
	_queue_operation_layout()
	_teammate_layer = TeammateIndicatorsLayer.new()
	_teammate_layer.name = "TeammateIndicatorsLayer"
	_root.add_child(_teammate_layer)


func _build_minimap() -> void:
	var corner := VBoxContainer.new()
	corner.name = "MinimapCorner"
	_minimap_corner = corner
	corner.anchor_left = 1.0
	corner.anchor_right = 1.0
	corner.anchor_top = 1.0
	corner.anchor_bottom = 1.0
	corner.offset_left = -144.0
	corner.offset_right = -12.0
	corner.offset_top = -42.0
	corner.offset_bottom = -12.0
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.add_theme_constant_override("separation", 3)
	_root.add_child(corner)

	var open_btn := Button.new()
	open_btn.name = "MapToggleButton"
	open_btn.text = "TAB   ·   ПЛАНШЕТ"
	open_btn.custom_minimum_size = Vector2(132, 30)
	open_btn.focus_mode = Control.FOCUS_NONE
	open_btn.add_theme_font_size_override("font_size", 12)
	open_btn.add_theme_color_override("font_color", VietnamTheme.COL_CREAM)
	open_btn.add_theme_color_override("font_hover_color", VietnamTheme.COL_GOLD)
	open_btn.add_theme_color_override("font_outline_color",Color("#181d14"))
	open_btn.add_theme_constant_override("outline_size",3)
	open_btn.add_theme_stylebox_override("normal",VietnamTheme.flat_style(Color(.075,.105,.07,.74),Color(.82,.74,.5,.5),1,2,7,3))
	open_btn.add_theme_stylebox_override("hover",VietnamTheme.flat_style(Color(.17,.20,.12,.95),VietnamTheme.COL_GOLD,1,3,7,3))
	open_btn.pressed.connect(toggle_tactical_map)
	corner.add_child(open_btn)

	# HD2-style corner map: the operative remains visible, and the map
	# does not paint a full-screen black blocker over the game.
	var frame:=PanelContainer.new()
	_tactical_panel=frame
	frame.name="TacticalMapPanel"
	frame.mouse_filter=Control.MOUSE_FILTER_STOP
	frame.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color(.055,.075,.045,.94),Color("#a99b6d"),1,2,6,5))
	frame.hide()
	frame.z_index=80
	_root.add_child(frame)
	var content:=VBoxContainer.new()
	content.mouse_filter=Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation",4)
	frame.add_child(content)
	var top_bar := HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(top_bar)
	var title := _mk_label("КАРТА СЕКТОРА", 14, VietnamTheme.COL_CREAM)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "TAB  ×"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.add_theme_color_override("font_color", VietnamTheme.COL_CREAM)
	close_btn.add_theme_stylebox_override("normal", VietnamTheme.flat_style(Color(.10,.12,.08,.88),Color("#8d8260"),1,3,8,2))
	close_btn.pressed.connect(toggle_tactical_map)
	top_bar.add_child(close_btn)
	_support_map_label=_mk_label("",10,Color("#a8c397"))
	_support_map_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	_support_map_label.clip_text=true
	_support_map_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_support_map_label.hide()
	content.add_child(_support_map_label)
	tactical_map = MissionMinimap.new()
	minimap = tactical_map # Compatibility for ping and trophy consumers.
	_map_overview = SubViewport.new()
	# Disabled compatibility handle; the field chart never renders the game scene.
	_map_overview.size = Vector2i(2,2)
	_map_overview.disable_3d = true
	_map_overview.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_map_overview)
	frame.visibility_changed.connect(func():
		_stations_list.visible=frame.visible
		operation_label.visible=frame.visible
		difficulty_label.visible=frame.visible
		_queue_operation_layout()
		map_visibility_changed.emit(frame.visible)
	)
	tactical_map.show_labels = true
	tactical_map.custom_minimum_size=Vector2(300,300)
	tactical_map.mouse_filter=Control.MOUSE_FILTER_STOP
	tactical_map.gui_input.connect(_on_map_gui_input)
	content.add_child(tactical_map)
	var legend:=_mk_label("ЛКМ метка · ПКМ маршрут · TAB",10,Color("c3c6b5"))
	legend.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(legend)


func _on_map_gui_input(event:InputEvent)->void:
	if not is_instance_valid(_tactical_panel) or not _tactical_panel.visible:return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		var selected:=-1
		var main:=-1
		var distance:=15.
		for obj in tactical_map.objective_data:
			var main_id:=int(obj.get("main_index",-1))
			var side_id:=int(obj.get("side_index",-1))
			var done:=bool(obj.get("done",false))
			if bool(obj.get("failed",false)):continue
			if main_id<0 and (side_id<0 or not bool(obj.get("optional",false))):continue
			if done and (main_id>=0 or not bool(obj.get("resource_available",false))):continue
			var point:Vector2=Vector2(obj.pos)/tactical_map.map_size*tactical_map.size
			var d:float=point.distance_to(event.position)
			if d<distance:distance=d;selected=side_id;main=main_id
		var find_id:=""
		for tr in tactical_map.trophies:
			var id:=str(tr.get("find_id",""))
			if id.is_empty() or not tactical_map.finding_visible(tr):continue
			var point:Vector2=Vector2(tr.pos)/tactical_map.map_size*tactical_map.size
			var d:float=point.distance_to(event.position)
			if d<minf(distance,10.):
				distance=d;find_id=id;selected=-1;main=-1
		if not find_id.is_empty():
			set_tracked_find("" if find_id==tracked_find_id else find_id)
		elif main>=0:set_tracked_main(-1 if main==tracked_main_index else main)
		else:set_tracked_side(-1 if selected==tracked_side_index else selected)
		tactical_map.accept_event()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE]:
		var p:Vector2=event.position
		if Rect2(Vector2.ZERO,tactical_map.size).has_point(p):
			map_ping_requested.emit(p/tactical_map.size*tactical_map.map_size)
			tactical_map.accept_event()


func set_tracked_side(index:int)->void:
	tracked_main_index=-1
	tracked_find_id=""
	tracked_side_index=index
	if is_instance_valid(tactical_map):
		tactical_map.tracked_main_index=-1
		tactical_map.tracked_find_id=""
		tactical_map.tracked_side_index=index
		tactical_map.queue_redraw()
	if is_instance_valid(command_surface):command_surface.queue_redraw()

func set_tracked_find(id:String)->void:
	set_tracked_side(-1)
	tracked_find_id=id
	if is_instance_valid(tactical_map):
		tactical_map.tracked_find_id=id
		tactical_map.queue_redraw()
	if is_instance_valid(command_surface):command_surface.queue_redraw()

func set_tracked_main(index:int)->void:
	set_tracked_side(-1)
	tracked_main_index=index
	if is_instance_valid(tactical_map):
		tactical_map.tracked_main_index=index
		tactical_map.queue_redraw()
	if is_instance_valid(command_surface):command_surface.queue_redraw()

func tracked_main()->Dictionary:
	if tracked_main_index<0 or not is_instance_valid(tactical_map):return {}
	for obj in tactical_map.objective_data:
		if int(obj.get("main_index",-1))==tracked_main_index and not bool(obj.get("done",false)) and not bool(obj.get("failed",false)):return obj
	return {}

func tracked_find()->Dictionary:
	if tracked_find_id.is_empty() or not is_instance_valid(tactical_map):return {}
	for tr in tactical_map.trophies:
		if str(tr.get("find_id",""))!=tracked_find_id or not tactical_map.finding_visible(tr):continue
		var kind:=str(tr.get("type","dogtag"))
		var stock:=kind=="field_cache"
		var caption:=str({"dogtag":"Жетон","intel":"Разведпакет","blackbox":"Чёрный ящик","field_cache":"Припасы"}.get(kind,"Находка"))
		return {"pos":tr.pos,"codename":caption,"title":caption,"status":"ПОДОЙТИ С НЕПОЛНЫМ ЗАПАСОМ" if stock else "E · ПОДОБРАТЬ И ЭВАКУИРОВАТЬ","finding":true,"finding_stock":stock}
	return {}

func tracked_side()->Dictionary:
	if tracked_side_index<0 or not is_instance_valid(tactical_map):return {}
	for obj in tactical_map.objective_data:
		if int(obj.get("side_index",-1))==tracked_side_index and (not bool(obj.get("done",false)) or bool(obj.get("resource_available",false))):return obj
	return {}

func _queue_operation_layout()->void:
	if _map_layout_queued:return
	_map_layout_queued=true
	_layout_operation_chrome.call_deferred()

func _layout_operation_chrome()->void:
	if not is_inside_tree() or not is_instance_valid(get_viewport()):return
	_map_layout_queued=false
	if not is_instance_valid(_root) or not is_instance_valid(_operation_header):return
	var view:=get_viewport().get_visible_rect().size
	var header_h:=_operation_header.get_combined_minimum_size().y
	_operation_header.size=Vector2(208.,header_h)
	_operation_header.position=Vector2(view.x-220.,12.)
	station_panel.size=Vector2(208.,station_panel.get_combined_minimum_size().y)
	station_panel.position=Vector2(view.x-220.,_operation_header.position.y+header_h+5.)
	if is_instance_valid(message_box):message_box.size.x=minf(360.,view.x-296.)
	if not is_instance_valid(_tactical_panel) or not _tactical_panel.visible:return
	# At 4:3 the lower equipment strip extends further across the screen.
	# Raise the map rather than overlap a real gameplay action/control.
	var bottom_margin:=12.
	var objective_end:float=command_surface.objective_bottom() if is_instance_valid(command_surface) else station_panel.get_global_rect().end.y
	var room_below:=view.y-bottom_margin-objective_end-60.
	var edge:=floorf(clampf(minf(310.,minf(view.x*.35,room_below)),168.,310.))
	tactical_map.custom_minimum_size=Vector2.ONE*edge
	_tactical_panel.size=_tactical_panel.get_combined_minimum_size()
	_tactical_panel.position=Vector2(view.x-_tactical_panel.size.x-12.,view.y-_tactical_panel.size.y-bottom_margin)


func set_map_terrain(biome: String, water: Array, trenches: Array, obstacles: Array, patches: Array = [], l_pos: Vector2 = Vector2.ZERO, chunk_grid: Array = [], sector_tex: String = "", chart:Dictionary={}) -> void:
	if tactical_map != null and is_instance_valid(tactical_map):
		tactical_map.set_terrain(biome, water, trenches, obstacles, patches, l_pos, chunk_grid, sector_tex)
		tactical_map.set_field_chart(chart.get("height",null),chart.get("rivers",[]),chart.get("trails",[]),chart.get("massifs",[]))


func is_comms_jammed() -> bool:
	return _comms_jammed


func set_comms_jammed(jammed: bool) -> void:
	_comms_jammed = jammed
	if jammed:
		if _tactical_panel != null and is_instance_valid(_tactical_panel):
			_tactical_panel.visible = false
		if _minimap_corner != null and is_instance_valid(_minimap_corner):
			_minimap_corner.visible = false
	else:
		var map_open := _tactical_panel != null and is_instance_valid(_tactical_panel) and _tactical_panel.visible
		if _minimap_corner != null and is_instance_valid(_minimap_corner):
			_minimap_corner.visible = not map_open


func toggle_tactical_map() -> void:
	if _comms_jammed or _insertion_hud_alpha<.15:
		return
	if _tactical_panel != null and is_instance_valid(_tactical_panel):
		var show_big := not _tactical_panel.visible
		_tactical_panel.visible = show_big
		if _minimap_corner != null and is_instance_valid(_minimap_corner):
			_minimap_corner.visible = not show_big


func update_minimap(
		m_size: Vector2,
		p_pos: Array[Vector2],
		objs: Array[Dictionary],
		ex_pos: Vector2,
		ex_open: bool,
		e_pos: Array[Vector2], slots:Array[int]=[], viewer_slot:int=0) -> void:
	if tactical_map != null and is_instance_valid(tactical_map):
		tactical_map.set_data(m_size, p_pos, objs, ex_pos, ex_open, e_pos, slots, viewer_slot)
		if tracked_side_index>=0 and tracked_side().is_empty():set_tracked_side(-1)
		if tracked_main_index>=0 and (ex_open or tracked_main().is_empty()):set_tracked_main(-1)


func set_squad_preparation(active:Array)->void:
	if is_instance_valid(tactical_map):tactical_map.trophy_radar_radius=420. if "survey" in active else 300.
	if not is_instance_valid(_support_map_label):return
	var names:Array[String]=[]
	for id in active:names.append(str(SQUAD_PREPARATION.definition(str(id)).short))
	_support_map_label.text="ОТРЯД · "+" / ".join(names)
	_support_map_label.visible=not names.is_empty()
	_queue_operation_layout()

func set_trophies(list: Array) -> void:
	if tactical_map != null and is_instance_valid(tactical_map):
		tactical_map.trophies = list
		if not tracked_find_id.is_empty() and tracked_find().is_empty():set_tracked_find("")
		tactical_map.queue_redraw()


func set_pings(list: Array) -> void:
	if tactical_map != null and is_instance_valid(tactical_map):
		tactical_map.pings = list
		tactical_map.queue_redraw()


func set_reinforcements(left:int,max_val:int,regen_seconds:float=0.)->void:
	if reinforcements_label == null:
		return
	var text:="РЕЗЕРВ  %d/%d"%[maxi(0,left),maxi(0,max_val)] if max_val>0 else "РЕЗЕРВ  —"
	if left<=0 and max_val>0 and regen_seconds>0.:
		var wait:=ceili(regen_seconds)
		text+="  +1 %d:%02d"%[wait/60,wait%60]
	if reinforcements_label.visible and reinforcements_label.text==text:return
	reinforcements_label.visible=true
	reinforcements_label.text=text
	reinforcements_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.35, 0.30) if left <= 3 else VietnamTheme.COL_CREAM
	)


func update_teammate_indicators(teammates: Array[Dictionary], camera_rect: Rect2, viewport_size: Vector2) -> void:
	active_teammate_indicators.clear()
	var center := camera_rect.get_center()
	var margin := 36.0
	var half_w := maxf(40.0, viewport_size.x * 0.5 - margin)
	var half_h := maxf(40.0, viewport_size.y * 0.5 - margin)
	var screen_center := viewport_size * 0.5
	for tm in teammates:
		var wpos: Vector2 = tm.get("pos", Vector2.ZERO)
		if camera_rect.has_point(wpos):
			continue
		var dir := wpos - center
		if dir.length_squared() < 0.001:
			continue
		var sx := half_w / maxf(absf(dir.x), 0.001)
		var sy := half_h / maxf(absf(dir.y), 0.001)
		var t := minf(sx, sy)
		var screen_pos := screen_center + dir * t
		screen_pos.x = clampf(screen_pos.x, margin, maxf(margin, viewport_size.x - margin))
		screen_pos.y = clampf(screen_pos.y, margin, maxf(margin, viewport_size.y - margin))
		active_teammate_indicators.append({
			"screen_pos": screen_pos,
			"angle": dir.angle(),
			"color": tm.get("color", Color(0.3, 0.85, 1.0)),
			"name": str(tm.get("name", "")),
		})
	if _teammate_layer != null and is_instance_valid(_teammate_layer):
		var had_any: bool = not _teammate_layer.indicators.is_empty()
		var has_any: bool = not active_teammate_indicators.is_empty()
		if had_any or has_any:
			_teammate_layer.indicators = active_teammate_indicators.duplicate()
			_teammate_layer.queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB or event.keycode == KEY_M:
			get_viewport().set_input_as_handled()
			toggle_tactical_map()






func _build_station_panel() -> void:
	station_panel = PanelContainer.new()
	station_panel.name = "StationPanel"
	station_panel.custom_minimum_size=Vector2(208.,0.)
	station_panel.position=Vector2(12.,80.)

	station_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	station_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	_root.add_child(station_panel)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 3)
	station_panel.add_child(vb)

	station_count_label = _mk_label("ЦЕЛЬ  ·  0/0", 10, VietnamTheme.COL_CREAM)
	station_count_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(station_count_label)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.color = Color(.82,.76,.55,.28)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(sep)

	_stations_list = VBoxContainer.new()
	_stations_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stations_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stations_list.add_theme_constant_override("separation", 2)
	vb.add_child(_stations_list);_stations_list.hide()

	# Kept hidden for API/test compatibility; avoids duplicating the active row.
	active_task_label = _mk_label("-", 15, Color.WHITE)
	active_task_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(active_task_label)

	active_desc_label = _mk_label("", 11, VietnamTheme.COL_CREAM)
	active_desc_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	active_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	active_desc_label.visible = true
	vb.add_child(active_desc_label)

	var progress_row := HBoxContainer.new()
	progress_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_row.add_theme_constant_override("separation", 6)
	progress_row.visible = false
	vb.add_child(progress_row)

	progress_bar = ProgressBar.new()
	progress_bar.custom_minimum_size = Vector2(0.0, 3.0)
	progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress_bar.show_percentage = false
	progress_bar.value = 0.0
	progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_bar.add_theme_stylebox_override("background", VietnamTheme.flat_style(
			Color(0.09, 0.11, 0.07, 0.85), Color(0, 0, 0, 0), 0, 2, 0, 0))
	progress_bar.add_theme_stylebox_override("fill", VietnamTheme.flat_style(
			Color.WHITE, Color(0, 0, 0, 0), 0, 2, 0, 0))
	progress_row.add_child(progress_bar)

	progress_label = _mk_label("0%", 10, VietnamTheme.COL_CREAM)
	progress_label.custom_minimum_size = Vector2(34.0, 0.0)
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	progress_row.add_child(progress_label)

	modifier_box = HFlowContainer.new()
	modifier_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modifier_box.add_theme_constant_override("h_separation", 4)
	modifier_box.add_theme_constant_override("v_separation", 4)
	modifier_box.visible = false
	vb.add_child(modifier_box)


func _build_operation_header() -> void:
	_operation_header=VBoxContainer.new()
	var box:=_operation_header
	box.name="OperationHeader"
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation",1)
	_root.add_child(box)
	operation_label=_mk_label("ОПЕРАЦИЯ",12,VietnamTheme.COL_CREAM)
	operation_label.hide()
	operation_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	operation_label.clip_text=true
	box.add_child(operation_label)
	difficulty_label=_mk_label("СЛОЖНОСТЬ: -",10,Color("c3c6b5"))
	difficulty_label.hide()
	difficulty_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(difficulty_label)
	var time_row:=HBoxContainer.new()
	time_row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	time_row.add_theme_constant_override("separation",8)
	box.add_child(time_row)
	timer_label=_mk_label("00:00",15,VietnamTheme.COL_CREAM)
	timer_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	timer_label.visible=false
	time_row.add_child(timer_label)
	reinforcements_label=_mk_label("РЕЗЕРВ  20/20",10,VietnamTheme.COL_CREAM)
	reinforcements_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	reinforcements_label.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	reinforcements_label.visible=false
	time_row.add_child(reinforcements_label)
	for label in [operation_label,difficulty_label,timer_label,reinforcements_label]:
		label.add_theme_color_override("font_outline_color",Color("#151b12"))
		label.add_theme_constant_override("outline_size",3)


func _build_message_box() -> void:
	message_box=VBoxContainer.new()
	message_box.name="MessageBox"
	message_box.position=Vector2(12.,12.)
	message_box.size=Vector2(360.,0.)
	message_box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	message_box.add_theme_constant_override("separation",4)
	_root.add_child(message_box)


func _build_modifier_banner() -> void:
	_modifier_banner = PanelContainer.new()
	_modifier_banner.name = "ModifierBanner"
	_modifier_banner.anchor_left = 0.5
	_modifier_banner.anchor_right = 0.5
	_modifier_banner.anchor_top = 0.0
	_modifier_banner.anchor_bottom = 0.0
	_modifier_banner.offset_left = -154.0
	_modifier_banner.offset_right = 154.0
	_modifier_banner.offset_top = 125.0
	_modifier_banner.offset_bottom = 175.0
	_modifier_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modifier_banner.visible = false
	_modifier_banner.add_theme_stylebox_override("panel", VietnamTheme.flat_style(
			Color(0.08, 0.10, 0.06, 0.90), Color.WHITE, 2, 4, 12, 8))
	_modifier_banner_vbox = VBoxContainer.new()
	_modifier_banner_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modifier_banner_vbox.add_theme_constant_override("separation", 3)
	_modifier_banner.add_child(_modifier_banner_vbox)
	_root.add_child(_modifier_banner)


## Displays a 3-second top-center banner when hidden station modifiers are revealed.
func show_modifier_banner(mods: Array) -> void:
	if _modifier_banner == null or _modifier_banner_vbox == null or mods.is_empty():
		return
	for child in _modifier_banner_vbox.get_children():
		_modifier_banner_vbox.remove_child(child)
		child.queue_free()
	for m in mods:
		var badge := str(m.get("badge", "МОД"))
		var title := str(m.get("title", "")).to_upper()
		var desc := str(m.get("desc", ""))
		var title_lbl := _mk_label("[%s]  %s" % [badge, title], 14, Color.WHITE)
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_modifier_banner_vbox.add_child(title_lbl)
		if not desc.is_empty():
			var desc_lbl := _mk_label(desc, 11, VietnamTheme.COL_CREAM)
			desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_modifier_banner_vbox.add_child(desc_lbl)
	_modifier_banner.visible = true
	_modifier_banner.modulate = Color.WHITE
	_modifier_banner_ttl = 3.0


func _make_station_row(index: int, title: String, desc: String) -> Dictionary:
	var row := VBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 1)

	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 6)
	row.add_child(line)

	var mark := StationMark.new()
	mark.custom_minimum_size = Vector2(22.0, 16.0)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.set_mark("%d." % (index + 1), COL_PENDING, false)
	line.add_child(mark)

	var title_lbl := _mk_label(title, 12, COL_PENDING)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.clip_text = true
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(title_lbl)

	var status_lbl := _mk_label("", 10, COL_PENDING)
	status_lbl.custom_minimum_size = Vector2(56.0, 0.0)
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(status_lbl)

	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0.0, 3.0)
	bar.show_percentage = false
	bar.value = 0.0
	bar.visible = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", VietnamTheme.flat_style(
			Color(0.09, 0.11, 0.07, 0.72), Color(0, 0, 0, 0), 0, 2, 0, 0))
	bar.add_theme_stylebox_override("fill", VietnamTheme.flat_style(
			Color.WHITE, Color(0, 0, 0, 0), 0, 2, 0, 0))
	row.add_child(bar)

	return {"root": row, "mark": mark, "title": title_lbl, "status": status_lbl,
			"bar": bar, "desc": desc}


func _mk_label(text: String, size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	VietnamTheme.apply_label(lbl, color == Color.WHITE)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color",Color("#181d14"))
	lbl.add_theme_constant_override("outline_size",3)
	return lbl


# ==============================================================================
# HELPERS
# ==============================================================================

func _refresh_header() -> void:
	if station_count_label == null:
		return
	if _total <= 0:
		station_count_label.text = "ЗАДАНИЯ"
		return
	var completed := 0
	for row in station_rows.values():
		if row.get("done", false):
			completed += 1
	station_count_label.text = "ЦЕЛЬ  ·  %d/%d" % [completed, _total]


func _update_progress() -> void:
	var pct := 0
	if _active_index >= 0 and station_rows.has(_active_index):
		var row: Dictionary = station_rows[_active_index]
		var status_lbl: Label = row["status"]
		pct = _percent_from_status(status_lbl.text)
	if progress_bar:
		progress_bar.value = pct
	if progress_label:
		progress_label.text = "%d%%" % pct


## Reads the progress out of a short status string: "2/5", "80%", "ПОМЕХИ 34%" or "".
func _percent_from_status(status: String) -> int:
	var s := status.strip_edges()
	if s.is_empty():
		return 0
	var parts := s.split(" ", false)
	for i in range(parts.size() - 1, -1, -1):
		var tok := parts[i].strip_edges()
		if tok.contains("%"):
			var head := tok.split("%")[0].strip_edges()
			if head.is_valid_int():
				return clampi(head.to_int(), 0, 100)
		if tok.contains("/"):
			var frac := tok.split("/")
			if frac.size() == 2:
				var cur := frac[0].strip_edges()
				var total := frac[1].strip_edges()
				if cur.is_valid_int() and total.is_valid_int() and total.to_int() > 0:
					var value := int(round(float(cur.to_int()) * 100.0 / float(total.to_int())))
					return clampi(value, 0, 100)
	return 0


class StratagemArrowIcon extends Control:
	const STATE_PENDING: int = 0
	const STATE_MATCHED: int = 1
	const STATE_DIMMED: int = 2

	var direction: String = "up"
	var state: int = STATE_PENDING

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(16.0, 16.0)

	func setup(dir: String, arrow_state: int) -> void:
		direction = dir
		state = arrow_state
		queue_redraw()

	func _draw() -> void:
		var bg_col := Color(0.14, 0.17, 0.11, 0.92)
		var border_col := Color(0.55, 0.56, 0.48, 0.72)
		var fill_col := Color(0.95, 0.96, 0.90, 1.0)
		var outline_col := Color(0.05, 0.06, 0.04, 0.95)
		if state == STATE_MATCHED:
			bg_col = Color(0.32, 0.25, 0.06, 0.96)
			border_col = Color(1.0, 0.88, 0.22, 1.0)
			fill_col = Color(1.0, 0.88, 0.22, 1.0)
		elif state == STATE_DIMMED:
			bg_col = Color(0.10, 0.11, 0.09, 0.58)
			border_col = Color(0.32, 0.34, 0.30, 0.48)
			fill_col = Color(0.42, 0.44, 0.40, 0.65)
			outline_col = Color(0.05, 0.06, 0.04, 0.45)

		var rect := Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0))
		draw_rect(rect, bg_col, true)
		draw_rect(rect, border_col, false, 1.5)

		var center := size * 0.5
		var angle := -PI * 0.5
		match direction:
			StratagemData.DIR_DOWN:
				angle = PI * 0.5
			StratagemData.DIR_LEFT:
				angle = PI
			StratagemData.DIR_RIGHT:
				angle = 0.0
			_:
				angle = -PI * 0.5

		# Bold arrow pointing right in local space, rotated to target direction
		var raw_pts: Array[Vector2] = [
			Vector2(6.5, 0.0),
			Vector2(0.0, -6.0),
			Vector2(0.0, -2.5),
			Vector2(-6.0, -2.5),
			Vector2(-6.0, 2.5),
			Vector2(0.0, 2.5),
			Vector2(0.0, 6.0)
		]
		var pts := PackedVector2Array()
		for p in raw_pts:
			pts.append(center + p.rotated(angle)*.78)
		draw_colored_polygon(pts, fill_col)
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, outline_col, 1.0, true)


func update_stratagem_ui(controller: StratagemController, world: Node = null) -> void:
	if is_instance_valid(command_surface):
		command_surface.update_radio_state(controller)
		return
	if controller == null or not is_instance_valid(controller):
		_last_stratagem_ui_key = ""
		if _stratagem_panel != null:
			_stratagem_panel.visible = false
		return
	var ui_key := "collapsed"
	var cached_rows: Array[Dictionary] = []
	if controller.armed_stratagem_id != "":
		ui_key = "armed:%s" % controller.armed_stratagem_id
	elif controller.menu_open:
		ui_key = "menu:%s" % StratagemData.format_combo(controller.input_buffer)
		for id in controller.slots:
			var def := StratagemData.get_stratagem(id)
			var avail := controller.is_stratagem_available(id, world)
			var ok := bool(avail.get("ok", false))
			var combo: Array = def.get("combo", [])
			var matches_prefix := ok and StratagemController._is_prefix(controller.input_buffer, combo)
			var status := "" if ok else str(avail.get("reason", ""))
			ui_key += "|%s:%d:%d:%s" % [id, 1 if ok else 0, 1 if matches_prefix else 0, status]
			cached_rows.append({
				"id": id,
				"name": _radio_short_name(id,str(def.get("name", id))),
				"combo": combo,
				"ok": ok,
				"matches": matches_prefix,
				"reason": status
			})
	if _stratagem_panel != null and _stratagem_panel.visible and ui_key == _last_stratagem_ui_key:
		return
	_last_stratagem_ui_key = ui_key
	if _stratagem_panel == null:
		_stratagem_panel = PanelContainer.new()
		_stratagem_panel.name = "StratagemPanel"
		_stratagem_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stratagem_panel.custom_minimum_size = Vector2.ZERO
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("152018ed")
		sb.border_color = Color("56634b")
		sb.set_border_width_all(1)
		sb.set_content_margin_all(5)
		sb.set_corner_radius_all(3)
		_stratagem_panel.add_theme_stylebox_override("panel", sb)
		_stratagem_list = VBoxContainer.new()
		_stratagem_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stratagem_list.add_theme_constant_override("separation", 2)
		_stratagem_panel.add_child(_stratagem_list)
		_root.add_child(_stratagem_panel)
		_stratagem_panel.resized.connect(_layout_stratagem_panel)
		get_viewport().size_changed.connect(_layout_stratagem_panel)
		var combat_hud := get_parent().get_node_or_null("HUD") as InGameHUD
		if is_instance_valid(combat_hud) and is_instance_valid(combat_hud.tactical_status_panel):
			combat_hud.tactical_status_panel.item_rect_changed.connect(_layout_stratagem_panel)
	_stratagem_panel.visible = true
	_stratagem_panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new() if ui_key=="collapsed" else VietnamTheme.flat_style(Color(.06,.08,.055,.76),Color.TRANSPARENT,0,3,5,4))
	for child in _stratagem_list.get_children():
		_stratagem_list.remove_child(child)
		child.queue_free()
	if ui_key == "collapsed":
		_stratagem_panel.custom_minimum_size = Vector2(112,0)
		var hint := HBoxContainer.new()
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hint.add_theme_constant_override("separation",6)
		hint.add_child(_mk_label("CTRL",11,Color("dfc37f")))
		hint.add_child(_mk_label("СТРАТАГЕМЫ",10,Color("c3c6b5")))
		_stratagem_list.add_child(hint)
	elif controller.armed_stratagem_id != "":
		_stratagem_panel.custom_minimum_size = Vector2(244,0)
		var sid := controller.armed_stratagem_id
		var armed_def := StratagemData.get_stratagem(sid)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 5)
		row.add_child(_stratagem_pictogram(sid, 28.0))
		var text_box := VBoxContainer.new()
		text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_box.add_theme_constant_override("separation", 2)
		var title := _mk_label(str(armed_def.get("name", sid)), 12, StratagemData.category_color(sid))
		title.clip_text = true
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		text_box.add_child(title)
		text_box.add_child(_mk_label("ЛКМ держать/отпустить · ПКМ отмена", 10, VietnamTheme.COL_CREAM))
		row.add_child(text_box)
		_stratagem_list.add_child(row)
	else:
		_stratagem_panel.custom_minimum_size = Vector2(248,0)
		var header := HBoxContainer.new()
		header.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var title := _mk_label("РАДИО / СТРАТАГЕМЫ", 11, VietnamTheme.COL_CREAM)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(title)
		header.add_child(_mk_label("CTRL", 10, Color("dfc37f")))
		_stratagem_list.add_child(header)
		var divider := ColorRect.new()
		divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
		divider.custom_minimum_size = Vector2(0, 1)
		divider.color = Color("56634b")
		_stratagem_list.add_child(divider)
		var buf_len := controller.input_buffer.size()
		for entry in cached_rows:
			var sid := str(entry["id"])
			var matches_prefix := bool(entry["matches"])
			var category_col := StratagemData.category_color(sid)
			var row := HBoxContainer.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_theme_constant_override("separation", 4)
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var accent := ColorRect.new()
			accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
			accent.custom_minimum_size = Vector2(2, 0)
			accent.color = category_col if matches_prefix else category_col.darkened(.45)
			row.add_child(accent)
			var pictogram := _stratagem_pictogram(sid, 20.0)
			if not matches_prefix: pictogram.modulate = Color(.60, .60, .60)
			row.add_child(pictogram)
			var name_lbl := _mk_label(str(entry["name"]), 11, Color("f0eedb") if matches_prefix else COL_DIM)
			name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			name_lbl.clip_text = true
			name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			name_lbl.custom_minimum_size.x = 112.0
			row.add_child(name_lbl)
			if not bool(entry["ok"]):
				var reason_lbl := _mk_label(str(entry["reason"]), 10, COL_DIM)
				reason_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				row.add_child(reason_lbl)
			else:
				var arrows_box := HBoxContainer.new()
				arrows_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
				arrows_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				arrows_box.add_theme_constant_override("separation", 1)
				var combo: Array = entry["combo"]
				for i in range(combo.size()):
					var arrow := StratagemArrowIcon.new()
					var state := StratagemArrowIcon.STATE_DIMMED
					if matches_prefix:
						state = StratagemArrowIcon.STATE_MATCHED if i < buf_len else StratagemArrowIcon.STATE_PENDING
					arrow.setup(str(combo[i]), state)
					arrows_box.add_child(arrow)
				row.add_child(arrows_box)
			_stratagem_list.add_child(row)
	_resize_stratagem_panel.call_deferred()


# Compact names only in the radio list; the selected card retains full text.
func _radio_short_name(id:String,full:String)->String:
	const SHORT={"reinforce":"Подкрепление", "resupply":"Снабжение", "turret_m60":"Турель M60", "turret_m2":"Тяжёлая турель M2", "turret_flamer":"Огненная турель", "turret_mortar":"Миномётная турель", "turret_rocket":"Ракетная турель", "barricade_sandbags":"Баррикада", "b52":"Бомбардировка B-52", "artillery_105":"Артобстрел", "flare":"Осветительная ракета", "bird_dog":"Разведчик Bird Dog", "flamethrower_m2a1":"Огнемёт M2A1"}
	return str(SHORT.get(id,full))


func _stratagem_pictogram(id: String, edge: float) -> TextureRect:
	var pic := TextureRect.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture = StratagemData.load_icon(id)
	pic.custom_minimum_size = Vector2.ONE * edge
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return pic


func _resize_stratagem_panel() -> void:
	if not is_instance_valid(_stratagem_panel): return
	_stratagem_panel.size = _stratagem_panel.get_combined_minimum_size()
	_layout_stratagem_panel()


func _layout_stratagem_panel() -> void:
	if not is_instance_valid(_stratagem_panel) or not _stratagem_panel.visible: return
	var viewport_h := get_viewport().get_visible_rect().size.y
	var panel_h := _stratagem_panel.size.y
	# Dock just above the actual status card, not on its ammo/stamina text.
	# This leaves the compact list lower than the prior oversized list.
	var bottom := viewport_h - 66.0
	var combat_hud := get_parent().get_node_or_null("HUD") as InGameHUD
	if is_instance_valid(combat_hud) and is_instance_valid(combat_hud.tactical_status_panel) and combat_hud.tactical_status_panel.visible:
		bottom = minf(bottom, combat_hud.tactical_status_panel.get_global_rect().position.y - 5.0)
	var panel_y := maxf(PANEL_TOP, bottom - panel_h)
	_stratagem_panel.position = Vector2(PANEL_LEFT, panel_y)


func _process(delta: float) -> void:
	if _modifier_banner_ttl > 0.0:
		_modifier_banner_ttl -= delta
		if _modifier_banner != null:
			if _modifier_banner_ttl <= 0.0:
				_modifier_banner.visible = false
				_modifier_banner_ttl = 0.0
			elif _modifier_banner_ttl < 0.5:
				_modifier_banner.modulate = Color(1.0, 1.0, 1.0, clampf(_modifier_banner_ttl / 0.5, 0.0, 1.0))
	if _messages.is_empty():
		return
	var alive: Array = []
	for entry in _messages:
		entry["ttl"] = float(entry["ttl"]) - delta
		if float(entry["ttl"]) > 0.0:
			alive.append(entry)
			continue
		var node: Node = entry["node"]
		if is_instance_valid(node):
			if message_box and node.get_parent() == message_box:
				message_box.remove_child(node)
			node.queue_free()
	_messages = alive
