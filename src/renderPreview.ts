import * as T from 'three'
import { PMREMGenerator, WebGPURenderer } from 'three/webgpu'
import { batchScene } from './batch'
import { checkTextureSupport, readTexture } from './ktx'
import { loadSurfaces } from './surface'
import { lightMaterials, loadProbes } from './materials'
import { nose } from './daylight'
import { illuminate } from './illumination'
import { optics } from './optics'
import { ageMaps } from './patina'
import { buildModel } from './model'
import { loadRenderer, type Renderer } from './render'
import { buildTrain, runTrain } from './train'
import { print, suspendedDebris } from './lift'
import { sim } from './sim'
import { transit } from './transit'

// Compares the station at sunrise as drawn by Odin and by three.js.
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

  const model=await batchScene(await buildModel())
  model.updateMatrixWorld()
  const meshes=model.children.filter(o=>o instanceof T.Mesh)
  odin.castShadows(meshes.filter(o=>o.castShadow))
  odin.drawMeshes(meshes)
  odin.render_reflections(nose.value)
  const train=await buildTrain()
  odin.drawMeshes(train.children.filter(o=>o instanceof T.Mesh),true)
  odin.floatDebris(print())

  const probes=await loadProbes()
  lightMaterials(model,probes)
  lightMaterials(train,probes,true)
  const scene=new T.Scene()
  scene.add(model)
  const sun=await illuminate(scene,renderer,await readTexture('sunrise'),()=>{},new PMREMGenerator(renderer),()=>{})
  // Neither side has the train in its reflections.
  scene.add(train)
  const showDebris=suspendedDebris(scene)
  const camera=new T.PerspectiveCamera(61,width/height,.045,420)
  camera.rotation.order='YXZ'
  camera.coordinateSystem=T.WebGPUCoordinateSystem
  ;(camera as unknown as {_reversedDepth:boolean})._reversedDepth=true
  camera.updateProjectionMatrix()
  // The capture's target is still bound.
  renderer.setRenderTarget(null)
  // Only 2026 is drawn, so it can stand in for 2126.
  const film=optics(renderer,camera,{scene,sun},{scene,sun},weather)
  film.resize(width,height,1)
  return {camera,train,render:(time:number,walking:number)=>{
    showDebris()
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
  const {camera,train,render}=await loadStation(odin)

  let time=0,walking=0
  const draw=()=>{
    const {position:{x,y,z},rotation}=camera
    const {x:seconds,y:night,z:disk,w:crossingZ}=transit.field.value
    odin.render_eclipse(seconds,night,disk,crossingZ)
    const trainSpeed=transit.running?transit.velocity.value:0
    odin.render_frame(x,y,z,rotation.y,rotation.x,camera.fov*Math.PI/180,time,walking,nose.value,trainSpeed)
    const ours=pixels('odin')
    render(time,walking)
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
      +(transit.seconds<0?'No eclipse':`Eclipse at ${transit.seconds.toFixed(1)} s`)
  }

  camera.position.set(2.36,1.563,10.26)
  camera.rotation.set(-.17,.046,0)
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
    redraw()
  })
} catch(error) {
  report(error)
}
