extends Node2D
## Actual visual sprite and palm alignment for every existing hero:
## 14 skins x eight directions x four visual locomotion states.
## No item actions or projectile behavior are exercised.
var failures:=0
var checks:=0
var worst:=0.
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;print("HELD_HERO_FAIL ",label)
func _ready()->void:call_deferred("run")
func run()->void:
 var skins:=["boxhead","gijoe","bond","swat","bambo","chief","gordon","mando","deadpool","rambo","robocop","kratos","leon","boykisser"]
 var ids:=["m1911","m16a1","uzi"]
 for i in skins.size():
  var p:=load("res://entities/player.tscn").instantiate() as PlayerEntity
  p.skin_id=skins[i];p.use_mouse_aim=false;add_child(p);p.set_physics_process(false)
  var item:=MissionWorld._make_weapon(ids[i%ids.size()])
  if not item:check(false,"existing visual item");continue
  p.equip_weapon(item);p.select_weapon_index(p.weapons.find(item))
  var vis=p.visual_root;var rig=vis._body_rig
  var texture:Texture2D=vis._get_weapon_sprite_tex(item.weapon_id)
  rig.set_weapon_mode(item.weapon_id)
  var layout:Dictionary=vis._held_art_layout(texture,rig.held_visual_is_compact())
  for stance in ["idle","walk","crouch","run"]:
   p.is_crouching=stance=="crouch";p.is_sprinting=stance=="run"
   var speed:=0. if stance=="idle" else 64. if stance=="crouch" else 192. if stance=="run" else 128.
   for octant in 8:
    p.facing_direction=Vector2.from_angle(float(octant)*PI/4.)
    p.velocity=p.facing_direction*speed
    for tick in 12:vis._sync_visuals(.05)
    var art:Sprite2D=vis._weapon_sprite
    var tag:String=skins[i]+" "+str(stance)+" "+str(octant)
    check(art.visible and art.texture!=null,"existing held visual "+tag)
    var uv:=Vector2(layout.near)
    if art.flip_v:uv.y=1.-uv.y
    if art.flip_h:uv.x=1.-uv.x
    var r:=art.get_rect()
    var contact:=art.to_global(r.position+r.size*uv)
    var actual:Vector2=rig._palm_world(rig._held_near) if rig.uses_reference_pose() else vis.to_global(rig.hand_anchor(p.facing_direction))
    var err:=contact.distance_to(actual)
    worst=maxf(worst,err)
    check(err<.8,"real image contact meets existing visual palm "+tag)
    check(rig.get_part("foot_left").is_visible_in_tree() and rig.get_part("foot_right").is_visible_in_tree(),"both visible feet "+tag)
    check(art.z_index==(-1 if p.facing_direction.y<-.50 else 3 if rig.uses_reference_pose() else 2),"correct occlusion layer "+tag)
  p.queue_free()
  await get_tree().process_frame
 print("HELD_HERO_RESULT skins=",skins.size()," checks=",checks," worst_contact=",worst," failures=",failures)
 get_tree().quit(1 if failures else 0)
