extends Node2D
## Two lens highlights plus two light patches projected onto the road's
## isometric ground plane. Their distinct lamp anchors belong to the body;
## the road pools do not hover at the raised headlight altitude.
const BEAM:=preload("res://assets/effects/jeep_headlamp_soft.png")
const AIR_SOFT:=preload("res://assets/effects/jeep_light_descent.png")
var lamp:PointLight2D # left, retained as the first lamp for read-only inspection
var lamps:Array[PointLight2D]=[]
var lights_on:=false
var _corners:=[Vector2.ZERO,Vector2.ZERO]
var _hull_angle:=0.
var _light_target:=0.
var _ground_anchors:=[Vector2.ZERO,Vector2.ZERO]
var _ray_targets:=[Vector2.ZERO,Vector2.ZERO]
var _scatter:=Node2D.new()
var _scatter_width:=0.

func lens_visible(_index:int)->bool:
	return sin(_hull_angle)>.09

func _ready()->void:
	z_index=2
	# Very soft airborne scattering goes behind the painted hull. It is
	# not another light source and does not change any shadows.
	_scatter.name="LensToRoad";_scatter.z_index=-1
	var mat:=CanvasItemMaterial.new();mat.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD;mat.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_scatter.material=mat;_scatter.draw.connect(_draw_scattering);add_child(_scatter)
	for label in ["RoadBeamLeft","RoadBeamRight"]:
		var light:=PointLight2D.new();light.name=label
		light.texture=BEAM;light.texture_scale=.78
		light.offset=Vector2(124.8,0.)
		light.color=Color("#fff0be")
		# Keep the diffuse road patches beneath the raised vehicle drawing.
		# The common scene lighting and other emitters remain unchanged.
		light.range_z_min=-100;light.range_z_max=1
		light.shadow_enabled=false
		light.energy=0.;light.enabled=false
		add_child(light);light.add_to_group(GameGroundShadow.CHEST_LIGHTS)
		lamps.append(light)
	lamp=lamps[0]

func update_pose(forward:Vector2,angle:float,on:bool,dt:float,body_shift:Vector2,body_tilt:float,body_stretch:Vector2)->void:
	if lamps.size()!=2:return
	lights_on=on;_hull_angle=angle
	var atmo:=get_tree().get_first_node_in_group("mission_atmosphere")
	var darkness:=clampf(float(atmo.get("darkness")),0.,1.) if is_instance_valid(atmo) else .0
	_light_target=(.15+.56*darkness) if on else 0.
	for i in 2:
		var p:=Vector2(53.,-16. if i==0 else 16.).rotated(angle)
		# Map the same drawn nose/lens points through the actual sprung-body
		# transform. The tire/ground and beam direction remain independent.
		var projected_corner:=p*Vector2(1.,.5)
		var lens:=projected_corner+Vector2(0.,-.866*33.)
		_corners[i]=(lens*body_stretch).rotated(body_tilt)+body_shift
		var light:=lamps[i]
		# Transform the whole light footprint in ground coordinates, rather
		# than rotating an elevated screen-space image. This naturally
		# shortens both distance and width when looking along the depth axis.
		var along:=forward*Vector2(1.,.5)
		var across:=Vector2(-forward.y,forward.x)*Vector2(1.,.5)
		# The two pools start at the foot of the projected, descending
		# ray, rather than beneath the chassis. The soft visible path
		# meets the paint of the actual lens at its original height.
		var ground:=projected_corner+along*24.+Vector2(body_shift.x,0.)
		_ground_anchors[i]=ground
		# The visible light gradually widens along the descending ray.
		# Its far end lies in the same diffuse ground footprint; no
		# angular corner or skinny connecting segment is drawn.
		_ray_targets[i]=projected_corner+along*142.+Vector2(body_shift.x,0.)
		_scatter_width=55.*across.length()
		light.transform=Transform2D(along,across,ground)
		light.energy=lerpf(light.energy,_light_target,1.-exp(-dt*12.))
		if absf(light.energy-_light_target)<.025:light.energy=_light_target
		light.enabled=on or light.energy>.025
	queue_redraw();_scatter.queue_redraw()

func _draw_scattering()->void:
	if lamps.size()!=2:return
	for i in 2:
		var light:=lamps[i]
		if not light.enabled:continue
		var start:Vector2=_corners[i];var target:Vector2=_ray_targets[i]
		var offset:=target-start
		if offset.length()<1.:continue
		# End a few logical pixels into the faint road halo, providing
		# a continuous tapered path rather than two disconnected shapes.
		var len:=offset.length()+4.
		var col:=Color(1.,.94,.76,clampf(light.energy*.28,0.,.24))
		_scatter.draw_set_transform(start,offset.angle())
		_scatter.draw_texture_rect(AIR_SOFT,Rect2(Vector2(0.,-_scatter_width*.5),Vector2(len,_scatter_width)),false,col)
	_scatter.draw_set_transform(Vector2.ZERO)

func _draw()->void:
	if not lights_on or lamps.size()!=2:return
	var face:=sin(_hull_angle)
	for i in 2:
		# In strict horizontal side view the front plane is edge-on:
		# never paint a visible glowing lens on the vehicle side.
		if not lens_visible(i):continue
		var weight:=clampf(face*1.6,.24,1.)
		var p:Vector2=_corners[i]
		# Only the exposed beginning of the ray belongs above the nose
		# panel. The long feathered path is still behind the body. The
		# little overlap joins the painted lens to the visible portion,
		# without putting a broad beam on top of the vehicle.
		var direction:Vector2=_ray_targets[i]-p
		var strength:=clampf(lamps[i].energy*.89,0.,.61)
		if direction.length()>1. and strength>.01:
			draw_set_transform(p,direction.angle())
			draw_texture_rect(AIR_SOFT,Rect2(Vector2(0.,-4.8),Vector2(25.,9.6)),false,Color(lamps[i].color.r,lamps[i].color.g,lamps[i].color.b,strength))
			draw_set_transform(Vector2.ZERO)
		draw_circle(p,5.1,Color(1.,.91,.54,.11*weight),true,-1.,true)
		draw_circle(p,3.8,Color(1.,.96,.79,.42*weight),true,-1.,true)
		draw_circle(p,2.4,Color(1.,.96,.78,weight),true,-1.,true)
