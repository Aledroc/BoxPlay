const fs=require('fs'),{Resvg}=require('@resvg/resvg-js')
const ink='#191610',cream='#ffecc5',gold='#efbd78',wood=1,olive=2
const mats=[['#514a3b','#998f6a','#332f26','#82785b'],['#815038','#ce9060','#462b20','#eda871'],['#62613f','#a59f6b','#343421','#989258'],['#35332c','#726d59','#25221d','#5f5b48'],['#c48b43','#ffda91','#724627','#ecae58']]
let s='',seq=0,sheet='',n=0
function path(d,c='none',w=0,k=ink){s+='<path d="'+d+'" fill="'+c+'" stroke="'+k+'" stroke-width="'+w+'" stroke-linejoin="round" stroke-linecap="round"/>'}
function line(d,w=2,c=cream){path('M'+d,'none',w,c)}
function poly(p,c,w=0){path('M'+p.join(' ')+'Z',c,w)}
function chip(x,y){path('M'+x+' '+y+'l4 -4 3 0 3 -2 2 2 5 -1 -3 5Z','#e7ab78')}
function plate(p,m=0,d=10){
 const [base,top,shadow,edge]=mats[m],id='a'+seq++,a=p.map(([x,y])=>[x+d,y-d])
 poly(a,shadow,5)
 const faces=[]
 p.forEach(([x,y],i)=>{
 let j=(i+1)%p.length,[u,v]=p[j],dx=u-x,dy=v-y
 if(dx+dy<=0)return
 let q=[p[i],p[j],a[j],a[i]]
 poly(q,shadow,5);faces.push([q,dx>dy?top:base,dx,dy,x,y])
 })
 for(let [q,c,dx,dy,x,y] of faces){
 poly(q,c,1.8)
 if(dx>30&&dy===0){
 line([x+3,y-3]+'h'+(dx-5),2,cream)
 for(let t=12;t<dx-25;t+=65)poly([[x+t,y-2],[x+t+d-3,y-d+1],[x+t+d+16,y-d+1],[x+t+19,y-2]],'#fff3bd30')
 if(dx>59)chip(x+dx-24,y-2)
 }else if(dy>22&&dx===0&&d>=9)line([x+3,y+dy*.65]+'l4 -4')
 }
 poly(p,base,5)
 s+='<clipPath id="'+id+'"><polygon points="'+p.join(' ')+'"/></clipPath><g clip-path="url(#'+id+')">'
 p.forEach(([x,y],i)=>{
 let [u,v]=p[(i+1)%p.length]
 line([x,y,u,v],10,u-x>v-y?edge:shadow)
 if(u-x>42&&v===y)line([x+4,y+2,u-5,y+2],1.4,top)
 if(x-u>29)chip(u+6,v-1)
 })
 for(let x=-100;x<550;x+=89)path('M'+x+' 200l220 -220h32l-220 220Z','#ffedba13')
 s+='</g>';poly(p,'none',3.3)
}
function box(x,y,w,h,m=0,d=10){plate([[x,y],[x+w,y],[x+w,y+h],[x,y+h]],m,d)}
function pin(x,y){path('M'+(x-4)+' '+(y-4)+'h8v8h-8Z',gold,2.4);line([x-2,y-2,x,y-2],2)}
function vents(x,y,n,gap=11,h=11){for(let i=0;i<n;i++,x+=gap){let t=[x,y]+'l'+h*.62+' -'+h;line(t,8,ink);line(t,3,'#b3a57d')}}
function slot(x,y,w,c=gold){path('M'+x+' '+y+'h'+w+'l-6 7h-'+(w-12)+'Z',c,2.5)}
// Painter order: recessed parts, receiver and stock, exposed sockets and furniture.
let rear='',near=''
function layer(front,draw){
 const previous=s
 s=''
 draw()
 if(front)near+=s
 else rear+=s
 s=previous
}
// Draw after the trigger guard, before the receiver hides the mounting face.
function grip(x,y,m=1){
 y+=3
 plate([[x,y],[x+40,y],[x+20,y+59],[x-11,y+59],[x-16,y+53]],m,7)
 for(let i=0;i<3;i++){let t=[x+3-i*4,y+24+i*11]+'l19 -7';line(t,6,mats[m][2]);line(t,3,mats[m][1])}pin(x+14,y+50)}
function guard(x,y){
 let t=[x-6,y]+'v33h49l12 -33';line(t,11,ink);line(t,5,'#73694d');line([x+43,y+30]+'l4 -8')
 t=[x+21,y+4]+'q-7 11 2 16';line(t,10,ink);line(t,4,'#615842')}
