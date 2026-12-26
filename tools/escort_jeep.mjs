// Orthographic escort jeep. Run node tools/escort_jeep.mjs from project root.
import {writeFileSync} from "node:fs"
const tau=2*Math.PI, {sin,cos}=Math
const black="#15130f", green="#716e40", shade="#4b4b2d", light="#a39a5d", edge="#f6d8a3", rubber="#302c26"
const size=144
// Optional bake for the drivable jeep. The original escort sheets below
// retain their previous layout. Only the painted wheels become separate.
const motionDir=process.argv.includes('--drive-motion')?process.argv[process.argv.indexOf('--drive-motion')+1]:null
const partsDir=process.argv.includes('--drive-parts')?process.argv[process.argv.indexOf('--drive-parts')+1]:null
const motion=Boolean(motionDir||partsDir)
let layer, svg='<svg xmlns="http://www.w3.org/2000/svg" width="2304" height="2304" viewBox="0 0 1152 1152"><g stroke-linejoin="round" stroke-linecap="round">\n'
// Axial elevations: widen the track and expose the tread below the bumpers.
function axial(front,phase){
  const p=(d,f,w=2)=>svg+='<path d="M'+d+'" fill="'+f+'" stroke="'+black+'" stroke-width="'+w+'"/>\n'
  const l=(d,k=black,w=1.5)=>svg+='<path d="M'+d+'" fill="none" stroke="'+k+'" stroke-width="'+w+'"/>\n'
  const circle=(x,y,r,f,w=1.8)=>svg+='<circle cx="'+x+'" cy="'+y+'" r="'+r+'" fill="'+f+'" stroke="'+black+'" stroke-width="'+w+'"/>\n'
  if(layer==='seat'||layer==='trim')return
  if(layer==='back'){
    p('45 40h54v44H45z','#3d3828')
    if(!front){
      p('44 58l3-32h50l3 32z',green)
      p('50 30h20v21H48zM74 30h20l2 21H74z','#847659')
      l('49 27h46M52 44l12-12m-5 15 9-9m10 3 10-9',edge,2)
      p('47 49h50l9 23H38z','#463e2b')
    }
    return
  }
  if(!motion)for(const x of [37,93]){
    p(x+' 83h14v22l-2 3h-10l-2-3z',rubber)
    for(let i=0;i<4;i++){
      const y=86+i*5+(front?phase:7-phase)*.625
      if(y<106)l(x+2+' '+y+'l5 2 5-2','#786954',1.8)
    }
  }
  p('44 82h56v13H44z','#342f25')
  circle(72,94,5,'#3f392d')
  if(front){
    svg+='<g opacity=".17">'
    p('48 17h48l3 36H45z','#e6ce9c',0)
    svg+='</g>'
    l('45 52l2-35h50l2 35M72 17v35',black,3)
    l('48 18h48',edge,1)
    l('48 51h47',green,1)
    l('49 23l3-3m37 5 5-5',edge,1)
  }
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
    p('45 55l-10 19v13h74V74L99 55h-5l4 15H46l4-15z',green)
    p('43 69h58v23H43z',green)
    l('44 70h56',edge,2)
    for(const x of [45,93]){
      p(x+' 79h6v10h-6z','#9e3923')
      l(x+1+' 81h4','#ffb77c',2)
    }
    circle(72,79,13,rubber)
    for(let i=0;i<14;i++){
      const a=i*tau/14
      l((72+10*cos(a))+' '+(79+10*sin(a))+'l'+2*cos(a)+' '+2*sin(a),'#736249',1.8)
    }
    circle(72,79,7,green)
    circle(72,79,3,shade)
  }
  p('34 91h76v6H34z',green)
  l('36 92h72',edge)
  l('48 94h5m38 0h5')
}
function draw(heading,phase){
  if(!motion && layer!=="seat" && layer!=="tire" && (heading===2||heading===6))return axial(heading===2,phase)
  const a=heading*tau/8, c=cos(a), s=sin(a)
  function project([x,y,z]){
    return (layer==='tire'?[18+c*x-s*y,18+.50*(s*x+c*y)-.866*(z-14)]:[72+c*x-s*y,91+.50*(s*x+c*y)-.866*z]).map(v=>Math.round(v*10)/10).join(',')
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
    const sign=Math.sign(c)||1, treadHalf=layer==="tire"?4.8:6, near=y+sign*treadHalf, far=y-sign*treadHalf
    const point=(t,r,v)=>[x+r*sin(t),v,14+r*cos(t)]
    const spin=phase*tau/(layer==="tire"?72:48)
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
  if(layer==='tire')return wheel(0,0)
  function seat(index){
    const y=index%2===0?-21:2, x=index<2?-18:-48
    box(x,y,27,x+4,y+19,43,'#e1ba7e','#ac7949','#754b2f')
    const face=s<0?x:x+4
    for(let z=32;z<42;z+=5)line([[face,y+1,z],[face,y+18,z]],1,'#674329')
  }
  function windscreen(){
    if(partsDir){
      const glass=(y,z)=>[14-(z-40)*.22,y,z]
      const outline=[glass(-24,40),glass(24,40),glass(24,70),glass(-24,70),glass(-24,40)]
      // Same actual frame and tilted pane on every cell. Side projection
      // naturally narrows; the physical upright is never replaced by a
      // missing frame or an abrupt special-case front/rear drawing.
      const rear=Math.max(0,Math.min(1,-s/.40)),opacity=.17+.53*rear
      svg+='<g opacity="'+opacity.toFixed(3)+'">'
      path(outline,'#ab9b78',0);svg+='</g>'
      line(outline,2.4);line(outline,.8,green)
      line([glass(0,40),glass(0,70)],1.2)
      line([glass(-22,70),glass(22,70)],1.2,edge)
      for(const y of [-21,2])line([glass(y,62),glass(y+4,66)],1.3,edge)
      if(rear>.18){
        svg+='<g opacity="'+rear.toFixed(3)+'">'
        for(const y of [-21,1]){
          line([glass(y+2,46),glass(y+16,60)],2.8,edge)
          line([glass(y+9,45),glass(y+18,54)],1,edge)
        }
        svg+='</g>'
      }
      return
    }
    if(Math.abs(s)<.01){
      const y=c>0?23:-23
      path([[12,y,41],[8,y,69],[11,y,69],[16,y,41]],green)
      line([[10,y,63],[14,y,43]],1,edge)
      return
    }
    const glass=(y,z)=>[14-(z-40)*.22,y,z]
    if(s>0){
      svg+='<g opacity=".17">'
      path([glass(-24,40),glass(24,40),glass(24,70),glass(-24,70)],'#efd4a3',0)
      svg+='</g>'
      const frame=[glass(-24,40),glass(24,40),glass(24,70),glass(-24,70),glass(-24,40)]
      line(frame,2.4)
      line(frame,0.8,green)
      line([glass(0,40),glass(0,70)],1.2)
      line([glass(-22,70),glass(22,70)],1.2,edge)
      for(const y of [-21,2])line([glass(y,62),glass(y+4,66)],1.3,edge)
      return
    }
    path([glass(-24,40),glass(24,40),glass(24,70),glass(-24,70)],green,2.6)
    for(const y of [-21,1]){
      path([glass(y,43),glass(y+20,43),glass(y+20,67),glass(y,67)],'#ab9b78',1.5)
      line([glass(y+2,46),glass(y+16,60)],2.8,edge)
      line([glass(y+9,45),glass(y+18,54)],1,edge)
    }
    line([glass(-23,70),glass(23,70)],1.5,edge)
  }
  function hood(){
    box(12,-21,18,53,21,41,'#968e53',green,green)
    for(const y of [-10,10])line([[16,y,41],[50,y,41]],1.3,'#554c2b')
    line([[52,-20,41],[52,20,41]],2,edge)
    if(s>.01){
      for(let y=-10;y<=10;y+=3.3)line([[53,y,23],[53,y,37]],2.2)
      for(const y of [-16,16])path(ring(16,t=>[53,y+4*cos(t),33+5*sin(t)]),edge,2)
    }
    if(!partsDir)box(52,-28,15,58,28,21)
  }
  function panel(y){
    path([[-52,y,19],[15,y,19],[15,y,42],[8,y,42],[3,y,28],[-16,y,28],[-21,y,42],[-52,y,42]],green)
    line([[-51,y,41],[-22,y,41],[-16,y,27],[4,y,27]],1.5,edge)
    path(ring(10,t=>[-36+sin(t)*((Math.round(t*10/tau)%2)?3:7),y,36-cos(t)*((Math.round(t*10/tau)%2)?2:5)]),edge,0)
    box(-18,y-4,17,14,y+4,20)
  }
  function rear(){
    if(partsDir){
      function spare(){
        box(-57,-5,25,-52,5,39,shade,rubber,shade)
        const pt=(x,t)=>[x,13*cos(t),33+13*sin(t)]
        path(ring(20,t=>pt(-53,t)),rubber)
        for(let i=0;i<20;i++){
          const t=i*tau/20,u=(i+1)*tau/20
          path([pt(-53,t),pt(-53,u),pt(-61,u),pt(-61,t)],i%2?'#3f382b':'#302c26',.8)
        }
        path(ring(20,t=>pt(-61,t)),rubber)
        if(s<0.){
          path(ring(20,t=>[-61,8*cos(t),33+8*sin(t)]),green)
          path(ring(12,t=>[-61,3*cos(t),33+3*sin(t)]),shade)
        }
      }
      // A permanent volume, not a side-only rectangle. From the front,
      // rear metal naturally occludes the farther rubber faces.
      if(s>=0)spare()
      box(-53,-24,18,-49,24,42)
      if(s<0.){
        for(const y of [-19,19])box(-55,y-3,24,-53,y+3,31,'#e19758','#a44029')
        spare()
      }
      return
    }
    box(-53,-24,18,-49,24,42)
    if(s<-.01){
      for(const y of [-19,19]){
        box(-55,y-3,24,-53,y+3,31,'#e19758','#a44029')
      }
      if(motion){
        // Cosmetic spare-wheel silhouette: the two painted rubber faces
        // are joined by contiguous inked side facets. A small dark panel
        // attaches the rear artwork to the existing body in edge views.
        box(-57,-5,25,-52,5,39,shade,rubber,shade)
        const pt=(x,t)=>[x,13*cos(t),33+13*sin(t)]
        path(ring(20,t=>pt(-53,t)),rubber)
        for(let i=0;i<20;i++){
          const t=i*tau/20,u=(i+1)*tau/20
          path([pt(-53,t),pt(-53,u),pt(-61,u),pt(-61,t)],i%2?'#3f382b':'#302c26',.8)
        }
        path(ring(20,t=>pt(-61,t)),rubber)
      }else{
        for(const x of [-53,-61])path(ring(20,t=>[x,13*cos(t),33+13*sin(t)]),rubber)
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
  // The mobile jeep can render independent physical surfaces. The old
  // escort atlas and approved legacy vehicle are not altered.
  if(partsDir){
    if(layer==='floor')return box(-50,-22,13,51,22,22,'#544b34','#353126','#373224')
    if(layer==='cushions'){
      box(-47,-20,23,-25,20,29,'#bf905a','#94653d')
      box(-17,-20,22,6,20,28,'#bf905a','#94653d');return
    }
    if(layer==='left_side')return panel(-23)
    if(layer==='right_side')return panel(23)
    if(layer==='windscreen')return windscreen()
    if(layer==='screen_post'){
      // Keep the solid near upright in the foreground through both side
      // seams. Outside the seam the complete glass frame owns the post.
      const opacity=1-Math.max(0,Math.min(1,(Math.abs(s)-.14)/.23))
      if(opacity<=0)return
      const y=c>0?24:-24,glass=(z)=>[14-(z-40)*.22,y,z]
      svg+='<g opacity="'+opacity.toFixed(3)+'">'
      line([glass(40),glass(70)],2.6)
      line([glass(40),glass(70)],.85,edge)
      svg+='</g>';return
    }
    if(layer==='rear_body')return rear()
    if(layer==='bumper_front')return box(52,-28,15,58,28,21)
    if(layer==='hood'){
      hood()
      if(Math.abs(s)<.01){
        const y=c>=0?21:-21
        for(let i=0;i<5;i++)line([[21+i*4,y,33],[21+i*4,y,38]],1.6)
        line([[15,y,40],[52,y,40]],1.6,edge)
      }
      return
    }
    if(layer.startsWith('fender_')){
      const i=Number(layer.at(-1)),x=i<2?-32:33,y=i%2===0?-31:31
      // A real side rim on the painted arch clarifies its connection to
      // this specific wheel instead of the flat isolated top plate.
      const sign=Math.sign(y),shape=[[-21,23],[-15,31],[15,31],[21,23]]
      const rimY=sign*c>0?y:sign*19
      for(let j=0;j<3;j++){
        const [u,z]=shape[j],[v,Z]=shape[j+1]
        path([[x+u,rimY,z-2.2],[x+v,rimY,Z-2.2],[x+v,rimY,Z],[x+u,rimY,z]],green,1.3)
      }
      return fender(x,y)
    }
  }
  const near=c>=0?1:-1
  const axles=s>0?[-32,33]:[33,-32]
  if(layer==='seat')return seat(phase)
  if(layer==='trim'){for(const x of axles)fender(x,near*31);return}
  if(layer==='back'){
  if(!motion)for(const x of axles)wheel(x,-near*24)
  box(-50,-22,13,51,22,22,'#544b34','#353126','#373224')
  if(s>=0)rear()
  panel(-near*23)
  for(const x of axles)fender(x,-near*31)
  if(s<-.01){hood();windscreen()}
  box(-47,-20,23,-25,20,29,'#bf905a','#94653d')
  box(-17,-20,22,6,20,28,'#bf905a','#94653d')
  return
  }
  if(s>=-.01){windscreen();hood()}
  if(Math.abs(s)<.01){
    const y=near*21
    for(let i=0;i<5;i++)line([[21+i*4,y,33],[21+i*4,y,38]],1.6)
    line([[15,y,40],[52,y,40]],1.6,edge)
    box(-58,-10,24,-53,10,46,rubber,rubber,rubber)
  }
  if(Math.abs(c)>.01)panel(near*23)
  if(s<-.01)rear()
  if(!motion)for(const x of axles){
    wheel(x,near*24)
    fender(x,near*31)
  }
}
// Rows are headings. Moving layers use wheel phases, seat columns use slot indices.
const header=svg
if(!motion)for(const [name,part,columns] of [['jeep','front',8],['jeep_base','back',8],['jeep_seats','seat',4]]){
  layer=part
  svg=header.replace('width="2304"','width="'+columns*288+'"').replace('0 0 1152','0 0 '+columns*size)
  for(let h=0;h<8;h++)for(let f=0;f<columns;f++){
    svg+='<g transform="translate('+f*size+' '+h*size+')">\n'
    draw(h,f)
    svg+='</g>\n'
  }
  writeFileSync('assets/missions/'+name+'.svg',svg+'</g></svg>\n')
}

if(motionDir){
  for(const [name,part,dirs,phases,cols,tile] of [
    ['body_base','back',64,1,8,144],['body_front','front',64,1,8,144],
    ['arches','trim',64,1,8,144],['seats','seat',64,4,16,144],['tires','tire',48,12,24,36]]){
    const sw=cols*tile,sh=Math.ceil(dirs*phases/cols)*tile
    layer=part
    svg='<svg xmlns="http://www.w3.org/2000/svg" width="'+(sw*2)+'" height="'+(sh*2)+'" viewBox="0 0 '+sw+' '+sh+'"><g stroke-linejoin="round" stroke-linecap="round">\n'
    for(let i=0;i<dirs*phases;i++){
      const d=Math.floor(i/phases)*8/dirs,k=i%phases
      svg+='<g transform="translate('+((i%cols)*tile)+' '+(Math.floor(i/cols)*tile)+')">\n';draw(d,k);svg+='</g>\n'
    }
    writeFileSync(motionDir+'/'+name+'.svg',svg+'</g></svg>\n')
  }
}

if(partsDir){
  for(const name of ['floor','cushions','left_side','right_side','hood','bumper_front','windscreen','screen_post','rear_body','fender_0','fender_1','fender_2','fender_3']){
    layer=name;svg=header
    for(let i=0;i<64;i++){
      svg+='<g transform="translate('+((i%8)*144)+' '+(Math.floor(i/8)*144)+')">\n'
      draw(i/8,0);svg+='</g>\n'
    }
    writeFileSync(partsDir+'/'+name+'.svg',svg+'</g></svg>\n')
  }
}
