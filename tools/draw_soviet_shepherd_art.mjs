import fs from 'node:fs';
const W=76,H=58, COLS=11,ROWS=5;
const VIEWS=[0,Math.PI/4,Math.PI/2,-Math.PI/4,-Math.PI/2];
const add=(a,b)=>a.map((v,i)=>v+b[i]), sub=(a,b)=>a.map((v,i)=>v-b[i]), mul=(a,s)=>a.map(v=>v*s);
const dot=(a,b)=>a.reduce((s,v,i)=>s+v*b[i],0),cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
const norm=a=>mul(a,1/Math.max(1e-8,Math.hypot(...a)));
const mix=(a,b,t)=>a.map((v,i)=>v*(1-t)+b[i]*t);
const ink='#13110d';
const palettes=[
{tan:'#b68b53',dark:'#39362a',light:'#d7b172',cream:'#ccaa76',nose:'#24231c',collar:'#586044',inner:'#9e7550'},
{tan:'#c29966',dark:'#292820',light:'#e0bd85',cream:'#d4b68b',nose:'#28251e',collar:'#6e583c',inner:'#93714e'}];
function tone(hex,k){const v=hex.match(/../g).slice(1);const raw=[1,3,5].map(i=>parseInt(hex.slice(i,i+2),16));return '#'+raw.map(n=>Math.round(Math.max(0,Math.min(255,n*k))).toString(16).padStart(2,'0')).join('')}
function frame(yaw,frameNo,coat){
 const c=palettes[coat], idle=frameNo<0, alert=frameNo>=8, a=idle||alert?0:frameNo*Math.PI/4, faces=[];
 const rot=p=>[p[0]*Math.cos(yaw)-p[1]*Math.sin(yaw),p[0]*Math.sin(yaw)+p[1]*Math.cos(yaw),p[2]];
 const proj=p=>{const v=rot(p);return [W/2+v[0],H-10+v[1]*.50-v[2]*.866]};
 const depth=p=>{const v=rot(p);return v[1]*.866+v[2]*.5};
 function face(points,mat,detail=false,both=false){
  let n=norm(cross(sub(points[1],points[0]),sub(points[2],points[0]))),rn=rot(n);
  if(!both&&dot(rn,[0,.866,.5])<.001)return;
  let lit=Math.max(.0,dot(rn,norm([-.52,-.65,.91])));
  let k=detail?1:.85+lit*.24+Math.max(0,rn[2])*.11;
  let d=points.reduce((s,p)=>s+depth(p),0)/points.length;
  faces.push({points:points.map(proj),d,fill:tone(mat,k),detail,both});
 }
 function rings(sections,colorFor,n=8){
  let rr=sections.map(([x,cy,cz,ry,rz])=>Array.from({length:n},(_,i)=>{let t=2*Math.PI*i/n;return [x,cy+ry*Math.cos(t),cz+rz*Math.sin(t)]}));
  for(let i=0;i<rr.length-1;i++)for(let k=0;k<n;k++){let j=(k+1)%n;face([rr[i][k],rr[i][j],rr[i+1][j],rr[i+1][k]],colorFor(i,k));}
  face(rr[0].slice().reverse(),colorFor(0,0));face(rr.at(-1),colorFor(rr.length-2,0));
 }
 function tube(start,end,r0,r1,mat,n=6){
  const t=norm(sub(end,start));let e=norm(cross(t,[0,0,1]));if(Math.hypot(...e)<.1)e=[0,1,0];let f=norm(cross(t,e));
  const ring=(p,r)=>Array.from({length:n},(_,i)=>{let a=2*Math.PI*i/n;return add(p,add(mul(e,r[0]*Math.cos(a)),mul(f,r[1]*Math.sin(a))))});
  let rA=ring(start,r0),rB=ring(end,r1);for(let i=0;i<n;i++){let j=(i+1)%n;face([rA[i],rA[j],rB[j],rB[i]],mat);}
  face(rA.slice().reverse(),mat);face(rB,mat);
 }
 const bend=alert?(frameNo==8?1.8:.85):0;
 const bounce=(1-Math.cos(a*2))*.29-bend;
 // Tail emerges from the rump, broad at its root and narrowing into a dark tip.
 let tail=[[-13,0,17+bounce],[-18,Math.sin(a)*.5,15+bounce],[-24,Math.sin(a)*1.5,10],[-29,Math.sin(a+1)*1.6,7],[-31,Math.sin(a+1)*1.6,7.5]];
 for(let i=0;i<tail.length-1;i++)tube(tail[i],tail[i+1],[2.5-i*.45,2.1-i*.4],[2.05-i*.45,1.7-i*.35],i<2?c.dark:c.tan);
 // Four independent anatomical limbs, opposite diagonal pairs share a trot phase.
 for(let rear of [false,true])for(let sign of [-1,1]){
  const phase=a+((rear===(sign>0))?Math.PI:0), stride=alert?(rear?-bend*1.6:bend*1.8):idle?0:Math.sin(phase)*4.2,lift=idle||alert?0:Math.max(0,Math.cos(phase)-.25)*3.1;
  let x=rear?-12:6, y=sign*(rear?3.5:4.15);
  let hip=[x,y,(rear?14.1:15.5)+bounce],knee=[x+(rear?2.7:-.75)+stride*.32,y+sign*.2,(rear?8.3:8.6)+lift*.42],hock=[x+(rear?-2.8:.2)+stride*.61,y+sign*.15,4.0+lift*.75],paw=[x+stride+1.1,y,1.8+lift];
  tube(hip,knee,[rear?3.0:2.55,2.05],[1.7,1.8],rear?c.tan:c.light);
  tube(knee,hock,[1.7,1.75],[1.1,1.25],c.tan);
  tube(hock,paw,[1.1,1.25],[1.1,1.05],c.tan);
  rings([[paw[0]-1.5,y,paw[2],1.2,1.05],[paw[0]+1.7,y,paw[2]-.1,1.5,.9]],()=>c.dark,6);
 }
 // Faceted abdomen, shoulder and croup. Saddle coloration follows actual top/upper side planes.
 rings([[-14,0,13.4+bounce,3.8,4.3],[-10,0,13.9+bounce,4.7,5.1],[-3,0,13.4+bounce,4.9,5.4],[5,0,13.2+bounce,5.7,6.6],[10,0,14.4+bounce,4.8,5.4]],
 (i,k)=>k<4?(k===0||k===3?c.tan:c.dark):(k===4||k===7?c.tan:c.cream));
 // Shoulder ruff and rising neck, angled into the head.
 rings([[6.7,0,13.8+bounce,5.25,5.8],[10.5,0,17.4+bounce,4.8,6.5],[14.5,0,20.7+bounce,3.8,4.5]],
 (i,k)=>k===1||k===2?c.dark:k>3?c.cream:c.tan);
 // Collar is a visual leather/cloth accent, not an oversized accessory.
 rings([[11.1,0,18.3+bounce,4.7,5.1],[12.35,0,19.15+bounce,4.5,4.8]],()=>c.collar);
 // Head wedge, muzzle and dark nose. Black saddle ends at brow and ears.
 rings([[13,0,21.8+bounce,3.6,4.0],[17,0,22.0+bounce,4.35,4.2],[20.7,0,20.9+bounce,3.3,3.35],[23.8,0,19.55+bounce,2.5,2.25]],
 (i,k)=>i===2?(k<4?c.dark:c.cream):(k===1||k===2?c.dark:k>=4?c.cream:c.tan));
 rings([[23.1,0,19.4+bounce,2.5,2.05],[26.4,0,19.1+bounce,1.9,1.65]],(i,k)=>k<4?c.nose:c.cream,8);
 rings([[26.2,0,19.4+bounce,1.95,1.45],[27.2,0,19.4+bounce,1.55,1.1]],()=>c.nose,6);
 // Upright pointed ears with dark back and muted warm inner plane.
 for(let side of [-1,1]){
  let s=side, e0=[14.0,s*3.5,25+bounce],e1=[18.4,s*3.7,25.2+bounce],e2=[15.4,s*6.2,32.4+bounce],e3=[13.8,s*4.9,25.0+bounce];
  face([e0,e1,e2],c.dark,false,true);
  face([e1,e3,e2],c.dark,false,true);
  face([[15.15,s*3.9,25.8+bounce],[17.45,s*3.9,26.0+bounce],[15.4,s*5.65,30.8+bounce]],c.inner,true,true);
 }
 // Eyes sit in the visible face planes; tiny cream brow and dark ink.
 for(let side of [-1,1]){
  let y=side*3.9;
  face([[18.25,y,23+bounce],[19.9,y*.94,22.7+bounce],[20.05,y*.93,21.55+bounce],[18.4,y,21.75+bounce]],c.nose,true,true);
  face([[17.8,y,23.8+bounce],[19.3,y*.97,23.9+bounce],[19.7,y*.95,23.45+bounce],[18.0,y,23.35+bounce]],c.light,true,true);
 }
 // Front-facing brow and eye accents on the broad face, plus warm shoulder edge.
 for(let side of [-1,1]){
  const sy=side;
  face([[20.35,sy*1.95,23.1+bounce],[20.7,sy*3.05,22.7+bounce],[20.85,sy*2.9,21.65+bounce],[20.7,sy*1.95,21.85+bounce]],c.nose,true,true);
  face([[20.05,sy*1.8,24.0+bounce],[20.4,sy*3.05,23.7+bounce],[20.5,sy*2.98,23.25+bounce],[20.2,sy*1.8,23.55+bounce]],c.light,true,true);
  face([[-9,sy*4.1,16.3+bounce],[-4,sy*4.5,16.7+bounce],[-2.2,sy*4.7,16.1+bounce],[-7.5,sy*4.2,15.95+bounce]],c.light,true,true);
 }
 faces.sort((f,g)=>f.d-g.d);
 const polygon=(f,stroke,width)=>'<polygon points="'+f.points.map(p=>p.map(x=>x.toFixed(2)).join(',')).join(' ')+'" fill="'+f.fill+'" stroke="'+stroke+'" stroke-width="'+width+'" stroke-linejoin="round"/>';
 // Native style: solid ink silhouette, not soft gradient/plastic shading.
 let outline=faces.filter(f=>!f.detail).map(f=>polygon({...f,fill:ink},ink,2.4)).join('');
 let fill=faces.map(f=>polygon(f,'none',0)).join('');
 let details='';
 const line=(list,col,width)=>'<polyline points="'+list.map(proj).map(p=>p.map(x=>x.toFixed(2)).join(',')).join(' ')+'" fill="none" stroke="'+col+'" stroke-width="'+width+'" stroke-linecap="round" stroke-linejoin="round"/>';
 // Hand-placed ink/glint accents aligned to each projected view, not a wireframe.
 if(Math.abs(yaw)<1.2){
  const side=1;
  details+=line([[19.4,side*3.1,19.5+bounce],[22.5,side*2.35,18.75+bounce],[25.1,side*1.95,19.05+bounce]],ink,.72);
  details+=line([[12.1,side*4.3,21.5+bounce],[12.35,side*4.6,18.9+bounce],[12.45,side*3.95,15.9+bounce]],'#363c2c',1.0);
  details+=line([[-10.6,side*4.3,16.9+bounce],[-6.3,side*4.55,17.45+bounce],[-1.9,side*4.6,17.35+bounce]],'#b49b69',.65);
  if(yaw>=0){
   const e=proj([18.95,3.8,22.95+bounce]);
   details+='<path d="M'+(e[0]-.9).toFixed(2)+' '+(e[1]-.65).toFixed(2)+' l1.55 .35 -.2 1.25 -1.2 -.1Z" fill="'+ink+'"/>';
  }
 }
 if(yaw>1.2){
  // The head is deliberately legible in the top-down frontal pose, like
  // Black Lotus's broadened native character head silhouettes.
  const [x,y]=proj([19.5,0,22.0+bounce]);
  const pp=(points,fill,stroke=ink,sw=.75)=>'<polygon points="'+points.map(p=>(p[0]+x).toFixed(2)+','+(p[1]+y).toFixed(2)).join(' ')+'" fill="'+fill+'" stroke="'+stroke+'" stroke-width="'+sw+'" stroke-linejoin="round"/>';
  details+=pp([[-5.1,-3.7],[-7.6,-11.1],[-1.9,-5.7]],c.dark);
  details+=pp([[5.1,-3.7],[7.6,-11.1],[1.9,-5.7]],c.dark);
  details+=pp([[-5.3,-4.5],[-3.4,-5.2],[3.4,-5.2],[5.3,-4.5],[5.4,1.2],[2.5,4.0],[-2.5,4.0],[-5.4,1.2]],c.tan);
  details+=pp([[-3.4,-5.2],[3.4,-5.2],[4.2,-2.8],[1.8,.7],[-1.8,.7],[-4.2,-2.8]],c.dark,'none',0);
  details+=pp([[-2.5,2.5],[2.5,2.5],[2.1,5.3],[-2.1,5.3]],c.nose,ink,.65);
  for(let side of [-1,1]){
   let xx=side*3.1;
   details+=pp([[xx-.85,-.75],[xx+.85,-.75],[xx+.85,.75],[xx-.85,.75]],ink,'none',0);
   details+=pp([[xx-.9,-1.7],[xx+.9,-1.65],[xx+.55,-1.1],[xx-.65,-1.15]],c.light,'none',0);
  }
 }
 return outline+fill+details;
}
function atlas(coat){
 let g='';
 for(let row=0;row<ROWS;row++)for(let col=0;col<COLS;col++)g+='<g transform="translate('+col*W+' '+row*H+')">'+frame(VIEWS[row],col-1,coat)+'</g>';
 return '<svg xmlns="http://www.w3.org/2000/svg" width="'+(W*COLS*3)+'" height="'+(H*ROWS*3)+'" viewBox="0 0 '+W*COLS+' '+H*ROWS+'">'+g+'</svg>';
}
let out=process.argv[2]||'/tmp/dog_art';
fs.mkdirSync(out,{recursive:true});
for(let c=0;c<2;c++)fs.writeFileSync(out+'/shepherd_'+c+'.svg',atlas(c));
let board='<svg xmlns="http://www.w3.org/2000/svg" width="1040" height="520" viewBox="0 0 520 260"><rect width="520" height="260" fill="#746744"/>';
for(let row=0;row<2;row++)for(let view=0;view<5;view++)board+='<g transform="translate('+(view*102+5)+' '+(row*108+16)+') scale(1.3)">'+frame(VIEWS[view],-1,row)+'</g>';
board+='</svg>';fs.writeFileSync(out+'/sheet.svg',board);
