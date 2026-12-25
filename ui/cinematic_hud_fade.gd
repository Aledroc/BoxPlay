extends RefCounted
## Fade ordinary top-level HUD groups without altering layout, game input,
## or the dedicated important-message/pause surfaces.
var _alphas:Dictionary={}
var _mouse_filters:Dictionary={}

func apply(root:Control,amount:float,exempt:Array)->void:
 if not is_instance_valid(root):return
 var alpha:=clampf(amount,0.,1.)
 if alpha>=.999:
  for node in _alphas:
   if is_instance_valid(node):node.modulate.a=float(_alphas[node])
  for node in _mouse_filters:
   if is_instance_valid(node):node.mouse_filter=int(_mouse_filters[node])
  _alphas.clear();_mouse_filters.clear();return
 for child in root.get_children():
  if not child is CanvasItem or child in exempt:continue
  if not _alphas.has(child):_alphas[child]=child.modulate.a
  # Reveal the operation header/objective first; condition and supplies
  # follow, then the tactical tools. No panels slide over the picture.
  var name:=str(child.name).to_lower()
  var offset:=.10
  if "station" in name or "operationheader" in name or "objective" in name:offset=0.
  elif "map" in name or "stratagem" in name or "teammate" in name:offset=.24
  var reveal:=smoothstep(offset,1.,alpha)
  child.modulate.a=float(_alphas[child])*reveal
  _set_pointer(child,reveal<.15)

func _set_pointer(node:Node,hidden:bool)->void:
 if node is Control:
  if hidden:
   if not _mouse_filters.has(node):_mouse_filters[node]=node.mouse_filter
   node.mouse_filter=Control.MOUSE_FILTER_IGNORE
  elif _mouse_filters.has(node):
   node.mouse_filter=int(_mouse_filters[node]);_mouse_filters.erase(node)
 for child in node.get_children():_set_pointer(child,hidden)
