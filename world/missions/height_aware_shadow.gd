class_name HeightAwareShadow
extends RefCounted
## Illustrated 2.5D ground projection. A source alpha image is treated
## as elevated painted art, not as a physical object/collision. The
## mask is the union of finite image coverage (never darkness summed
## from overlapping triangles). RGB carries the original ground column
## for the separate, already-rendered local light mask.
const MAX_SOURCE:=96
const MAX_MASK:=420
const VIRTUAL_LIGHT_HEIGHT:=150.0

static func _coverage(p:Vector2,a:Vector2,b:Vector2,c:Vector2)->bool:
 if absf((b-a).cross(c-a))<.00001:return false
 var ab:=(b-a).cross(p-a);var bc:=(c-b).cross(p-b);var ca:=(a-c).cross(p-c)
 return (ab>=-.001 and bc>=-.001 and ca>=-.001) or (ab<=.001 and bc<=.001 and ca<=.001)

static func _project(ground:Vector2,height:float,hmax:float,light_origin:Vector2,depth:float)->Vector2:
 var p:=ground+Vector2(0.,-height*depth)
 var ratio:=height/maxf(VIRTUAL_LIGHT_HEIGHT-height,VIRTUAL_LIGHT_HEIGHT*.25)
 var away:=(p-light_origin)*ratio
 var limit:=maxf(26.,minf(145.,hmax*1.05))*height/maxf(1.,hmax)
 if away.length()>limit and limit>0.:away=away.normalized()*limit
 return p+away

