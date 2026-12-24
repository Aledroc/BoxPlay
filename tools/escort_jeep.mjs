// Orthographic escort jeep. Run node tools/escort_jeep.mjs from project root.
import {writeFileSync} from "node:fs"
const tau=2*Math.PI, {sin,cos}=Math
const black="#15130f", green="#716e40", shade="#4b4b2d", light="#a39a5d", edge="#f6d8a3", rubber="#302c26"
const size=144
let svg='<svg xmlns="http://www.w3.org/2000/svg" width="2304" height="2304" viewBox="0 0 1152 1152"><g stroke-linejoin="round" stroke-linecap="round">\n'
// Axial elevations: widen the track and expose the tread below the bumpers.
function axial(front,phase){
  const p=(d,f,w=2)=>svg+='<path d="M'+d+'" fill="'+f+'" stroke="'+black+'" stroke-width="'+w+'"/>\n'
  const l=(d,k=black,w=1.5)=>svg+='<path d="M'+d+'" fill="none" stroke="'+k+'" stroke-width="'+w+'"/>\n'
  const circle=(x,y,r,f,w=1.8)=>svg+='<circle cx="'+x+'" cy="'+y+'" r="'+r+'" fill="'+f+'" stroke="'+black+'" stroke-width="'+w+'"/>\n'
  for(const x of [37,93]){
    p(x+' 83h14v22l-2 3h-10l-2-3z',rubber)
    for(let i=0;i<4;i++){
      const y=86+i*5+(front?phase:7-phase)*.625
      if(y<106)l(x+2+' '+y+'l5 2 5-2','#786954',1.8)
    }
  }
  p('44 82h56v13H44z','#342f25')
  circle(72,94,5,'#3f392d')
  p('44 58l3-32h50l3 32z',green)
  p('50 30h20v21H48zM74 30h20l2 21H74z',front?'#ae9977':'#847659')
  l('49 27h46M52 44l12-12m-5 15 9-9m10 3 10-9',edge,2)
  l('45 51l-5-6m59 6 5-6')
  for(const x of [37,101])p(x+' 39h6v8h-6z',green)
  if(front){
    p('46 52h52l-2 23H48z',light)
    l('48 54h48M50 71h44',edge,2)
    l('59 56l-1 13m27-13 1 13','#716239')
    p('47 73h50v19H47z',green)
    for(let x=62;x<=82;x+=3.3)l(x+' 77v12',black,2.1)
    for(const x of [54,90]){
      circle(x,81,5.6,'#3f3827')
      circle(x,81,4,edge,.8)
      circle(x,88,1.3,'#da913e',.7)
    }
    p('46 62l-10 4-4 14h15V73zM98 62l10 4 4 14H97v-7z',green)
    l('34 77h11m54 0h11',edge,2)
  }else{
    p('47 49h50l9 23H38z','#463e2b')
    for(const x of [50,74]){
      p(x+' 64v-16l3-3h14l3 3v16z','#a77748')
      l(x+3+' 48h14',edge)
      l(x+2+' 53h16m-16 5h16','#674329')
    }
    p('45 55l-10 19v13h74V74L99 55h-5l4 15H46l4-15z',green)
    p('43 69h58v23H43z',green)
    l('44 70h56',edge,2)
    for(const x of [45,93]){
      p(x+' 79h6v10h-6z','#9e3923')
      l(x+1+' 81h4','#ffb77c',2)
    }
    circle(72,76,16,rubber)
    for(let i=0;i<14;i++){
      const a=i*tau/14
      l((72+12*cos(a))+' '+(76+12*sin(a))+'l'+2*cos(a)+' '+2*sin(a),'#736249',1.8)
    }
    circle(72,76,9,green)
    circle(72,76,4,shade)
  }
  p('34 91h76v6H34z',green)
  l('36 92h72',edge)
  l('48 94h5m38 0h5')
}
function draw(heading,phase){
  if(heading===2||heading===6)return axial(heading===2,phase)
  const a=heading*tau/8, c=cos(a), s=sin(a)
  function project([x,y,z]){
    return [72+c*x-s*y,91+.50*(s*x+c*y)-.866*z].map(v=>Math.round(v*10)/10).join(',')
  }
  function path(points,fill='none',w=1.8,color=black){
    svg+='<path d="M'+points.map(project).join(' ')+(fill==='none'?'':'Z')+'" fill="'+fill+'" stroke="'+(w?color:'none')+'" stroke-width="'+w+'"/>\n'
  }
  const line=(pts,w=1.5,color=black)=>path(pts,'none',w,color)
  function box(x,y,z,X,Y,Z,top=light,front=green,side=shade){
    const u=s>0?X:x,v=c>0?Y:y
    if(Math.abs(s)>.01)path([[u,y,z],[u,Y,z],[u,Y,Z],[u,y,Z]],front)
    if(Math.abs(c)>.01)path([[x,v,z],[X,v,z],[X,v,Z],[x,v,Z]],side)
    path([[x,y,Z],[X,y,Z],[X,Y,Z],[x,Y,Z]],top)
    line([[x,v,Z],[X,v,Z]],1.2,edge)
  }
  const ring=(n,point)=>Array.from({length:n},(_,i)=>point(i*tau/n))
  function wheel(x,y){
    const sign=Math.sign(c)||1, near=y+sign*6, far=y-sign*6
    const point=(t,r,v)=>[x+r*sin(t),v,14+r*cos(t)]
    const spin=phase*tau/48
    const disc=(r,v,color,w)=>path(ring(24,t=>point(t,r,v)),color,w)
    disc(14,far,rubber,2)
    for(let i=0;i<12;i++){
      const t=i*tau/12+spin,b=t+tau/12
      if(s*.5*sin((b+t)/2)+.866*cos((b+t)/2)<-.15)continue
      path([point(t,14,far),point(b,14,far),point(b,14,near),point(t,14,near)],i%2?'#50483d':'#3b352f',.75)
    }
    if(Math.abs(c)<.01)return
    disc(14,near,rubber,2)
    for(let i=0;i<12;i++){
      const t=i*tau/12+spin
      line([point(t,11,near),point(t,13,near)],1.8,'#665b4c')
    }
    disc(9,near,green,1.8)
    disc(6.7,near,shade,1)
    for(let i=0;i<6;i++){
      const t=i*tau/6+spin
      line([point(t,3,near),point(t,6,near)],1.7,light)
    }
    disc(3,near,'#837748',1)
  }
  function seat(y){
    box(-18,y,23,6,y+17,28,'#cca06b','#986f4a','#775335')
    box(-19,y,26,-14,y+17,45,'#dab57f','#af8054','#775335')
    for(let z=31;z<44;z+=5)line([[-14,y,z],[-14,y+17,z]],1,'#563c29')
  }
  function windscreen(){
    if(Math.abs(s)<.01){path([[11,23,41],[7,23,65],[11,23,65],[16,23,41],[16,-23,41],[11,-23,65],[7,-23,65],[11,-23,41]],green);return}
    const glass=(y,z)=>[14-(z-40)*.22,y,z]
    path([glass(-24,40),glass(24,40),glass(24,65),glass(-24,65)],green,2.6)
    for(const y of [-21,1]){
      path([glass(y,43),glass(y+20,43),glass(y+20,62),glass(y,62)],'#ab9b78',1.5)
      line([glass(y+2,46),glass(y+16,60)],2.8,edge)
      line([glass(y+9,45),glass(y+18,54)],1,edge)
    }
    line([glass(-23,65),glass(23,65)],1.5,edge)
  }
  function hood(){
    box(12,-21,18,53,21,41,'#968e53',green,green)
    for(const y of [-10,10])line([[16,y,41],[50,y,41]],1.3,'#554c2b')
    line([[52,-20,41],[52,20,41]],2,edge)
    if(s>.01){
      for(let y=-10;y<=10;y+=3.3)line([[53,y,23],[53,y,37]],2.2)
      for(const y of [-16,16])path(ring(16,t=>[53,y+4*cos(t),33+5*sin(t)]),edge,2)
    }
    box(52,-28,15,58,28,21)
  }
  function panel(y){
    path([[-52,y,19],[15,y,19],[15,y,42],[8,y,42],[3,y,28],[-16,y,28],[-21,y,42],[-52,y,42]],green)
    line([[-51,y,41],[-22,y,41],[-16,y,27],[4,y,27]],1.5,edge)
    path(ring(10,t=>[-36+sin(t*2)*7,y,36+cos(t*2)*5]).filter((_,i)=>i%2===0),edge,0)
    box(-18,y-4,17,14,y+4,20)
  }
  function rear(){
    box(-53,-24,18,-49,24,42)
    if(s<-.01){
      for(const y of [-19,19]){
        box(-55,y-3,24,-53,y+3,31,'#e19758','#a44029')
      }
      for(const x of [-53,-61]){
        path(ring(20,t=>[x,13*cos(t),33+13*sin(t)]),rubber)
      }
      path(ring(20,t=>[-61,8*cos(t),33+8*sin(t)]),green)
      path(ring(12,t=>[-61,3*cos(t),33+3*sin(t)]),shade)
    }
  }
  function fender(x,y){
    const sign=Math.sign(y)
    const shape=[[-21,23],[-15,31],[15,31],[21,23]]
    for(let i=0;i<3;i++){
      const [u,z]=shape[i],[v,Z]=shape[i+1]
      path([[x+u,y,z],[x+v,y,Z],[x+v,sign*19,Z],[x+u,sign*19,z]],light,1.6)
      line([[x+u,y,z],[x+v,y,Z]],1.5,edge)
    }
  }
  const near=c>=0?1:-1
  const axles=s>0?[-32,33]:[33,-32]
  for(const x of axles)wheel(x,-near*24)
  box(-50,-22,13,51,22,22,'#544b34','#353126','#373224')
  if(s>=0)rear()
  if(Math.abs(s)>.01)panel(-near*23)
  for(const x of axles)fender(x,-near*31)
  if(s<-.01){hood();windscreen()}
  box(-47,-20,23,-25,20,29,'#bf905a','#94653d')
  for(const y of (near>0?[-19,2]:[2,-19]))seat(y)
  if(s>=-.01){windscreen();hood()}
  if(Math.abs(c)>.01)panel(near*23)
  if(s<0)rear()
  for(const x of axles){
    wheel(x,near*24)
    fender(x,near*31)
  }
}
for(let h=0;h<8;h++)for(let f=0;f<8;f++){
  svg+='<g transform="translate('+f*size+' '+h*size+')">\n'
  draw(h,f)
  svg+='</g>\n'
}
writeFileSync('assets/missions/jeep.svg',svg+'</g></svg>\n')