function body(x,y,w,h,m=0){box(x,y,w,h,m,13);slot(x+w*.39,y+4,w*.56);vents(x+10,y+h-(h>=40?19:10),3);pin(x+w-13,y+h-10)}
function barrel(x,y,w,h=13){layer(false,()=>{box(x,y,w,h,3,6);line([x+4,y+4]+'h'+(w-10),1.6,'#bcb28e')})}
function stock(x,y,m=1){plate([[x-137,y],[x-57,y],[x-34,y+10],[x,y+6],[x,y+32],[x-38,y+32],[x-50,y+44],[x-64,y+40],[x-135,y+63],[x-141,y+57]],m)
 line([x-121,y+16]+'h48',3);pin(x-119,y+42)}
function sight(x,y){plate([[x,y],[x+16,y-24],[x+23,y-24],[x+23,y]],3,5)}
function wire(t){line(t,14,ink);line(t,7,'#827960');line(t,2,cream)}
function save(name,title){
 s=rear+s+near
 rear=near=''
 let pixels=new Resvg('<svg xmlns="http://www.w3.org/2000/svg" width="600" height="300"><g transform="translate(30 45)">'+s+'</g></svg>',{font:{loadSystemFonts:false}}).render().pixels
 let x=600,y=300,r=0,b=0
 for(let i=0;i<180000;i++)if(pixels[4*i+3]){let u=i%600,v=Math.floor(i/600);x=Math.min(x,u);y=Math.min(y,v);r=Math.max(r,u);b=Math.max(b,v)}
 let w=r-x+1,h=b-y+1;x-=35;y-=50;w+=10;h+=10
 function svg(W,H){return '<svg xmlns="http://www.w3.org/2000/svg" width="'+W+'" height="'+H+'" viewBox="'+[x,y,w,h].join(' ')+'">'+s+'</svg>'}
 for(let [folder,W,H] of [['held_hd',220,100],['icons',512,256],['sprites',64,32]]){
 // Reserve a full transparent pixel at atlas scale, even on the longest silhouettes.
 const source=folder==='sprites'
  ? '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="32"><g transform="translate(1 1)">'+svg(62,30)+'</g></svg>'
  : svg(W,H)
 const data=new Resvg(source,{font:{loadSystemFonts:false}}).render().asPng()
 for(let id of [name,({ithaca_37:'shotgun',m79_thumper:'m79'})[name]].filter(Boolean))fs.writeFileSync('assets/weapons/'+folder+'/'+id+'.png',data)
 }
 sheet+='<g transform="translate('+((n%3)*510+15)+' '+(Math.floor(n/3)*250+10)+')"><text font-family="Arial" font-weight="bold" font-size="19" y="21" fill="#403929">'+title+'</text><g transform="translate(0 29)">'+svg(475,205)+'</g></g>';n++;s=''
}

function tube(x,end,y,r,bore=false,m=null){
 // All sections share a horizontal centreline. The left rim sits inside the end face.
 const a=Math.min(r*.50,16)
 const arc=(u,sign)=>'C'+[u+sign*a*1.35,y-r,u+sign*a*1.35,y+r,u,y+r]
 const side='M'+[x,y-r]+arc(x,-1)+'H'+end+'C'+[end-a*1.35,y+r,end-a*1.35,y-r,end,y-r]+'Z'
 const [base,light,dark]=mats[m??3]
 path(side,m!=null?base:bore?'#544d3d':'#3e3b32',3.6)
 const clip='tube'+seq++
 s+='<clipPath id="'+clip+'"><path d="'+side+'"/></clipPath><g clip-path="url(#'+clip+')">'
 line([x-a,y-r*.56,end,y-r*.56],r*.65,m!=null?light:bore?'#9e926c':'#79735c')
 line([x-a,y+r*.73,end,y+r*.73],r*.39,m!=null?dark:'#29261e')
 line([x-a,y-r*.36,end,y-r*.36],1.6,cream)
 if(bore&&end-x>31)vents(x+4,y+r*.55,2,9,Math.min(11,r*.8))
 s+='</g>';path(side,'none',3)
 function ring(rx,ry,c,w){
 s+='<ellipse cx="'+end+'" cy="'+y+'" rx="'+rx+'" ry="'+ry+'" fill="'+c+'" stroke="'+ink+'" stroke-width="'+w+'"/>'
 }
 ring(a,r,m!=null?dark:bore?'#d8bd86':'#655e4c',3)
 if(bore)ring(a*.61,r*.71,'#161410',0.3)
}
// A sleeve hides the middle of the shaft. Its shaft resumes at the centre of the end cap.
function pump(x,end,y,m){
 tube(x,end,y,15,false,m)
 for(let u=x+8;u<end-10;u+=12){
 const d=[u,y-10]+'q-6 10 0 20'
 line(d,5,mats[m][2]);line([u+2,y-9]+'q-5 9 0 18',2,mats[m][1])
 }
}
function assembly(x,y,r,end,w,outer,post=0){
 tube(x,x+10,y,r+2)
 tube(x+10,end,y,r)
 if(post)sight(post,y-r+1)
 tube(end,end+w,y,outer,true)
}

