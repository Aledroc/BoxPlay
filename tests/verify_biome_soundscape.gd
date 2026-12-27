extends Node2D
var errors:Array[String]=[]
func check(yes:bool,msg:String)->void:
 if not yes:errors.append(msg)
func actual_mix(sc:AmbientSoundscape)->Array[float]:
 var out:Array[float]=[]
 for key in AmbientSoundscape.SOURCES:
  var layer:AudioStreamPlayer=sc._layers[key]
  var gain := db_to_linear(layer.volume_db)
  var bus := layer.bus
  while bus != &"Master":
   var idx := AudioServer.get_bus_index(bus)
   assert(idx > 0)
   gain *= 0. if AudioServer.is_bus_mute(idx) else AudioServer.get_bus_volume_linear(idx)
   bus = AudioServer.get_bus_send(idx)
  out.append(0. if layer.stream_paused else snappedf(gain,.001))
 return out
func settle(sc:AmbientSoundscape)->void:
 for i in 12:sc._process(.25)
func _ready()->void:
 var sm:=get_node("/root/SoundManager");sm.sound_active=true;sm.sfx_volume=.5
 var plan:=MissionGenerator.generate(777,1)
 var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
 room.configure_from_plan(plan);add_child(room)
 var actor:=load("res://entities/player.tscn").instantiate() as PlayerEntity
 actor.player_index=1;actor.input_locked=true;add_child(actor);actor.set_physics_process(false)
 await get_tree().process_frame
 var at:=room.get_atmosphere();var sc:=at._soundscape
 at.set_process(false);sc.set_process(false)
 check(sc._layers.size()==5,"existing five real licensed OGG resources")
 for layer in sc._layers.values():check(layer.stream is AudioStreamOggVorbis and layer.stream.loop and layer.stream.get_length()>1.,"actual looping recording")
 var points:Dictionary={}
 for y in range(40,int(plan["map_height"]),75):
  for x in range(40,int(plan["map_width"]),75):
   var p:=room.to_global(Vector2(x,y));var kind:=room.get_biome_at(p)
   if not points.has(kind):points[kind]=p
   if points.size()>=6:break
  if points.size()>=6:break
 var encountered:Dictionary={}
 for biome in ["jungle","rice_paddy","swamp","rocks","clearing","shore"]:
  check(points.has(biome),"actual generated site "+biome)
  if not points.has(biome):continue
  actor.global_position=points[biome];at._update_local_biome(.5)
  check(sc._biome==biome,"listener's actual location "+biome)
  sc.set_darkness(0.);settle(sc);var day:=actual_mix(sc)
  sc.set_darkness(1.);settle(sc);var night:=actual_mix(sc)
  print("BIOME_SOUND ",biome," day=",day," night=",night)
  check(day!=night,"distinct day/night "+biome)
  check(not encountered.has(str(day)),"distinct actual day mix "+biome);encountered[str(day)]=true
  if biome=="swamp":check(day[2]>day[0] and day[2]>day[4],"swamp frogs dominate")
  if biome=="rice_paddy":check(day[4]>day[2],"rice birds dominate")
  if biome=="rocks":check(day[0]==0. and day[2]==0.,"dry silent wet/canopy streams")
  if biome=="jungle":check(day[0]>day[4],"forest canopy dominates")
 var count:=sc.get_child_count();sc.configure("jungle");check(sc.get_child_count()==count,"no duplicate stream players")
 sc.set_darkness(0.);settle(sc)
 var jungle_voice:AudioStreamPlayer=sc._layers["jungle"];check(not jungle_voice.stream_paused,"canopy plays in forest")
 sc.set_local_biome("rocks");sc._process(.1)
 check(not jungle_voice.stream_paused and jungle_voice.volume_db>-55.,"crossfade keeps previous canopy briefly")
 settle(sc);check(jungle_voice.stream_paused,"inaudible layer paused")
 sm.sound_active=false;sc._process(.01)
 for voice in sc._layers.values():check(voice.stream_paused and voice.volume_db<=-79.,"immediate SFX mute")
 sm.sound_active=true;settle(sc);check(actual_mix(sc)[4]>0.,"unmute resumes appropriate voice")
 var camp:=AmbientSoundscape.new();add_child(camp);camp.configure("jungle",true);camp.set_process(false);settle(camp)
 var camp_day:=actual_mix(camp);print("CAMP_SOUND day=",camp_day)
 check(camp_day[0]<.10 and camp_day[2]==0.,"restrained distinct camp without blanket frogs")
 check(not camp._layers.has("campfire"),"campfire stays positional in actual environment")
 for error in errors:push_error(error)
 print("BIOME_SOUND_RESULT checked=",encountered.size()," failures=",errors.size())
 get_tree().quit(0 if errors.is_empty() else 1)
