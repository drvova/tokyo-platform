import * as T from 'three'
import { PMREMGenerator, WebGPURenderer } from 'three/webgpu'
import { createAvatar } from './avatar'
import { batchScene } from './batch'
import { checkTextureSupport, readTexture } from './ktx'
import { loadSurfaces } from './surface'
import { lightMaterials, loadProbes } from './materials'
import { nose, trainSpeed } from './daylight'
import { dust } from './dust'
import { illuminate } from './illumination'
import { optics } from './optics'
import { ageMaps, breeze } from './patina'
import { buildModel, futureModel } from './model'
import { pondPlants } from './pond'
import { riverGrass } from './rivergrass'
import { shoals } from './fish'
import { windfall } from './windfall'
import { splash, waterMargin, waterSSR } from './waterline'
import { bodies, eras, loadRenderer, type Renderer } from './render'
import { buildTrain, runTrain } from './train'
import { print, suspendedDebris } from './lift'
import { sim } from './sim'
import { transit } from './transit'

// Compares the station in both years as drawn by Odin and by three.js.
const canvas=(id:string)=>document.querySelector<HTMLCanvasElement>('#'+id)!
const status=document.querySelector('#status')!
const {width,height}=canvas('odin')

async function loadStation(odin:Renderer) {
  await transit.load()
  const renderer=new WebGPURenderer({canvas:canvas('three'),reversedDepthBuffer:true})
  await renderer.init()
  // The film pass encodes its own output.
  renderer.outputColorSpace=T.LinearSRGBColorSpace
  checkTextureSupport(renderer)
  const weather=await ageMaps(loadSurfaces(readTexture))

  const hand=(model:T.Group,era:number,body:number)=>{
    model.updateMatrixWorld()
    const meshes=model.children.filter(o=>o instanceof T.Mesh)
    odin.castShadows(meshes.filter(o=>o.castShadow),era)
    odin.drawMeshes(meshes,body)
    odin.render_reflections(era,nose.value)
  }
  const raw=await buildModel()
  const model=await batchScene(raw)
  hand(model,eras.present,bodies.station)
  const ruins=await futureModel(raw)
  pondPlants(ruins)
  await riverGrass(ruins)
  hand(ruins,eras.future,bodies.ruins)
  const swim=shoals(ruins),fall=windfall(ruins)
  swim(0)
  fall(0)
  const train=await buildTrain()
  odin.drawMeshes(train.children.filter(o=>o instanceof T.Mesh),bodies.train)
  odin.floatDebris(print())

  const probes=await loadProbes()
  lightMaterials(model,probes)
  lightMaterials(ruins,await loadProbes(true),false,weather)
  lightMaterials(train,probes,true)
  const scene=new T.Scene()
  scene.add(model)
  const later=new T.Scene()
  later.add(ruins)
  const filter=new PMREMGenerator(renderer)
  const sun=await illuminate(scene,renderer,await readTexture('sunrise'),()=>{},filter,()=>{})
  const laterSun=await illuminate(later,renderer,await readTexture('summer'),()=>{},filter,()=>{},true)
  // Neither side has the train in its reflections.
  scene.add(train)
  const drift=dust(scene,sun),pollen=dust(later,laterSun)
  const showDebris=suspendedDebris(scene)
  const camera=new T.PerspectiveCamera(61,width/height,.045,420)
  camera.rotation.order='YXZ'
  camera.coordinateSystem=T.WebGPUCoordinateSystem
  ;(camera as unknown as {_reversedDepth:boolean})._reversedDepth=true
  camera.updateProjectionMatrix()
  // The capture's target is still bound.
  renderer.setRenderTarget(null)
  const avatar=createAvatar()
  await avatar.ready
  const film=optics(renderer,camera,{scene,sun},{scene:later,sun:laterSun},weather,avatar)
  film.resize(width,height,1)
  return {camera,train,avatar,render:(time:number,walking:number,dustTime:number)=>{
    showDebris()
    drift(dustTime)
    pollen(time)
    breeze.value=time
    swim(time)
    fall(time)
    camera.updateMatrixWorld()
    film.draw(time,walking)
  }}
}

// A WebGPU canvas can be read only in the task that drew it.
function pixels(id:string) {
  const copy=new OffscreenCanvas(width,height).getContext('2d',{willReadFrequently:true})!
  copy.drawImage(canvas(id),0,0)
  const {data}=copy.getImageData(0,0,width,height)
  // Both canvases are opaque. A lost device leaves them clear, and two clear
  // images would otherwise count as a perfect match.
  if(data[3]!==255)throw Error(`#${id} drew nothing`)
  return data
}

function report(error:unknown) {
  console.error(error)
  status.textContent=String(error)
}

