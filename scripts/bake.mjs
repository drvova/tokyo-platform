// npm run bake [-- --future]
// The browser paints the signs and lists the triangles, then Odin traces the light natively.
import { chromium } from 'playwright-core'
import { createServer } from 'vite'
import { execFileSync } from 'node:child_process'

const future=process.argv.includes('--future')
const triangles='.cache/triangles.bin'
const server = await createServer({ server: {host:'127.0.0.1',port:5389, strictPort:true, watch:null, hmr:false} })
await server.listen()
let browser
try {
  browser=await chromium.launch({channel:'chrome',headless:true})
  const page=await browser.newPage({acceptDownloads:true})
  page.on('console', message=>console.log(message.text()))
  const done=new Promise((resolve,reject)=>{
    page.once('pageerror', reject)
    page.once('download', resolve)
    page.once('crash',()=>reject(new Error('Bake page crashed')))
  })
  await page.goto('http://127.0.0.1:5389/scripts/bake.html'+(future?'?future':''))
  const download=await done
  await download.saveAs(triangles)
} finally {
  await browser?.close()
  await server.close()
}
// Bake against the source radiance, before BC encoding.
const [sky,output]=future
  ? ['kloofendal_48d_partly_cloudy_puresky_4k.hdr','afterlight.bin']
  : ['qwantani_sunrise_puresky.hdr','daylight.bin']
execFileSync('scripts/bake/bake',
  [triangles,'texture-sources/'+sky,'public/'+output,...future?['--future']:[]],{stdio:'inherit'})
