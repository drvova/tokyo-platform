import { isMobile } from './device'
import { stationUI } from './ui'
import { perfMonitor } from './perf'
import { loadRenderer } from './render'
import { loadAudio } from './audio'
import { walker } from './walk'
import { loadSim, sim } from './sim'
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
    loadSim(),
    ui.load(),
    loadAudio()
  ])
  // Keep the VRM model and tracking code out of mobile startup.
  const avatar=isMobile?undefined:(await import('./avatar')).createAvatar(odin)

  await odin.build(sim.timeline.nose,built=>ui.progress(38+48*built))
  await avatar?.ready

  let fov=0
  const perf=perfMonitor(odin,showPerf,layout)
  ui.bindPerf(()=>perf.toggle())
  document.getElementById('toggleStats')!.onclick=()=>ui.togglePerf()
  ui.syncPerf(showPerf)
  const walk=walker(canvas,odin,ui,avatar)
  if(startInFuture)sim.call.sim_travel()
  function layout() {
    fov=odin.render_fit(
      window.visualViewport?.width??innerWidth,window.visualViewport?.height??innerHeight,
      devicePixelRatio,perf.pixelRatio
    )
  }

  function draw(dt:number) {
    const {x,y,z,yaw,pitch,roll,speed}=walk.update(dt,fov)
    const {seconds,night,disk,impact_z,time,nose,train_speed,age,dust_time}=sim.timeline
    odin.render_eclipse(seconds,night,disk,impact_z)
    odin.render_mirrors(!waterSSR.value)
    odin.render_frame(
      x,y,z,yaw,pitch,roll,
      time,speed,nose,train_speed,age,dust_time
    )
  }
  layout()
  // Draw both years before the first crossing, while the loading sign still
  // covers the canvas.
  sim.timeline.age=.5
  draw(0)
  await odin.settle()
  ui.progress(94)
  sim.timeline.age=Number(startInFuture)
  // Later frames compare their motion with the one before.
  draw(0)
  await odin.settle()
  if(lost)return
  started=true
  // The window may have changed in the meantime.
  layout()
  window.addEventListener('resize',layout)
  window.visualViewport?.addEventListener('resize',layout)
  function frame(now:number) {
    if(!document.hidden) {
      const dt=sim.call.sim_advance(now)
      const {time,age,future}=sim.timeline
      ui.display(time,age,future)
      perf.begin(now)
      draw(dt)
      perf.end(now,age>=.5)
    }
    requestAnimationFrame(frame)
  }
  frame(performance.now())
  ui.progress(100)
  ui.ready()
}
boot().catch(error=>{
  console.error(error)
  ui.fail(error)
})
