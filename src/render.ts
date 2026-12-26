import '../render/odin.js'
import '../render/wgpu.js'
import url from '../render/render.wasm?url'
import { DoubleSide, InstancedMesh, Matrix4, type Mesh, type MeshStandardMaterial } from 'three'
import { scuffMap } from './surface'

// Page side of the Odin package in render/. It draws to the canvas #odin.
export type Renderer={
  render_resize(width:number,height:number):void
  render_frame(x:number,y:number,z:number,yaw:number,pitch:number,fov:number,trainNose:number):void
  // Captures what has been added so far, for reflections in every later frame.
  render_reflections(trainNose:number):void
  // Draws the static shadow map once. Later changes to the meshes have no effect.
  castShadows(meshes:Mesh[]):void
  // Adds untextured meshes to every later frame.
  drawPaint(meshes:Mesh[]):void
}
type Exports=Omit<Renderer,'castShadows'|'drawPaint'> & {
  memory:WebAssembly.Memory
  render_alloc(size:number):number
  render_cast(positions:number,vertices:number,indices:number,count:number,instances:number,copies:number,twoSided:boolean):void
  render_cut_out(uvs:number,rgba:number,width:number,height:number,cutoff:number):void
  render_shadows():void
  render_paint(vertices:number,vertexCount:number,indices:number,count:number,instances:number,copies:number):void
  render_loaded(asset:number,data:number,size:number):void
}
// Defined by the two scripts above, which ship with the Odin compiler.
type OdinRuntime={
  WasmMemoryInterface:new()=>{exports:Exports,loadString(at:number,length:number):string}
  WebGPUInterface:new(memory:unknown)=>{getInterface():object}
  runWasm(url:string,console:null,imports:object,memory:unknown):Promise<void>
}

function canvasPixels(canvas:HTMLCanvasElement) {
  return canvas.getContext('2d')!.getImageData(0,0,canvas.width,canvas.height).data
}

async function read(name:string) {
  if(name==='scuffs')return canvasPixels(scuffMap().image as HTMLCanvasElement)
  const response=await fetch(import.meta.env.BASE_URL+name)
  if(!response.ok)throw Error(`${name}: ${response.status}`)
  return new Uint8Array(await response.arrayBuffer())
}

// Odin frees what it is handed.
function give(exports:Exports,data:Uint8Array|Uint8ClampedArray|Uint32Array|Float32Array) {
  const at=exports.render_alloc(data.byteLength)
  new Uint8Array(exports.memory.buffer).set(new Uint8Array(data.buffer,data.byteOffset,data.byteLength),at)
  return at
}

// One world matrix for each copy of the mesh.
function transforms(mesh:Mesh) {
  const copies=mesh instanceof InstancedMesh?mesh.count:1
  const data=new Float32Array(copies*16)
  const matrix=new Matrix4()
  for(let i=0;i<copies;i++){
    if(mesh instanceof InstancedMesh)mesh.getMatrixAt(i,matrix)
    matrix.premultiply(mesh.matrixWorld).toArray(data,i*16)
  }
  return data
}

// Matches `Paint_Vertex` in render/paint.odin. Batched paint keeps its color in
// the vertices and its roughness and metalness in the UVs.
function paintVertices(mesh:Mesh) {
  const {position,normal,uv,color,emissiveGain}=mesh.geometry.attributes
  const material=mesh.material as MeshStandardMaterial
  const reals=new Float32Array(position.count*8)
  const signed=new Int16Array(reals.buffer),unsigned=new Uint16Array(reals.buffer)
  for(let i=0;i<position.count;i++){
    const short=i*16
    reals[i*8]=position.getX(i)
    reals[i*8+1]=position.getY(i)
    reals[i*8+2]=position.getZ(i)
    signed[short+6]=Math.round(normal.getX(i)*32767)
    signed[short+7]=Math.round(normal.getY(i)*32767)
    signed[short+8]=Math.round(normal.getZ(i)*32767)
    signed[short+9]=Math.round((color?uv.getY(i):material.metalness)*32767)
    unsigned[short+10]=Math.round((color?color.getX(i):material.color.r)*65535)
    unsigned[short+11]=Math.round((color?color.getY(i):material.color.g)*65535)
    unsigned[short+12]=Math.round((color?color.getZ(i):material.color.b)*65535)
    unsigned[short+13]=Math.round((color?uv.getX(i):material.roughness)*65535)
    reals[i*8+7]=emissiveGain?.getX(i)??0
  }
  return reals
}

function drawPaint(exports:Exports,meshes:Mesh[]) {
  for(const mesh of meshes){
    const {position}=mesh.geometry.attributes
    const index=mesh.geometry.index!
    const instances=transforms(mesh)
    exports.render_paint(
      give(exports,paintVertices(mesh)),position.count,
      give(exports,Uint32Array.from(index.array)),index.count,
      give(exports,instances),instances.length/16
    )
  }
}

function castShadows(exports:Exports,meshes:Mesh[]) {
  for(const mesh of meshes){
    const {position,uv}=mesh.geometry.attributes
    const index=mesh.geometry.index!
    const instances=transforms(mesh)
    const material=mesh.material as MeshStandardMaterial
    exports.render_cast(
      give(exports,position.array as Float32Array),position.count,
      give(exports,Uint32Array.from(index.array)),index.count,
      give(exports,instances),instances.length/16,material.side===DoubleSide
    )
    if(material.alphaTest){
      const canvas=material.map!.image as HTMLCanvasElement
      exports.render_cut_out(
        give(exports,uv.array as Float32Array),give(exports,canvasPixels(canvas)),
        canvas.width,canvas.height,material.alphaTest
      )
    }
  }
  exports.render_shadows()
}

export function loadRenderer():Promise<Renderer> {
  const {odin}=window as unknown as {odin:OdinRuntime}
  const memory=new odin.WasmMemoryInterface()
  const gpu=new odin.WebGPUInterface(memory)
  return new Promise((resolve,reject)=>{
    const load=async(asset:number,name:string)=>{
      const bytes=await read(name)
      memory.exports.render_loaded(asset,give(memory.exports,bytes),bytes.length)
    }
    odin.runWasm(url,null,{wgpu:gpu.getInterface(),page:{
      load:(asset:number,at:number,length:number)=>{load(asset,memory.loadString(at,length)).catch(reject)},
      ready:()=>resolve({
        ...memory.exports,
        castShadows:meshes=>castShadows(memory.exports,meshes),
        drawPaint:meshes=>drawPaint(memory.exports,meshes)
      }),
      fail:(at:number,length:number)=>{
        const error=Error(memory.loadString(at,length))
        console.error(error)
        reject(error)
      }
    }},memory).catch(reject)
  })
}