for(let short of [false,true]){
 let end=short?391:462
 if(short){barrel(63,77,102,18);plate([[61,68],[114,68],[114,92],[65,135],[54,135]],3);slot(67,77,39)}
 else plate([[14,65],[94,65],[151,77],[151,98],[14,137]],3)
 guard(190,104);grip(158,104,short?2:3)
 plate([[243,99],[284,99],[289,138],[302,159],[262,171],[249,148]],3)
 line('259 114l5 26 9 16',3,'#9b916a')
 layer(true,()=>{plate([[270,64],[end-51,72],[end-51,99],[270,107]],short?2:0)
 vents(293,92,short?4:9);assembly(end-46,80.5,6,end,short?47:29,10,end-35)})
 body(139,66,133,43)
 plate([[151,60],[173,28],[232,28],[258,60],[243,60],[226,40],[180,40],[167,60]],3,5)
 save(short?'xm177':'m16a1',short?'XM177 CAR-15':'M16A1')
}
stock(152,64);guard(183,104);grip(155,102)
path('M236 97L281 97Q284 147 339 160L318 201Q244 178 236 97Z','#443f33',6)
for(let i=0;i<3;i++)line([246+i*11,113]+'q8 '+(47-i*7)+' '+(64-i*4)+' '+(75-i*10),4,'#908264')
layer(true,()=>{plate([[265,60],[364,60],[364,95],[355,109],[265,106]],1);line("267 82H362",5,ink);line("269 86H360",2,cream);vents(297,100,4,12,8);tube(369,405,68,5);plate([[399,62],[409,62],[418,80],[404,80]],3,4);assembly(370,88,7,456,24,10,424)})
body(140,61,125,47);box(153,48,29,9)
save('ak47','AK-47')
// M1: continuous walnut stock and fore-end, with one shared barrel axis.
guard(153,111)
box(214,105,43,48,3,7);slot(220,137,31)
plate([[15,78],[89,78],[114,88],[138,88],[154,82],[338,82],[338,111],[158,111],[141,121],[120,116],[99,116],[17,144],[11,138]],1,9)
line('26 92H77L105 102H129',2.5,'#e6ae79');pin(32,123)
plate([[225,74],[327,74],[327,90],[225,90]],1,9)
line('249 94H320',2,'#d59462')
box(326,71,13,42,3,10)
body(135,70,105,33);box(144,56,22,12)
assembly(344,87,6,452,20,10,419)
save('m1_carbine','M1 Carbine')
for(let cut of [false,true]){
 let end=cut?324:456
 if(!cut)stock(152,69)
 let x=cut?86:142
 guard(x+(cut?40:20),108);if(cut)grip(96,107)
 layer(true,()=>{
 const start=x+122,stop=start+(cut?64:98)
 tube(x+109,start,97,6)
 pump(start,stop,97,cut?3:1)
 tube(stop,end-17,97,6)
 assembly(x+109,73,9,end,24,13)
 box(end-37,65,10,39,3,5);box(end-22,57,13,7,0,5)
 });body(x,67,103,44)
 save(cut?'tunnel_rat':'ithaca_37',cut?'Tunnel Rat':'Ithaca 37')
}
wire('147 80H42L20 146H113L161 105')
guard(176,107);grip(144,105,3);box(239,98,33,90,3);line('248 123v52',3,'#aba27d')
body(126,65,152,47);box(109,64,15,50,3,6);box(138,54,17,9)
assembly(284,82,8,365,22,12)
save('m3_grease_gun','M3 Grease Gun')
plate([[158,136],[189,136],[173,193],[142,193]],3,7);guard(195,101);grip(162,100,2)
body(85,59,172,46);layer(true,()=>{assembly(263,78,10,329,25,15);plate([[255,87],[304,87],[298,111],[258,111]],3,4);vents(264,104,3,10,9)})
box(91,41,20,16);box(240,41,14,16);tube(158,186,46,6)
save('uzi','UZI')
guard(149,114);grip(115,111)
plate([[95,70],[123,59],[197,59],[206,110],[132,123],[96,105]])
tube(204,266,93,5);assembly(203,74,13,285,22,16,254)
plate([[131,72],[140,59],[188,59],[197,72],[197,105],[186,118],[140,118],[131,105]],3)
for(let y of [71,89,106]){line([144,y]+'h39',10,ink);line([144,y-1]+'h37',4,'#9c916b')}
pin(111,93);box(99,51,17,15)
save('sw_model_10','S&amp;W Model 10')

