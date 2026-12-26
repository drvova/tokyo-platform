// npm run profile -- <output folder under .cache> [--mobile]
// Inject the clock and camera controls only in this Vite server.
import {chromium} from 'playwright-core'
import {createServer} from 'vite'
import {mkdir,writeFile} from 'node:fs/promises'

const mobile=process.argv.includes('--mobile')
const dir='.cache/'+(process.argv.slice(2).find(a=>!a.startsWith('--'))||'profile')
const plugin={name:'measure',enforce:'pre',transform(src,id){
  if(id.endsWith('/src/main.ts'))return src
    .replace('frame(prev)','window.bench={odin,sim};frame(prev)')
    .replaceAll('requestAnimationFrame(frame)','void 0')
}}
const server=await createServer({plugins:[plugin],server:{host:'127.0.0.1',port:5379,strictPort:true,watch:null,hmr:false}})
const views=[
  ['avatarDusk',0,2.84,12.97,.046,-.17],['avatarSummer',1,2.84,12.97,.046,-.17],
  ['dusk',0,2.36,10.26,.046,-.036],['garden',1,2.36,10.26,.046,-.036],
  ['water',1,-3.433,8.8,.39,-.274],['crossing',.5,-3.433,6.1,.38,-.14],
  ['train',0,-3.433,6.1,.38,-.14],['track',1,3.1,6.4,-1.3,-.64],
  ['canopy',1,1.45,23.8,2.47,.29],['sign',0,1.14,7.16,.56,.54],
  ['planar',1,-3.433,8.8,.39,-.274]
]
let browser
try{
  await mkdir(dir,{recursive:true})
  await server.listen()
  browser=await chromium.launch({channel:'chrome',headless:true,args:['--enable-gpu','--enable-unsafe-webgpu']})
  const page=await browser.newPage(mobile
    ?{viewport:{width:844,height:390},hasTouch:true,isMobile:true,deviceScaleFactor:3}
    :{viewport:{width:1920,height:1080}})
  // Include the last gap before the loading overlay disappears. Measuring
  // just time-to-ready misses a several-second freeze in an otherwise fast boot.
  await page.addInitScript(()=>{
    let last=performance.now()
    let longest=0
    function tick(){
      const now=performance.now()
      longest=Math.max(longest,Math.round(now-last))
      last=now
      if(document.body?.classList.contains('ready'))window.startup={ready:Math.round(now),maxGapMs:longest}
      else requestAnimationFrame(tick)
    }
    requestAnimationFrame(tick)
  })
  const errors=[]
  page.on('pageerror',e=>{errors.push(e.message);console.error(e.message)})
  page.on('console',m=>{
    if(m.type()==='error'){errors.push(m.text().slice(0,500));console.error(m.text().slice(0,500))}
    else if(m.type()==='warning')console.log(m.text().slice(0,500))
  })
  await page.goto('http://127.0.0.1:5379/'+(mobile?'?mobile=1&nobc=1':''))
  await page.waitForFunction(()=>window.startup,null,{timeout:60000})
  const summary=await page.evaluate(async()=>{
    const adapter=await navigator.gpu.requestAdapter()
    const {vendor,architecture,device,description}=adapter.info
    const {width,height}=document.querySelector('canvas')
    return {...window.startup,gpu:[vendor,architecture,device,description].filter(Boolean).join(' / '),
      timer:adapter.features.has('timestamp-query'),resolution:[width,height],
      downloaded:performance.getEntriesByType('resource').reduce((a,b)=>a+b.decodedBodySize,0)}
  })
  console.log(summary)
  if(!summary.timer)throw Error('This benchmark requires WebGPU timestamp-query')
  await page.addStyleTag({content:'body > :not(canvas) { display: none !important; }'})
  const results={}
  for(const shot of views){
    const [name]=shot
    if(mobile && name.startsWith('avatar'))continue
    // Capture the same simulation time and jitter phase for each view.
    await page.evaluate(async([name,age,x,z,yaw,pitch])=>{
      const {odin,sim}=window.bench
      const nose=name==='train'?22:-61.2
      const aspect=innerWidth/innerHeight
      const fov=(68-(aspect-1)*9)*Math.PI/180
      odin.render_eclipse(-1,0,0,0)
      odin.render_mirrors(name==='planar')
      window.bench.draw=i=>{
        const time=9.55+i/60
        odin.moveAvatar({time,dt:1/60,position:{x:sim.output.x,y:0,z:sim.output.z},yaw:sim.output.facing,crouch:0,
          steps:sim.steps,opacity:Number(name.startsWith('avatar')),isCut:i===-15})
        odin.render_frame(x,1.564,z-i*.022,yaw+i*.0017,pitch,0,fov,time,0,nose+i*14.85/60,14.85,age,time)
      }
      odin.render_time(false)
      for(let i=-15;i<=0;i++)window.bench.draw(i)
      await odin.settle()
    },shot)
    await page.locator('canvas').screenshot({path:dir+'/'+name+'.png'})
    const metrics=await page.evaluate(async()=>{
      const {odin,draw}=window.bench
      const round=x=>+x.toFixed(5)
      const frames=40
      const start=performance.now()
      for(let i=0;i<frames;i++)draw(i)
      const cpu=(performance.now()-start)/frames
      await odin.settle()
      const ms=(performance.now()-start)/frames
      // The GPU time is a running mean that has to forget the view before.
      odin.render_time(true)
      for(let i=0;i<64;i++){
        draw(i)
        await odin.settle()
      }
      const {draws,triangles,gpuMs}=odin.stats()
      return {ms:round(ms),cpu:round(cpu),draws,triangles,gpu:round(gpuMs)}
    })
    if(!metrics.gpu)throw Error('No GPU timings for '+name)
    console.log(name,metrics)
    results[name]=metrics
  }
  if(errors.length)throw Error(errors.join(', '))
  await writeFile(dir+'/stats.json',JSON.stringify({summary,results},null,2))
}finally{await browser?.close();await server.close()}
