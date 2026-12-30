// Run after npm run wasm and node node_modules/playwright-core/cli.js install firefox.
import assert from 'node:assert/strict'
import {firefox} from 'playwright-core'
import {createServer} from 'vite'

const server=await createServer({server:{host:'127.0.0.1',hmr:false}})
let browser
try{
  await server.listen()
  browser=await firefox.launch({firefoxUserPrefs:{'dom.webgpu.enabled':false}})
  const page=await browser.newPage({viewport:{width:800,height:540}})
  const errors=[]
  page.on('pageerror',error=>errors.push(String(error)))
  page.on('console',message=>{
    if(message.type()==='error'||message.text().includes('VRM load failed'))errors.push(message.text())
  })
  await page.goto(server.resolvedUrls.local[0])
  await page.waitForSelector('body.ready,.failed',{timeout:90000})
  assert.equal(await page.evaluate(()=>!!navigator.gpu),false)
  assert.ok(await page.locator('body.ready.webgl').count(),errors.join('\n'))
  // Sample inside the render call, before the browser discards the drawing buffer.
  await page.evaluate(()=>{
    const draw=window.drawWebGL
    const gl=document.querySelector('canvas').getContext('webgl2')
    const pose=avatarGL.pose
    avatarGL.pose=(side,matrices)=>{
      pose(side,matrices)
      if(side===0&&matrices.length>0)window.avatarDrawn=true
    }
    window.drawWebGL=(...args)=>{
      draw(...args)
      const [x,,z,,,,,,age]=args
      window.view={x,z,age}
      if(window.sample===true){
        const pixels=new Uint8Array(gl.drawingBufferWidth*4)
        gl.readPixels(0,gl.drawingBufferHeight>>1,gl.drawingBufferWidth,1,gl.RGBA,gl.UNSIGNED_BYTE,pixels)
        window.sample={colors:new Set(new Uint32Array(pixels.buffer)).size,error:gl.getError()}
      }
    }
  })
  async function checkScene(){
    await page.evaluate(()=>{window.sample=true})
    await page.waitForFunction(()=>window.sample.colors>1)
    const sample=await page.evaluate(()=>window.sample)
    assert.equal(sample.error,0)
    assert.ok(sample.colors>16)
    await page.evaluate(()=>{window.sample=null})
  }
  await checkScene()
  await page.keyboard.press('v')
  await page.waitForSelector('body.webgl:not(.fps)')
  await page.waitForFunction(()=>window.avatarDrawn)
  await checkScene()
  const start=await page.evaluate(()=>window.view)
  assert.equal(start.age,0)
  await page.keyboard.down('w')
  await page.waitForFunction(({x,z})=>Math.hypot(view.x-x,view.z-z)>.5,start)
  await page.keyboard.up('w')
  await page.keyboard.press('v')
  await page.waitForSelector('body.webgl.fps')
  await page.keyboard.press('t')
  await page.waitForFunction(()=>view.age===1)
  await checkScene()
  for(const mode of ['planar','ssr']){
    await page.keyboard.press('f')
    await page.waitForSelector('#'+mode+'[aria-pressed=true]',{state:'attached'})
    await checkScene()
  }
  // Odd dimensions also exercise half-resolution history and multiple color attachments.
  const oldWidth=await page.evaluate(()=>document.querySelector('canvas').width)
  await page.setViewportSize({width:761,height:509})
  await page.waitForFunction(width=>document.querySelector('canvas').width!==width,oldWidth)
  await checkScene()
  assert.deepEqual(errors,[])
  console.log('Firefox WebGL 2 passed movement, both years, both reflection modes and resizing.')
}finally{
  await browser?.close()
  await server.close()
}
