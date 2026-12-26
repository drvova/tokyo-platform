import * as T from 'three'
import { WebGPURenderer } from 'three/webgpu'
import { buildDeck } from './deck'
import { batchScene } from './batch'
import { checkTextureSupport, readTexture } from './ktx'
import { loadSurfaces } from './surface'
import { lightMaterials, loadProbes } from './materials'
import { nose, solarPower, sunDir } from './daylight'
import { loadRenderer } from './render'
import { transit } from './transit'

// Compares the Odin renderer with the same surfaces drawn by three.js.
const canvas=(id:string)=>document.querySelector<HTMLCanvasElement>('#'+id)!
const status=document.querySelector('#status')!
const {width,height}=canvas('odin')

async function loadReference() {
  await transit.load()
  const renderer=new WebGPURenderer({canvas:canvas('three'),reversedDepthBuffer:true})
  await renderer.init()
  renderer.setSize(width,height,false)
  checkTextureSupport(renderer)
  await loadSurfaces(readTexture)

  const deck=new T.Group()
  buildDeck(deck)
  deck.updateMatrixWorld()
  const floor=new T.Group()
  deck.traverse(o=>{
    if(!(o instanceof T.Mesh) || o.material.userData.finish!=='floor')return
    floor.add(new T.Mesh(o.geometry.clone().applyMatrix4(o.matrixWorld),o.material))
  })
  const model=await batchScene(floor)
  lightMaterials(model,await loadProbes())

  const haze=new T.Color(.65,.556,.46)
  const sun=new T.DirectionalLight(solarPower,1)
  sun.position.copy(sunDir)
  const scene=new T.Scene()
  scene.background=haze
  scene.fog=new T.FogExp2(haze,.0076)
  scene.add(model,sun)
  const camera=new T.PerspectiveCamera(61,width/height,.045,420)
  camera.rotation.order='YXZ'
  await renderer.compileAsync(scene,camera)
  return {camera,render:()=>renderer.render(scene,camera)}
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
  const [odin,{camera,render}]=await Promise.all([loadRenderer(),loadReference()])
  odin.render_resize(width,height)

  const draw=()=>{
    const {position:{x,y,z},rotation}=camera
    odin.render_frame(x,y,z,rotation.y,rotation.x,camera.fov*Math.PI/180,nose.value)
    const ours=pixels('odin')
    render()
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
      +`${(changed/(width*height)*100).toFixed(3)}% of pixels off by more than 1`
  }

  camera.position.set(2.36,1.563,10.26)
  camera.rotation.set(-.17,.046,0)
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
    redraw()
  })
  addEventListener('keydown',e=>{
    const step={w:[0,-1],s:[0,1],a:[-1,0],d:[1,0]}[e.key]
    if(!step)return
    camera.position.add(new T.Vector3(step[0],0,step[1]).multiplyScalar(.5).applyAxisAngle(T.Object3D.DEFAULT_UP,camera.rotation.y))
    redraw()
  })
} catch(error) {
  report(error)
}