static func build(source:Image,source_corner:Vector2,source_u:Vector2,source_v:Vector2,light_origin:Vector2,depth:float=-1.)->Dictionary:
 var started:=Time.get_ticks_usec()
 if not source or source.is_empty():return {}
 var used:=source.get_used_rect()
 if used.size.x<2 or used.size.y<2:return {}
 var full:=Vector2(source.get_size())
 var corner:=source_corner+source_u*(float(used.position.x)/full.x)+source_v*(float(used.position.y)/full.y)
 var ux:=source_u*(float(used.size.x)/full.x);var vy:=source_v*(float(used.size.y)/full.y)
 var image:=source.get_region(used);image.convert(Image.FORMAT_RGBA8)
 var source_scale:=minf(1.,float(MAX_SOURCE)/maxf(float(image.get_width()),float(image.get_height())))
 var sw:=maxi(4,roundi(image.get_width()*source_scale));var sh:=maxi(4,roundi(image.get_height()*source_scale))
 if sw!=image.get_width() or sh!=image.get_height():image.resize(sw,sh,Image.INTERPOLATE_LANCZOS)
 var pixels:=image.get_data();var heights:=PackedFloat32Array();heights.resize(sw+1);heights.fill(-1.)
 var supports:=PackedFloat32Array();supports.resize(sw+1);supports.fill(-1.)
 for x in sw+1:
  var xi:=mini(sw-1,x)
  for y in range(sh-1,maxi(-1,sh-ceili(sh*.34)-1),-1):
   if pixels[(y*sw+xi)*4+3]>86:heights[x]=float(y+1);supports[x]=float(y+1);break
 for x in heights.size():
  if heights[x]>=0.:continue
  var left:=x-1;var right:=x+1
  while left>=0 and supports[left]<0.:left-=1
  while right<supports.size() and supports[right]<0.:right+=1
  if left>=0 and right<supports.size():heights[x]=lerpf(supports[left],supports[right],float(x-left)/float(right-left))
  elif left>=0:heights[x]=supports[left]
  elif right<supports.size():heights[x]=supports[right]
  else:heights[x]=float(sh)
 var hmax:=vy.length();var artist_depth:=depth if depth>=0. else lerpf(.52,.24,smoothstep(54.,120.,hmax))
 var points:=PackedVector2Array();var grounds:=PackedVector2Array();points.resize((sw+1)*(sh+1));grounds.resize(points.size())
 var minimum:=Vector2(INF,INF);var maximum:=Vector2(-INF,-INF);var ground_min:=minimum;var ground_max:=maximum
 var reach:=0.;var count:=0;var base_error:=0.;var support_points:=PackedVector2Array()
 for x in sw+1:
  var u:=float(x)/sw;var base_v:=float(heights[x])/sh
  var anchor:=corner+ux*u+vy*base_v
  if supports[x]>=0.:
   count+=1;support_points.append(anchor);base_error=maxf(base_error,_project(anchor,0.,hmax,light_origin,artist_depth).distance_to(anchor))
  for y in sh+1:
   var v:=float(y)/sh;var height:=maxf(0.,(base_v-v)*hmax)
   var p:=anchor+Vector2(0.,-height*artist_depth)
   var q:=_project(anchor,height,hmax,light_origin,artist_depth) if v<=base_v else corner+ux*u+vy*v
   if v>base_v:p=q
   var i:=y*(sw+1)+x;points[i]=q;grounds[i]=p
   minimum=minimum.min(q);maximum=maximum.max(q);ground_min=ground_min.min(p);ground_max=ground_max.max(p)
   reach=maxf(reach,p.distance_to(q))
 var base_origin:=minimum.floor()-Vector2.ONE
 var span:=(maximum.ceil()-base_origin+Vector2.ONE).max(Vector2.ONE)
 var unit:=maxf(1.,maxf(span.x,span.y)/MAX_MASK)
 var width:=maxi(2,ceili(span.x/unit));var height_px:=maxi(2,ceili(span.y/unit))
 var ground_extent:=(ground_max-ground_min).max(Vector2(.01,.01))
 var data:=PackedByteArray();data.resize(width*height_px*4)
 var opaque_reach:=0.
 # Rasterize projected source pixels as tiny quadrilaterals; take the
 # maximum alpha and encode that pixel's source ground column once.
 for y in sh:
  for x in sw:
   var val:=int(pixels[(y*sw+x)*4+3])
   if val<9:continue
   var i:=y*(sw+1)+x;var a:=(points[i]-base_origin)/unit;var b:=(points[i+1]-base_origin)/unit
   var c:=(points[i+sw+2]-base_origin)/unit;var d:=(points[i+sw+1]-base_origin)/unit
   var low:=a.min(b).min(c).min(d).floor();var high:=a.max(b).max(c).max(d).ceil()
   var gp:=(grounds[i]+grounds[i+1]+grounds[i+sw+2]+grounds[i+sw+1])*.25
   var qp:=(points[i]+points[i+1]+points[i+sw+2]+points[i+sw+1])*.25
   opaque_reach=maxf(opaque_reach,qp.distance_to(gp))
   var encoded:=((gp-ground_min)/ground_extent).clamp(Vector2.ZERO,Vector2.ONE)
   # Store alpha-premultiplied source coordinates so a filtered edge
   # retains its source column instead of interpolating toward zero.
   var ex:=clampi(roundi(encoded.x*val),0,255);var ey:=clampi(roundi(encoded.y*val),0,255)
   var found:=false
   for py in range(clampi(int(low.y),0,height_px-1),clampi(int(high.y),0,height_px-1)+1):
    for px in range(clampi(int(low.x),0,width-1),clampi(int(high.x),0,width-1)+1):
     var q:=Vector2(float(px)+.5,float(py)+.5)
     if not _coverage(q,a,b,c) and not _coverage(q,a,c,d):continue
     var off:=(py*width+px)*4
     if val>data[off+3]:data[off]=ex;data[off+1]=ey;data[off+2]=0;data[off+3]=val
     found=true
   if not found:
    var q:=(a+b+c+d)*.25;var px:=clampi(int(q.x),0,width-1);var py:=clampi(int(q.y),0,height_px-1);var off:=(py*width+px)*4
    if val>data[off+3]:data[off]=ex;data[off+1]=ey;data[off+2]=0;data[off+3]=val
 var mask:=Image.create_from_data(width,height_px,false,Image.FORMAT_RGBA8,data)
 var hits:=0
 for point in support_points:
  var q:=(point-base_origin)/unit;var found:=false
  for y in range(maxi(0,roundi(q.y)-2),mini(height_px,roundi(q.y)+3)):
   for x in range(maxi(0,roundi(q.x)-2),mini(width,roundi(q.x)+3)):
    if data[(y*width+x)*4+3]>16:found=true
  if found:hits+=1
 return {"image":mask,"origin":base_origin,"unit":unit,"source_min":ground_min,"source_extent":ground_extent,"height":hmax,"reach":opaque_reach,"supports":count,"support_hits":hits,"base_error":base_error,"build_usec":Time.get_ticks_usec()-started}
