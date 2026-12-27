extends Node2D
## Verify the current finite projected art, rather than the deliberately
## removed native infinite floor wedge. Real game props and rendered pixels.
var failures:=0
func check(ok:bool,msg:String)->void:
 print("LOCAL_SHADOW ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func cast_in(root:Node,tag:String)->Polygon2D:
 for n in get_tree().get_nodes_in_group(GameGroundShadow.GROUP):
  if not n is Polygon2D or not root.is_ancestor_of(n) or not n.has_meta("source_art"):continue
  var art:Sprite2D=n.get_meta("source_art")
  if tag in str(art.name).to_lower() or tag in art.texture.resource_path.to_lower():return n
 return null
func frame()->void:
 await get_tree().process_frame
 await RenderingServer.frame_post_draw
func darker(clear:Image,shadowed:Image)->int:
 var count:=0
 for y in range(0,clear.get_height(),2):
  for x in range(0,clear.get_width(),2):
   var a:=clear.get_pixel(x,y);var b:=shadowed.get_pixel(x,y)
   if a.r-b.r>.018 and a.g-b.g>.018:count+=1
 return count
func test_prop(owner:Node,cast:Polygon2D,actor:PlayerEntity,label:String)->bool:
 if not cast:return false
 actor.set_physics_process(false);actor.visual_root.set_process(false)
 if actor.airlift_active:actor.finish_airlift()
 var torch:ChestFlashlight=actor.get_node("ChestFlashlight")
 torch.set_process(false)
 var ground:Vector2=cast.get_parent().to_global(cast.get_meta("shadow_ground_anchor"))
 var cam:=get_viewport().get_camera_2d()
 if cam:cam.enabled=false
 var view:=Camera2D.new();view.position=ground+Vector2(12,-10);view.zoom=Vector2.ONE*2.35;add_child(view);view.make_current();view.force_update_scroll()
 actor.global_position=ground+Vector2(-95,12);actor.current_aim_direction=Vector2.RIGHT;actor.facing_direction=Vector2.RIGHT;actor.reset_physics_interpolation()
 view.reset_physics_interpolation();view.reset_smoothing();view.force_update_scroll()
 await get_tree().process_frame
 if owner is MissionStripRoom:owner._process(.016)
 torch._process(.5)
 for lamp in get_tree().get_nodes_in_group(GameGroundShadow.ART_LIGHTS):lamp.enabled=false
 GameGroundShadow.force_sync_masks=true;GameGroundShadow._light_frame=-1;GameGroundShadow._update_static_art(cast)
 var local:=cast.get_meta("local_art_cast") as Polygon2D if cast.has_meta("local_art_cast") else null
 var mask:=local.get_node_or_null("HeightAlphaProjection") as Sprite2D if is_instance_valid(local) else null
 print("BEAM_DEBUG ",label," ground=",ground," actor=",actor.global_position," cam=",view.get_screen_center_position()," light=",torch.lamp.enabled," energy=",torch.lamp.energy," art_visible=",cast.get_meta("source_art").is_visible_in_tree()," sample=",GameGroundShadow.sample_art_light(get_tree(),ground))
 var structural:=torch.lamp.enabled and not torch.lamp.shadow_enabled and is_instance_valid(mask) and mask.is_visible_in_tree() and mask.has_meta("height_data")
 var pixels:=0
 if structural and DisplayServer.get_name()!="headless":
  # Identical beam, source and camera. Toggle only the actual finite shadow.
  mask.hide();await frame();var clear:=get_viewport().get_texture().get_image()
  mask.show();await frame();var shadowed:=get_viewport().get_texture().get_image()
  pixels=darker(clear,shadowed)
  if "--capture" in OS.get_cmdline_user_args():shadowed.save_png("/tmp/lotus-fixes/beam-"+label+".png")
 elif structural:print("HEADLESS: finite mask geometry only; pixel comparison requires a display")
 var sky:=cast.transform
 actor.current_aim_direction=Vector2.LEFT;torch._process(.5)
 GameGroundShadow._light_frame=-1;GameGroundShadow._update_static_art(cast)
 var only_lit:=is_instance_valid(local) and not local.visible and cast.transform.is_equal_approx(sky)
 print("LOCAL_SHADOW_PIXELS ",label," darkened=",pixels," structural=",structural," off=",only_lit)
 view.queue_free();await get_tree().process_frame
 return structural and only_lit and (DisplayServer.get_name()=="headless" or pixels>0)
func run()->void:
 var lobby:=load("res://world/lobby_world.tscn").instantiate() as LobbyWorld
 add_child(lobby);await get_tree().process_frame;lobby.set_process(false);lobby.set_physics_process(false)
 var camp:=lobby.current_room as LobbyVietnamRoom;camp.set_process(false);camp.set_lobby_day_elapsed(450.,true)
 for layer in lobby.get_children():
  if layer is CanvasLayer:layer.hide()
 var p:=lobby._get_local_player()
 var tent:=cast_in(camp,"prop_tent_supply")
 check(await test_prop(camp,tent,p,"pavilion"),"Blue Oyster pavilion finite shadow only in beam")
 lobby.queue_free();await get_tree().process_frame
 var mission:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 mission.mission_seed=777;add_child(mission);await get_tree().process_frame;mission.set_process(false);mission.set_physics_process(false);mission._end_intro()
 var room:=mission.current_room as MissionStripRoom;room.set_day_night(450.,true);room.set_process(false)
 if mission._hud:mission._hud.hide()
 if mission.hud:mission.hud.hide()
 var bush:=cast_in(room,"bush")
 check(await test_prop(room,bush,mission.players[0],"bush"),"actual bush finite silhouette only inside beam")
 GameGroundShadow.force_sync_masks=false
 print("LOCAL_SHADOW_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
