extends RefCounted
# Small illustrated marks, not uniform red dots. The existing cell mask
# remains the only state. Cached 12px tiles are baked once and composed
# only on mask changes; no per-frame pixel processing.
static var _tiles:Dictionary={}
static var _textures:Dictionary={}
const SZ:=12
static func _tile(cell:int,deep:bool)->Image:
 var id:=cell*2+int(deep)
 if _tiles.has(id):return _tiles[id]
 var img:=Image.create(SZ,SZ,false,Image.FORMAT_RGBA8);img.fill(Color.TRANSPARENT)
 var corners:Array[PackedVector2Array]=[
  PackedVector2Array([Vector2(-4,-2),Vector2(-1,-3),Vector2(3,-1),Vector2(4,1),Vector2(1,2),Vector2(-2,1)]),
  PackedVector2Array([Vector2(-3,-3),Vector2(-1,-2),Vector2(1,0),Vector2(4,1),Vector2(2,3),Vector2(-2,1)]),
  PackedVector2Array([Vector2(-2,-4),Vector2(1,-3),Vector2(2,-1),Vector2(1,3),Vector2(-1,4),Vector2(-3,1)]),
  PackedVector2Array([Vector2(-4,1),Vector2(-2,-2),Vector2(1,-2),Vector2(4,-1),Vector2(2,1),Vector2(0,3)])
 ]
 var pick:=posmod(cell*7+floori(float(cell)/4.),4)
 var outline:PackedVector2Array=corners[pick]
 var center:=Vector2(5.5+float(posmod(cell*3,3)-1)*.5,5.5+float(posmod(cell*5,3)-1)*.5)
 var angle:=float(posmod(cell*11+3,7)-3)*.17
 var contour:=PackedVector2Array();var interior:=PackedVector2Array()
 var extent:=1. if deep else .78
 for p in outline:
  contour.append(center+p.rotated(angle)*extent)
  interior.append(center+p.rotated(angle)*extent*.63)
 for y in SZ:
  for x in SZ:
   var at:=Vector2(x+.5,y+.5)
   if not Geometry2D.is_point_in_polygon(at,contour):continue
   var core:=Geometry2D.is_point_in_polygon(at,interior)
   var shade:=Color("#492a24")
   if core:
    shade=Color("#8b4e37") if deep else Color("#79402e")
    if posmod(x*7+y*11+cell,9)==0:shade=Color("#bd835c") if deep else Color("#9c5940")
   elif at.y<center.y-1. and at.x<center.x:shade=Color("#634031")
   img.set_pixel(x,y,shade)
 _tiles[id]=img
 return img
static func texture_for(mask:int)->Texture2D:
 if _textures.has(mask):return _textures[mask]
 var result:=Image.create(SZ*4,SZ*4,false,Image.FORMAT_RGBA8);result.fill(Color.TRANSPARENT)
 for cell in 16:
  if (mask&(1<<cell))==0:continue
  var tile:=_tile(cell,(mask&(1<<(cell+16)))!=0)
  result.blit_rect(tile,Rect2i(0,0,SZ,SZ),Vector2i((cell%4)*SZ,floori(float(cell)/4.)*SZ))
 var tex:=ImageTexture.create_from_image(result)
 if _textures.size()>=256:_textures.clear()
 _textures[mask]=tex
 return tex
