"""Compose texture variations from the original approved game sprite artwork.
No generative model or generic vector redraw; use painted native pieces.
"""
from PIL import Image,ImageOps,ImageDraw
from pathlib import Path
import math
P=Path(__file__).resolve().parents[1]/'assets/missions/foliage'; O=P/'variants'; O.mkdir(exist_ok=True)
def art(n):
 im=Image.open(P/(n+'.png')).convert('RGBA')
 return im.crop(im.getbbox())
def size(im,h):
 return im.resize((round(im.width*h/im.height),h),Image.Resampling.LANCZOS)
def mirror(im):return ImageOps.mirror(im)
def lean(im,amount):
 # Shear an actual painted palm, not a new polygon canopy.
 w,h=im.size;k=amount/h
 return im.transform((w+abs(amount),h),Image.Transform.AFFINE,(1,k,-max(amount,0),0,1,0),resample=Image.Resampling.BICUBIC)
def put(c,im,cx,ground):c.alpha_composite(im,(round(cx-im.width/2),round(ground-im.height)))
def finish(c,name,width,height):
 im=c.crop(c.getbbox()); im=ImageOps.contain(im,(width-8,height-8),Image.Resampling.LANCZOS)
 out=Image.new('RGBA',(width,height));out.alpha_composite(im,((width-im.width)//2,height-im.height-4));out.save(O/(name+'.png'),optimize=True)
def canvas():return Image.new('RGBA',(700,560))
palm=art('approved_palm');bush=art('approved_bush');fern=art('approved_fern');bamboo=art('approved_bamboo');stone=art('approved_stone');crag=art('rocky_crag');boulder=art('rocky_boulder');slab=art('rocky_slab')
# Two-palm cluster with actual original painted roots/canopy; behind and front different heights.
c=canvas();put(c,mirror(size(palm,280)),275,467);put(c,size(palm,365),421,484);finish(c,'palm_fan',289,296)
# Upright rooted palm with a young, native palm below its crown. Never shear
# the original trunk or foliage. Keep the existing variant key for map saves.
c=canvas();put(c,mirror(size(palm,365)),345,480);put(c,size(palm,148),240,492);finish(c,'palm_leaning',289,296)
# Wide and narrow dense shrub groups, assembled from already authored native species.
c=canvas();put(c,size(art('jungle_bush_taro'),222),254,385);put(c,mirror(size(bush,200)),413,410);put(c,size(art('jungle_bush_taro'),135),360,431);finish(c,'bush_twinleaf',272,233)
c=canvas();put(c,size(art('jungle_bush_branching'),245),344,397);put(c,mirror(size(art('jungle_bush_pandanus'),175)),262,423);put(c,size(bush,125),448,429);finish(c,'bush_needleleaf',272,233)
# Layered low ferns, preserving serrated original blades.
c=canvas();put(c,mirror(size(fern,200)),223,368);put(c,size(fern,235),434,389);put(c,size(fern,156),303,418);finish(c,'fern_split',306,181)
# Native segmented bamboo, uneven clumps, actual leaf shading.
c=canvas();put(c,mirror(lean(size(bamboo,318),43)),228,467);put(c,lean(size(bamboo,365),-31),432,484);put(c,size(fern,65),335,490);finish(c,'bamboo_angled',276,295)
# Weathered stone groups use the original facets, cracks and shadows at new silhouettes.
c=canvas();put(c,mirror(size(boulder,284)),257,410);put(c,size(crag,146),391,454);put(c,size(stone,114),465,468);finish(c,'stone_split',283,223)
c=canvas();put(c,size(stone,272),330,424);put(c,mirror(size(stone,131)),460,454);put(c,size(fern,63),238,452);finish(c,'stone_moss',283,223)
c=canvas();put(c,size(slab,173),290,393);put(c,mirror(size(crag,147)),422,437);put(c,size(slab,90),221,448);finish(c,'stone_slab',320,176)
