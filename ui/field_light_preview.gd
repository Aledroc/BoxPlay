extends TextureRect
## A visual-only field catalogue miniature. No mission/world/RPC/AI or inventory changes.
## Plates are re-built from checked-in terrain, approved props and the character rigs.
const PERIOD:=4.8
const BG:=preload("res://assets/ui/field_catalogue/river_night.png")
const LIT:=preload("res://assets/ui/field_catalogue/river_lamplit.png")
const GLINTS:=preload("res://assets/ui/field_catalogue/river_glints.png")
const SIGNAL:=preload("res://assets/ui/field_catalogue/light_signal.svg")
const LIGHT_MIX:=preload("res://assets/ui/field_catalogue/river_light.gdshader")

func _init()->void:
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 focus_mode=Control.FOCUS_NONE
 texture=BG
 expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
 var ink:=ShaderMaterial.new()
 ink.shader=LIGHT_MIX
 ink.set_shader_parameter("dawn",LIT)
 ink.set_shader_parameter("wet",GLINTS)
 ink.set_shader_parameter("suspended_light",SIGNAL)
 material=ink
 set_process(false)

func show_moment(t:float)->void:
 (material as ShaderMaterial).set_shader_parameter("story_time",fposmod(t,PERIOD))

static func moment_label(t:float)->String:
 if t<.8: return "ПЕРЕПРАВА В ТЕМНОТЕ"
 if t<1.6: return "НАД РЕКОЙ ЗАГОРАЕТСЯ СИГНАЛ"
 if t<4.02: return "ДАЛЬНИЙ БЕРЕГ ВИДЕН"
 return "СВЕТ УГАСАЕТ"
