import { isMobile } from './device'
import { stationUI } from './ui'
import { perfMonitor } from './perf'
import { loadRenderer, maxSize } from './render'
import { loadAudio } from './audio'
import { walker } from './walk'
import { sim } from './sim'
import { trainSpeed, transit } from './transit'
import { waterSSR } from './waterline'

const clamp=(x:number,low:number,high:number)=>Math.max(low,Math.min(high,x))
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
    transit.load(),
    loadAudio()
  ])
  // Keep the VRM model and tracking code out of mobile startup.
  const avatar=isMobile?undefined:(await import('./avatar')).createAvatar(odin)

  await odin.build(transit.nose,built=>ui.progress(38+48*built))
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
      ? clamp(68+(1-aspect)*28,67,84)
      : clamp(68-(aspect-1)*9,52,67)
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
