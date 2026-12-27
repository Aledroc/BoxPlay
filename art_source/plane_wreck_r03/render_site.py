"""Compose only the C-123 trophy variant from the same redrawn mission sprite."""
from pathlib import Path
from PIL import Image,ImageEnhance
import subprocess,tempfile
root=Path(__file__).resolve().parents[2]
def rgba(p):return Image.open(p).convert("RGBA")
def crop(im):return im.crop(im.getbbox())
def muted(im,b,s):
    a=im.getchannel("A");v=ImageEnhance.Brightness(ImageEnhance.Color(im.convert("RGB")).enhance(s)).enhance(b);v.putalpha(a);return v
def put(bg,im,xy,w):
    im=crop(im);im=im.resize((w,round(im.height*w/im.width)),Image.Resampling.LANCZOS);bg.alpha_composite(im,xy)
with tempfile.TemporaryDirectory() as td:
    dest=Path(td)/"wreck.png";parcel=Path(td)/"parcel.png"
    for src,out,w in [("wreck_scene.svg",dest,720),("side_cache_parcel.svg",parcel,190)]:
        subprocess.run(["inkscape",str(root/"assets/missions"/src),f"--export-filename={out}",f"--export-width={w}"],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    bg=Image.new("RGBA",(660,450))
    put(bg,muted(rgba(dest),.96,.88),(23,23),610)
    put(bg,muted(rgba(root/"assets/missions/foliage/approved_fern.png"),.88,.94),(38,285),94)
    put(bg,muted(rgba(root/"assets/missions/foliage/approved_stone.png"),.92,.8),(566,373),40)
    put(bg,muted(rgba(parcel),.94,.9),(432,347),71)
    bg=crop(bg);canvas=Image.new("RGBA",(bg.width+16,bg.height+16));canvas.alpha_composite(bg,(8,8))
    canvas.save(root/"assets/missions/trophy_sites/c123_wreck.png")