try {
  const odin=await loadRenderer()
  odin.render_resize(width,height)
  const {camera,train,avatar,render}=await loadStation(odin)
  const sample=await fetch(import.meta.env.BASE_URL+'AvatarSample_L.vrm')
  await odin.loadAvatar(await sample.arrayBuffer())
  // `createAvatar` takes dropped files as well, for the other side.
  addEventListener('drop',e=>{
    const file=e.dataTransfer?.files[0]
    if(file)file.arrayBuffer().then(odin.loadAvatar).catch(report)
  })

  let time=0,drawn=0,dustTime=0,walking=0
  const draw=()=>{
    // The avatar walks on the spot, a step each half a second.
    const {steps}=sim
    steps.weight=1
    const dt=time-drawn
    drawn=time
    steps.cycle+=dt*2*Math.PI
    avatar.update(dt,time,steps,0)
    const {root,opacity}=avatar
    odin.moveAvatar({time,dt,position:root.position,yaw:root.rotation.y,crouch:0,steps,opacity,isCut:false})
    const {position:{x,y,z},rotation}=camera
    const {x:seconds,y:night,z:disk,w:crossingZ}=transit.field.value
    odin.render_eclipse(seconds,night,disk,crossingZ)
    const speed=transit.running?transit.velocity.value:0
    dustTime+=dt*(transit.running?speed/trainSpeed:1)
    odin.render_frame(x,y,z,rotation.y,rotation.x,camera.fov*Math.PI/180,time,walking,nose.value,speed,transit.age.value,dustTime)
    const ours=pixels('odin')
    render(time,walking,dustTime)
    walking=0
    const theirs=pixels('three')
    const difference=new ImageData(width,height)
    let worst=0,sum=0,changed=0
    for(let i=0;i<ours.length;i+=4){
      let most=0
      for(let j=i;j<i+3;j++){
        const d=Math.abs(ours[j]-theirs[j])
        difference.data[j]=d*32
        most=Math.max(most,d)
        sum+=d
      }
      difference.data[i+3]=255
      worst=Math.max(worst,most)
      if(most>1)changed++
    }
    canvas('difference').getContext('2d')!.putImageData(difference,0,0)
    status.textContent=`Mean difference ${(sum/(width*height*3)).toFixed(4)} of 255, worst ${worst}, `
      +`${(changed/(width*height)*100).toFixed(3)}% of pixels off by more than 1. `
      +(transit.age.value?`${2026+Math.round(transit.age.value*100)}`:transit.seconds<0?'No eclipse':`Eclipse at ${transit.seconds.toFixed(1)} s`)
  }

  camera.position.set(2.36,1.563,10.26)
  camera.rotation.set(-.17,.046,0)
  avatar.root.position.set(2.05,0,8.1)
  avatar.root.rotation.y=.5
  // Meeting the train sets off the eclipse, as on the site.
  const advance=(dt:number)=>{
    transit.advance(dt,camera.position.z,false)
    runTrain(train,transit.railSeconds)
  }
  sim.call.sim_restart()
  advance(0)
  // The site also has a frame to compare motion with before it shows any.
  draw()
  draw()

  let queued=false
  const redraw=()=>{
    if(queued)return
    queued=true
    requestAnimationFrame(()=>{
      queued=false
      try {draw()} catch(error) {report(error)}
    })
  }
  addEventListener('pointermove',e=>{
    if(!e.buttons)return
    camera.rotation.y+=e.movementX*.004
    camera.rotation.x=T.MathUtils.clamp(camera.rotation.x+e.movementY*.004,-1.5,1.5)
    time+=1/60
    redraw()
  })
  addEventListener('keydown',e=>{
    if(e.key==='q'||e.key==='e'){
      if(e.key==='q'){
        sim.call.sim_restart()
        transit.age.value=0
        advance(0)
      }else advance(.5)
      time+=.5
      redraw()
      return
    }
    if(e.key==='f'||e.key==='g'){
      transit.age.value=e.key==='f'?1-Math.round(transit.age.value):(transit.age.value+.125)%1.125
      time+=1/60
      redraw()
      return
    }
    if(e.key==='r'){
      waterSSR.value=!waterSSR.value
      odin.render_mirrors(!waterSSR.value)
      time+=1/60
      redraw()
      return
    }
    if(e.key==='v'){
      avatar.opacity=avatar.opacity===1?.5:avatar.opacity===.5?0:1
      time+=1/60
      redraw()
      return
    }
    if(e.key===' '){
      e.preventDefault()
      time+=1/60
      redraw()
      return
    }
    const step={w:[0,-1],s:[0,1],a:[-1,0],d:[1,0]}[e.key]
    if(!step)return
    camera.position.add(new T.Vector3(step[0],0,step[1]).multiplyScalar(.5).applyAxisAngle(T.Object3D.DEFAULT_UP,camera.rotation.y))
    walking=1.4
    time+=.5/walking
    const {x,z}=camera.position
    if(waterMargin(x,z)>0){
      splash(x,z,time)
      odin.render_footstep(x,z,time)
    }
    redraw()
  })
} catch(error) {
  report(error)
}