for(let short of [false,true]){
 let x=short?69:155,end=short?286:383
 guard(x+35,118)
 if(short)grip(x+5,117);else stock(x,83)
 layer(true,()=>{tube(x+86,end,89,20);tube(end,end+26,89,25,true);plate([[x+86,94],[end-13,94],[end-18,116],[end-29,124],[x+91,124]],1,5);vents(x+99,115,short?6:8)})
 body(x,74,79,47);pin(x+14,86)
 if(!short)layer(true,()=>wire('264 69V25H295V69'))
 else layer(true,()=>box(190,56,36,13))
 save(short?'m79_thumper':'blooper_m79',short?'M79 Thumper':'M79 Blooper')
}
wire('401 90L459 155H476');wire('401 90L373 159H362')
stock(145,60,2);guard(182,104);grip(153,101,3)
layer(true,()=>{box(281,63,103,42,3);vents(296,84,6);slot(294,91,79);assembly(389,79,8,450,42,13,408)})
box(244,101,49,92,2,9);box(240,110,57,14,2,7)
slot(251,132,34);line('256 151v29',4,'#424129');line('280 151v29',4,'#424129');pin(268,173)
body(135,56,148,52);wire('187 47L207 20H268')
layer(true,()=>{
 line('218 91Q261 88 269 115',18,ink)
 for(const [x,y,a] of [[219,91,0],[232,91,-6],[245,93,-16],[257,99,-35],[265,110,-56]]){
 s+='<g transform="translate('+x+' '+y+') rotate('+a+')">'
 path('M-4 10V-6L0 -12L4 -6V10Z',gold,2.4);line('-2 5h4',2,'#91512b');s+='</g>'
 }
})
save('m60','M60')
line('386 7L197 80L386 166',5,ink);line('386 7L197 80L386 166',2,cream);
stock(156,74);guard(175,105);grip(144,103);barrel(184,75,212)
body(140,67,113,41,2)
plate([[303,80],[326,49],[367,5],[394,3],[379,36],[342,80],[380,136],[395,171],[365,165],[320,112]],1)
pin(337,99);wire('254 80H417');path('M402 67L449 80L402 94Z','#cdb27c',4)

save('crossbow','Crossbow')
for(let x of [100,274]){wire([x,112]+'l-23 62');wire([x,112]+'l25 62');box(x-12,32,28,23,3)}
plate([[49,65],[134,54],[239,54],[324,65],[324,144],[239,132],[134,132],[49,144]],2,17)
path("M104 79L112 72H256L264 79V115L256 122H112L104 115Z","#505331",4);slot(128,82,113);vents(159,112,5);pin(68,86);pin(307,86)
save('claymore','M18A1 Claymore')
guard(155,120);grip(125,115,3);box(24,72,133,40,3)
// Rail and aperture use one projected centre (y=92).
layer(false,()=>{box(210,66,201,64,3,12);line("259 92H404",10,gold)})
for(let i=0;i<4;i++)box(267+i*35,61,13,74,0,10)
body(100,61,150,62);box(123,44,104,15,3);vents(167,104,5)
box(401,61,32,74,0,12)
tube(439,456,92,23)
tube(456,483,92,29,true)
save('railgun','Railgun')
guard(250,123);grip(219,121,3)
plate([[211,56],[221,38],[251,38],[261,56]],3,6)
tube(188,201,31,14,false,3);tube(201,280,31,11)
tube(32,419,87,39,false,2)
// Wrap bands around the continuous tube without drawing solid end caps.
function band(x,w,r,m){
 const d='M'+[x,87-r]+'h'+w+'c-20 0 -20 '+2*r+' 0 '+2*r+'h-'+w+'c-20 0 -20 -'+2*r+' 0 -'+2*r+'Z'
 path(d,mats[m][0],4)
 const id='band'+x
 s+='<clipPath id="'+id+'"><path d="'+d+'"/></clipPath><g clip-path="url(#'+id+')">'
 line([x-18,65,x+w,65],24,mats[m][1]);line([x-18,73,x+w,73],2,cream)
 line([x-18,117,x+w,117],16,mats[m][2]);s+='</g>';path(d,'none',3)
}
band(32,38,45,3)
band(114,21,40,4)
band(360,25,43,3)
tube(419,460,87,45,true)
slot(173,82,141);vents(185,114,4,13,13);pin(298,107)
save('rocket','Rocket launcher')
fs.writeFileSync(process.argv[2]||'arsenal.png',new Resvg('<svg xmlns="http://www.w3.org/2000/svg" width="1530" height="1500"><rect width="100%" height="100%" fill="#d2cfb9"/>'+sheet+'</svg>').render().asPng())
