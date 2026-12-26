import '../render/odin.js'
import url from './bake/bake.wasm?url'
import { canvasHandler, loadPhotos } from '../src/canvas'

type Exports={memory:WebAssembly.Memory,bake_scene(isFuture:boolean):number}
// Ships with the Odin compiler.
type OdinRuntime={
  WasmMemoryInterface:new()=>{exports:Exports,loadString(at:number,length:number):string}
  runWasm(url:string,console:null,imports:object,memory:unknown):Promise<void>
}

// The colour swatches before BC encoding.
async function loadSources() {
  const images=new Map<string,CanvasImageSource>()
  await Promise.all(['asphalt_02','concrete_floor','concrete_floor_worn_001','corrugated_iron','ballast'].map(async key=>{
    const res=key==='asphalt_02'||key==='corrugated_iron'?'1k':'2k'
    const image=new Image()
    image.src='/texture-sources/'+(key==='ballast'?'rails/Diffuse.jpg':'surfaces/'+key+'_diff_'+res+'.jpg')
    await image.decode()
    images.set(key,image)
  }))
  return images
}

// Downloads the triangles that Odin lists in scripts/bake/scene.odin.
async function listTriangles() {
  const [images]=await Promise.all([loadSources(),loadPhotos()])
  const {odin}=window as unknown as {odin:OdinRuntime}
  const memory=new odin.WasmMemoryInterface()
  const {canvases,imports:canvas}=canvasHandler(memory)
  const ctx=document.createElement('canvas').getContext('2d',{willReadFrequently:true})!
  const average=(image:CanvasImageSource,rgb:number)=>{
    ctx.drawImage(image,0,0,1,1)
    new Uint8Array(memory.exports.memory.buffer).set(ctx.getImageData(0,0,1,1).data.subarray(0,3),rgb)
  }
  await odin.runWasm(url,null,{canvas,page:{
    average_picture:(picture:number,rgb:number)=>average(canvases[picture].canvas,rgb),
    average_file:(at:number,length:number,rgb:number)=>{
      const name=memory.loadString(at,length)
      const image=images.get(name)
      if(!image)throw Error('No source of '+name)
      average(image,rgb)
    }
  }},memory)
  const list=memory.exports.bake_scene(location.search==='?future')
  const {buffer}=memory.exports.memory
  const [at,count]=new Uint32Array(buffer,list,2)
  const a=document.createElement('a')
  // Matches the size of `Triangle` in scripts/bake/bvh.odin.
  a.href=URL.createObjectURL(new Blob([new Uint8Array(buffer,at,count*52)]))
  a.download='triangles.bin'
  a.click()
}
listTriangles().catch(e=>{throw e})
