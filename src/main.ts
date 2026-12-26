import * as T from 'three'
import { buildModel, futureModel } from './model'
import { batchScene } from './batch'
import { isMobile } from './device'
import { stationUI } from './ui'
import { trainSpeed } from './daylight'
import { perfMonitor } from './perf'
import { bodies, eras, loadRenderer, maxSize } from './render'
import { walker } from './walk'
import { buildTrain } from './train'
import { pondPlants } from './pond'
import { riverGrass } from './rivergrass'
import { sim } from './sim'
import { transit } from './transit'
import { print } from './lift'
import { yieldPage } from './startup'
import { waterSSR } from './waterline'

const params=new URLSearchParams(location.search)
const startInFuture=params.get('year')==='2126'
const showPerf=params.get('perf')==='1'
const ui=stationUI(startInFuture)

async function boot() {
  const canvas=document.querySelector('canvas')!
  let started=false,lost=false
  const [odin]=await Promise.all([
    loadRenderer(loaded=>ui.progress(2+36*loaded),error=>{
      lost=true
      if(!started)ui.fail(error)
    }),
    transit.load()
  ])
  // Keep the VRM model and tracking code out of mobile startup.
  const avatar=isMobile?undefined:(await import('./avatar')).createAvatar(odin)

  async function hand(model:T.Group,era:number,body:number) {
    model.updateMatrixWorld()
    const meshes=model.children.filter(o=>o instanceof T.Mesh)
    odin.castShadows(meshes.filter(o=>o.castShadow),era)
    await yieldPage()
    odin.drawMeshes(meshes,body)
    await yieldPage()
    odin.render_reflections(era,transit.nose)
    await yieldPage()
  }
  const raw=await buildModel()
  ui.progress(45)
  await yieldPage()
  await hand(await batchScene(raw),eras.present,bodies.station)
  ui.progress(58)
  const ruins=await futureModel(raw)
  ui.progress(68)
  await yieldPage()
  pondPlants(ruins)
  await yieldPage()
  await riverGrass(ruins)
  await hand(ruins,eras.future,bodies.ruins)
  ui.progress(80)
  const train=await buildTrain()
  odin.drawMeshes(train.children.filter(o=>o instanceof T.Mesh),bodies.train)
  odin.floatDebris(print())
  ui.progress(86)
  await avatar?.ready

  let fov=0
  const perf=perfMonitor(canvas,odin,showPerf,layout)
  ui.bindPerf(()=>perf.toggle())
  document.getElementById('toggleStats')!.onclick=()=>ui.togglePerf()
  ui.syncPerf(showPerf)
  const walk=walker(canvas,odin,ui,avatar)
  if(startInFuture)transit.travel()
  function layout() {
    const vw=window.visualViewport?.width??innerWidth
    const vh=window.visualViewport?.height??innerHeight
    const aspect=vw/vh
    fov=aspect<1
      ? T.MathUtils.clamp(68+(1-aspect)*28,67,84)
      : T.MathUtils.clamp(68-(aspect-1)*9,52,67)
    const auto=Math.min(isMobile?1.35:1.6,devicePixelRatio,Math.sqrt((isMobile?1250000:3500000)/(vw*vh)))
    const scale=Math.min((!isMobile && perf.pixelRatio) || auto,maxSize/Math.max(vw,vh))
    odin.render_resize(Math.ceil(vw*scale),Math.ceil(vh*scale))
  }

  let elapsed=0,dustTime=0
  function draw(dt:number) {
    const {x,y,z,yaw,pitch,roll,speed}=walk.update(dt,elapsed,fov)
    const {seconds,night,disk,impact_z}=sim.timeline
    odin.render_eclipse(seconds,night,disk,impact_z)
    odin.render_mirrors(!waterSSR.value)
    odin.render_frame(
      x,y,z,yaw,pitch,roll,fov*Math.PI/180,
      elapsed,speed,transit.nose,trainSpeed*transit.rate,transit.age,dustTime
    )
  }
  const width=innerWidth,height=innerHeight,dpr=devicePixelRatio
  layout()
  // Draw both years before the first crossing, while the loading sign still
  // covers the canvas.
  transit.age=.5
  draw(0)
  await odin.settle()
  ui.progress(94)
  transit.age=Number(startInFuture)
  // Later frames compare their motion with the one before.
  draw(0)
  await odin.settle()
  if(lost)return
  started=true
  if(width!==innerWidth||height!==innerHeight||dpr!==devicePixelRatio)layout()
  window.addEventListener('resize',layout)
  window.visualViewport?.addEventListener('resize',layout)
  let prev=performance.now()
  function frame(now:number) {
    const dt=Math.max(0,Math.min((now-prev)*.001,.072))
    prev=now
    if(document.hidden) {
      requestAnimationFrame(frame)
      return
    }
    elapsed+=dt
    transit.advance(dt,walk.z,walk.streaming)
    ui.display(elapsed,transit.age,transit.future)
    dustTime+=dt*(transit.running?transit.rate:1)
    perf.setFuture(transit.age>=.5)
    perf.begin(now)
    draw(dt)
    perf.end(now)
    requestAnimationFrame(frame)
  }
  frame(prev)
  ui.progress(100)
  ui.ready()
}
boot().catch(error=>{
  console.error(error)
  ui.fail(error)
})
