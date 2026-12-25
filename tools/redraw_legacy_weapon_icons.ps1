Add-Type -AssemblyName System.Drawing
$drawingRuntimeDir = Split-Path ([System.Drawing.Graphics].Assembly.Location)
$drawingReferences = @([System.Drawing.Graphics].Assembly.Location, [System.Drawing.Color].Assembly.Location, (Join-Path $drawingRuntimeDir 'System.Private.Windows.GdiPlus.dll'), (Join-Path $drawingRuntimeDir 'System.Private.Windows.Core.dll'))

Add-Type -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;

public static class BlackLotusWeaponIcon
{
    static readonly Color Ink = Color.FromArgb(25, 30, 25);
    static readonly Color Metal = Color.FromArgb(55, 62, 53);
    static readonly Color Olive = Color.FromArgb(76, 84, 61);
    static readonly Color Edge = Color.FromArgb(116, 121, 93);
    static readonly Color Wood = Color.FromArgb(133, 87, 53);
    static readonly Color WoodHi = Color.FromArgb(184, 128, 77);
    static readonly Color Brass = Color.FromArgb(213, 170, 82);
    static readonly Color Cream = Color.FromArgb(242, 222, 169);
    static Graphics g;

    static PointF[] P(float[] xy) { PointF[] a = new PointF[xy.Length/2]; for(int i=0;i<a.Length;i++) a[i]=new PointF(xy[i*2],xy[i*2+1]); return a; }
    static void Poly(Color c, float[] xy, float w=8) { using(Brush b=new SolidBrush(c)) g.FillPolygon(b,P(xy)); using(Pen p=new Pen(Ink,w)) { p.LineJoin=LineJoin.Round;p.StartCap=LineCap.Round; p.EndCap=LineCap.Round; g.DrawPolygon(p,P(xy)); } }
    static GraphicsPath Rounded(float x,float y,float w,float h,float r) { GraphicsPath p=new GraphicsPath(); float d=Math.Min(r*2,Math.Min(w,h)); p.AddArc(x,y,d,d,180,90);p.AddArc(x+w-d,y,d,d,270,90);p.AddArc(x+w-d,y+h-d,d,d,0,90);p.AddArc(x,y+h-d,d,d,90,90);p.CloseFigure();return p; }
    static void Rect(Color c,float x,float y,float w,float h,float r=7) { using(GraphicsPath p=Rounded(x,y,w,h,r)) { using(Brush b=new SolidBrush(c))g.FillPath(b,p); using(Pen q=new Pen(Ink,7)) {q.LineJoin=LineJoin.Round;g.DrawPath(q,p);} } }
    static void Line(Color c,float x1,float y1,float x2,float y2,float w=5) { using(Pen p=new Pen(c,w)){p.StartCap=LineCap.Round;p.EndCap=LineCap.Round;g.DrawLine(p,x1,y1,x2,y2);} }
    static void Dot(Color c,float x,float y,float r) { using(Brush b=new SolidBrush(Ink))g.FillEllipse(b,x-r-2,y-r-2,(r+2)*2,(r+2)*2); using(Brush b=new SolidBrush(c))g.FillEllipse(b,x-r,y-r,r*2,r*2); }
    static void Receiver(float x=170,float y=96,float w=155,float h=62,Color? c=null) { Color fill=c.HasValue?c.Value:Metal; Poly(fill,new float[]{x+12,y,x+w-12,y,x+w,y+12,x+w-8,y+h-5,x+8,y+h,x,y+12},8); Line(Edge,x+16,y+11,x+w-18,y+11,4); Line(Cream,x+45,y+25,x+75,y+25,4); Line(Cream,x+52,y+34,x+70,y+24,3); Line(Cream,x+65,y+36,x+83,y+26,3); Dot(Brass,x+16,y+40,4); Dot(Brass,x+w-20,y+39,4); }
    static void Stock(Color? c=null,bool folding=false) { if(folding){Line(Edge,82,106,82,143,7);Line(Edge,82,106,160,106,7);Line(Edge,82,143,160,143,7);Line(Edge,160,106,171,111,7);Line(Edge,160,143,171,137,7);} else {Color fill=c.HasValue?c.Value:Wood;Poly(fill,new float[]{42,103,158,103,174,113,174,143,152,152,42,158,30,146,30,116},8);Line(WoodHi,52,115,142,115,5);Line(Cream,60,130,113,120,4);} }
    static void Grip(float x,float y,float w=38,float h=64,Color? c=null) { Color fill=c.HasValue?c.Value:Metal; Poly(fill,new float[]{x,y,x+w,y+3,x+w-5,y+h-8,x+w-18,y+h,x-3,y+h-10},8); Line(Edge,x+8,y+13,x+w-8,y+12,3); }
    static void Scope(float x,float y,float w=126) { Rect(Ink,x,y+10,w,25,11); Rect(Olive,x+7,y+6,w-14,17,6); Rect(Metal,x+10,y+28,18,14,4);Rect(Metal,x+w-27,y+28,18,14,4);Line(Cream,x+20,y+14,x+w-20,y+14,3); }
    static void Barrel(float x,float y,float w=150,float h=18) { Poly(Metal,new float[]{x,y,x+w-17,y,x+w,y+6,x+w,y+h-5,x+w-17,y+h,x,y+h},6);Line(Edge,x+9,y+5,x+w-18,y+5,3);Poly(Ink,new float[]{x+w-18,y-3,x+w+3,y,x+w+3,y+h,x+w-18,y+h+3},4); }
    static void DrawCore(string id)
    {
        switch(id) {
        case "m16a1": Stock(Ink); Receiver(); Rect(Olive,195,66,100,34,8); Rect(Ink,218,74,55,18,5); Rect(Olive,325,103,89,44,8); for(int i=0;i<4;i++)Line(Cream,342+i*13,136,352+i*13,122,4); Grip(190,148,42,60,Metal); Poly(Metal,new float[]{252,153,286,153,291,206,278,215,252,205},7); Barrel(405,116,76,15); Rect(Ink,208,55,16,27,4); break;
        case "m1_carbine": Stock(Wood); Receiver(164,99,137,53,Metal); Poly(WoodHi,new float[]{301,108,375,111,388,123,378,146,301,146},7); Rect(Metal,216,149,24,51,6); Barrel(373,117,105,14); Rect(Brass,184,111,9,9,3); for(int i=0;i<3;i++)Line(Cream,330+i*12,136,340+i*12,123,3); break;
        case "ithaca_37": Stock(Wood); Receiver(164,98,113,60,Metal); Barrel(274,105,199,15); Poly(Metal,new float[]{275,124,396,124,405,132,397,143,275,143},5); Rect(WoodHi,270,124,87,27,6); for(int i=0;i<4;i++)Line(Wood,284+i*18,130,284+i*18,145,3); Rect(Ink,257,112,17,43,5); break;
        case "m14": Stock(Wood); Receiver(166,96,165,65,Olive); Poly(Metal,new float[]{224,155,269,153,270,207,249,217,224,202},7); Barrel(328,111,151,15); Rect(Brass,190,108,11,11,3); Line(Cream,218,120,290,120,4); for(int i=0;i<3;i++)Line(WoodHi,55+i*21,143-i*3,80+i*21,138-i*3,3); Grip(195,153,36,52,Wood); break;
        case "ak47": Poly(Wood,new float[]{41,104,161,103,173,114,169,143,144,153,41,151,30,141,31,116},8); Receiver(164,95,142,62,Metal); Poly(WoodHi,new float[]{306,104,382,107,394,117,386,144,308,148},7); Poly(Ink,new float[]{217,155,247,153,253,180,270,197,261,209,240,201,229,179},7); Barrel(385,115,88,15); Grip(171,151,38,53,Wood); Rect(Brass,187,110,9,9,3); for(int i=0;i<3;i++)Line(Cream,329+i*14,137,339+i*14,124,3); break;
        case "m3_grease_gun": Stock(Ink,true); Rect(Metal,165,96,160,67,25); Rect(Olive,175,101,135,18,8); Barrel(322,117,153,16); Poly(Metal,new float[]{209,157,251,157,245,210,220,210},6); Rect(Ink,255,158,25,67,7); Rect(Brass,176,112,10,10,3); for(int i=0;i<3;i++)Line(Edge,287+i*9,108,287+i*9,115,3); break;
        case "tunnel_rat": Poly(Wood,new float[]{105,109,166,109,177,119,174,147,157,154,104,150,95,140,96,119},7); Receiver(167,98,127,59,Metal); Barrel(289,103,166,14); Barrel(289,126,166,14); Rect(WoodHi,278,143,90,25,5); for(int i=0;i<3;i++)Line(Wood,294+i*21,147,294+i*21,161,4); Grip(183,153,37,48,Wood); break;
        case "xm177": Stock(Ink,true); Receiver(164,95,145,61,Metal); Rect(Ink,191,62,93,33,8); Rect(Olive,204,68,67,17,5); Rect(Olive,319,105,71,41,9); Barrel(385,118,45,13); Poly(Ink,new float[]{427,111,480,108,494,118,480,139,427,137},6); Grip(187,151,37,53,Metal); Poly(Metal,new float[]{236,150,270,151,277,204,250,210},7); break;
        case "crossbow": Stock(Wood); Receiver(156,102,171,52,Olive); Poly(WoodHi,new float[]{304,106,322,90,346,45,369,46,360,87,345,112,360,173,382,210,357,216,330,184,312,148},8); Line(Cream,338,62,304,129,4);Line(Cream,360,195,304,129,4); Line(Ink,318,165,480,165,13); Poly(Metal,new float[]{326,119,471,119,490,128,471,137,326,137},5);Poly(Brass,new float[]{471,120,494,128,471,136},4); Grip(200,148,38,55,Wood); break;
        case "sw_model_10": Poly(Wood,new float[]{157,151,185,145,207,157,207,208,186,222,157,204,147,180},8); Poly(Metal,new float[]{175,99,257,94,283,108,283,147,255,157,178,149,166,129},7); Rect(Metal,206,103,74,46,18); for(int i=0;i<5;i++){double a=Math.PI*2*i/5;Dot(Edge,242+(float)Math.Cos(a)*17,126+(float)Math.Sin(a)*14,5);} Barrel(277,110,127,22);Poly(Ink,new float[]{394,106,433,109,443,120,434,139,394,139},5);Line(Cream,306,121,378,121,4);break;
        case "blooper_m79": Stock(Wood); Receiver(158,95,177,67,Olive); Rect(Metal,215,84,108,24,8); Rect(Ink,318,107,140,46,10); Rect(Edge,331,113,111,8,4); Grip(193,153,41,54,Wood); Poly(Metal,new float[]{310,154,348,152,356,192,344,203,312,194},6); Dot(Brass,180,119,5);Line(Cream,192,139,217,128,4);break;
        case "m79_thumper": Stock(Wood); Receiver(158,96,155,63,Metal); Rect(Olive,306,93,112,67,20); Rect(Metal,318,101,90,48,17); Barrel(411,115,64,16);Grip(188,151,41,55,WoodHi);Poly(Metal,new float[]{247,153,278,154,284,198,268,207,247,198},6);for(int i=0;i<3;i++)Line(Edge,333+i*20,109,333+i*20,139,3);break;
        case "m60": Stock(Ink); Receiver(137,91,197,71,Olive); Rect(Edge,160,97,145,13,5);Rect(Ink,189,72,71,25,7); Barrel(334,109,143,17); Rect(Metal,162,154,37,48,7);Poly(Metal,new float[]{227,157,263,154,268,201,252,211,228,200},6); for(int i=0;i<7;i++){float x=211+i*15;Poly(Brass,new float[]{x,157,x+9,159,x+10,179,x+3,181},3);} Line(Metal,394,148,380,211,7);Line(Metal,394,148,428,210,7);Line(Brass,217,161,306,169,3);break;
        case "m67_recoilless": Poly(Olive,new float[]{60,96,101,99,111,109,111,147,99,158,60,162,45,149,45,108},8);Rect(Olive,103,101,319,56,13);Rect(Edge,124,108,267,13,5);Rect(Ink,421,93,50,73,18);Rect(Olive,432,102,30,55,12);Rect(Metal,235,67,85,40,9);Rect(Edge,247,74,62,12,5);Grip(187,151,37,51,Metal);Grip(319,151,34,45,Metal);Line(Cream,146,134,182,134,4);break;
        case "m34_wp": Poly(Olive,new float[]{142,75,357,75,385,91,385,166,365,183,141,183,126,165,126,94},8);Rect(Edge,149,85,208,17,5);Rect(Brass,127,117,258,28,5);Rect(Metal,153,151,204,20,5);Poly(Ink,new float[]{365,88,387,98,387,158,366,171},6);Rect(Metal,207,62,65,23,6);Line(Cream,172,164,218,164,4);Line(Ink,163,89,163,171,6);break;
        case "claymore": Poly(Olive,new float[]{90,92,367,92,414,119,414,155,367,182,90,182,69,166,69,108},10);Poly(Edge,new float[]{108,103,355,103,391,125,391,150,355,169,108,169},5);Rect(Metal,132,117,232,42,10);Rect(Olive,147,124,201,24,6);for(int i=0;i<7;i++)Line(Cream,154+i*25,145,174+i*25,132,4);Line(Metal,111,179,93,220,9);Line(Metal,365,179,387,220,9);Rect(Brass,244,117,33,42,6);break;
        case "uzi": Stock(Ink,true); Rect(Metal,163,94,202,75,17); Rect(Olive,181,101,162,18,7); Rect(Ink,237,157,46,74,7); Rect(Metal,300,155,35,50,9); Barrel(361,116,82,19); Poly(Ink,new float[]{442,109,477,113,490,125,479,142,442,140},5); Rect(Brass,178,119,13,13,4);Line(Cream,210,134,242,134,4);Line(Edge,283,111,283,148,4);break;
        case "railgun": Rect(Ink,45,115,96,52,9);Rect(Olive,105,96,253,84,17);Rect(Metal,130,85,199,25,10);for(int i=0;i<4;i++)Rect(i%2==0?Edge:Brass,157+i*48,103,21,69,7);Rect(Ink,354,108,112,60,12);Poly(Edge,new float[]{455,107,486,117,486,159,455,169},5);Grip(206,170,41,47,Metal);Line(Cream,126,129,324,129,5);Line(Cream,126,144,294,144,3);Dot(Brass,115,155,7);break;
        case "rocket": Poly(Ink,new float[]{47,104,436,104,476,116,476,145,436,157,47,157,31,144,31,118},10);Rect(Olive,84,108,314,45,8);Rect(Brass,171,108,29,45,3);Rect(Edge,225,110,87,15,4);Rect(Metal,424,96,27,70,6);Poly(Metal,new float[]{38,105,65,105,76,118,76,143,65,156,38,156,27,144,27,117},7);Rect(Brass,205,116,12,29,3);Line(Cream,239,133,290,133,4);break;
        }
    }
    public static void Save(string id,string path) { using(Bitmap b=new Bitmap(512,256,System.Drawing.Imaging.PixelFormat.Format32bppArgb)) { g=Graphics.FromImage(b); g.SmoothingMode=SmoothingMode.AntiAlias;g.PixelOffsetMode=PixelOffsetMode.HighQuality;g.Clear(Color.Transparent); using(Brush sh=new SolidBrush(Color.FromArgb(24,12,15,12)))g.FillEllipse(sh,52,204,422,24); DrawCore(id); g.Dispose(); b.Save(path,System.Drawing.Imaging.ImageFormat.Png); } }
}
'@ -ReferencedAssemblies $drawingReferences

$ids = @('m16a1','m1_carbine','ithaca_37','ak47','m3_grease_gun','tunnel_rat','xm177','crossbow','sw_model_10','blooper_m79','m79_thumper','m60','claymore','uzi','railgun','rocket')
$outDir = Join-Path $PSScriptRoot '..\assets\weapons\icons'
foreach ($id in $ids) {
    [BlackLotusWeaponIcon]::Save($id, (Join-Path $outDir ($id + '.png')))
}
Write-Output "Redrew $($ids.Count) legacy weapon icons in $outDir"
