// npm run bake [-- --future | --art]
// The browser paints the signs and lists the triangles, then Odin traces the light natively.
import { chromium } from 'playwright-core'
import { createServer } from 'vite'
import { writeFileSync } from 'node:fs'
import { execFileSync } from 'node:child_process'

const artwork=process.argv.includes('--art')
const future=process.argv.includes('--future')
const triangles='.cache/triangles.bin'
const server = await createServer({ server: {host:'127.0.0.1',port:5389, strictPort:true, watch:null, hmr:false} })
await server.listen()
let browser
try {
  browser=await chromium.launch({channel:process.env.CHROMIUM_CHANNEL||'chrome',headless:true,args:artwork?['--enable-gpu']:[]})
  const page=await browser.newPage({acceptDownloads:true})
  page.on('console', message=>console.log(message.text()))
  const failed=new Promise((_,reject)=>{
    page.once('pageerror',reject)
    page.once('crash',()=>reject(new Error('Bake page crashed')))
  })
  const url='http://127.0.0.1:5389/scripts/bake.html'
  if(artwork){
    for(const name of ['foliage','sprays','scuffs']){
      await page.goto(url+'?'+name)
      const png=await Promise.race([failed,page.locator('canvas').evaluate(c=>c.toDataURL().split(',')[1])])
      writeFileSync('public/station/'+name+'.png',Buffer.from(png,'base64'))
    }
  }else{
    const done=Promise.race([failed,page.waitForEvent('download',{timeout:0})])
    await page.goto(url+(future?'?future':''))
    const download=await done
    await download.saveAs(triangles)
  }
} finally {
  await browser?.close()
  await server.close()
}
if(!artwork){
  // Bake against the source radiance, before BC encoding.
  const [sky,output]=future
    ? ['kloofendal_48d_partly_cloudy_puresky_4k.hdr','afterlight.bin']
    : ['qwantani_sunrise_puresky.hdr','daylight.bin']
  execFileSync('scripts/bake/bake',
    [triangles,'texture-sources/'+sky,'public/'+output,...future?['--future']:[]],{stdio:'inherit'})
}
