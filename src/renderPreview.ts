import * as T from 'three'
import { PMREMGenerator, WebGPURenderer } from 'three/webgpu'
import { batchScene } from './batch'
import { checkTextureSupport, readTexture } from './ktx'
import { loadSurfaces } from './surface'
import { lightMaterials, loadProbes } from './materials'
import { nose } from './daylight'
import { illuminate } from './illumination'
import { buildModel } from './model'
import { loadRenderer } from './render'
import { transit } from './transit'

// Compares the surfaces the Odin renderer can draw with three.js, both under the
// shadows of the whole station and reflecting only what both can draw.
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

  const model=await batchScene(await buildModel())
  model.updateMatrixWorld()
  const meshes=model.children.filter(o=>o instanceof T.Mesh)
  const casters=meshes.filter(o=>o.castShadow)
  const floor=meshes.filter(o=>o.material.userData.finish==='floor')
  const paint=meshes.filter(o=>o.material.userData.finish==='paint' || o instanceof T.InstancedMesh)
  const lit=new T.Group().add(...floor,...paint)
  lightMaterials(lit,await loadProbes())
  // Everything else is needed only in the shadow map.
  const unseen=new T.Group().add(...casters.filter(o=>o.parent!==lit).map(o=>{
    const {side,alphaTest,map}=o.material
    const mesh=o.clone()
    mesh.material=new T.MeshBasicMaterial({side,alphaTest,map:alphaTest?map:null,colorWrite:false,depthWrite:false})
    return mesh
  }))

  const scene=new T.Scene()
  scene.add(lit,unseen)
  await illuminate(scene,renderer,await readTexture('sunrise'),()=>{},new PMREMGenerator(renderer),()=>{})
  unseen.visible=false
  const camera=new T.PerspectiveCamera(61,width/height,.045,420)
  camera.rotation.order='YXZ'
  // The capture's target is still bound.
  renderer.setRenderTarget(null)
  await renderer.compileAsync(scene,camera)
  return {camera,casters,paint,render:()=>renderer.render(scene,camera)}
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
  const [odin,{camera,casters,paint,render}]=await Promise.all([loadRenderer(),loadReference()])
  odin.render_resize(width,height)
  odin.castShadows(casters)
  odin.drawPaint(paint)
  odin.render_reflections(nose.value)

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
