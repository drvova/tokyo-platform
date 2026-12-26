import '../render/odin.js'
import '../render/wgpu.js'
import url from '../render/render.wasm?url'
import {
  DoubleSide, InstancedMesh, Matrix4, RepeatWrapping, SRGBColorSpace,
  type Mesh, type MeshStandardMaterial, type Texture
} from 'three'
import { forceNoBC, isMobile } from './device'
import { decayMap } from './patina'
import { avatarHandler, type AvatarExports, type AvatarMotion } from './renderAvatar'
import { scuffMap } from './surface'
import { StartupError } from './ui'

// Match `Era` and `Body` in render/.
export const eras={present:0,future:1}
export const bodies={station:0,train:1,ruins:2}

// The largest texture or canvas that every WebGPU device has.
export const maxSize=8192

// Page side of the Odin package in render/. It draws to the page's only canvas.
export type Renderer={
  render_resize(width:number,height:number):void
  // Draws the frame `time` seconds after the start, on top of the ones before it.
  render_frame(
    x:number,y:number,z:number,yaw:number,pitch:number,roll:number,fov:number,
    time:number,walking:number, // Speed on foot.
    trainNose:number,trainSpeed:number,
    age:number, // From 0 in 2026 to 1 in 2126.
    dustTime:number // `time` for the dust of 2026, which slows down with the train.
  ):void
  // Captures what has been added to one of `eras` so far, for reflections in its
  // later frames.
  render_reflections(era:number,trainNose:number):void
  // Whether the water of 2126 reflects the station drawn again from below, rather than
  // what is on the screen.
  render_mirrors(enabled:boolean):void
  // Ripples the puddles of 2126 around a foot that lands at `time`.
  render_footstep(x:number,z:number,time:number):void
  // Outside an eclipse `seconds` is negative.
  render_eclipse(seconds:number,night:number,disk:number,crossingZ:number):void
  // Whether to keep `gpuMs` of the stats up to date.
  render_time(enabled:boolean):void
  // What the last frame took. `gpuMs` is zero where the GPU cannot tell.
  stats():{draws:number,triangles:number,gpuMs:number}
  // Waits until the GPU has done everything asked of it so far.
  settle():Promise<void>
  // Draws the static shadow map of one of `eras` once. Later changes to the meshes
  // have no effect.
  castShadows(meshes:Mesh[],era:number):void
  // Adds the batched meshes of one of `bodies` to every later frame. Odin lays the platform paving itself
  // and has its own fish and falling leaves. It also moves the train, whose meshes
  // come from `buildTrain`.
  drawMeshes(meshes:Mesh[],body:number):void
  // Lets tickets with this printed on them, and embers, float during the eclipse.
  floatDebris(ticket:Texture):void
  // Replaces the avatar with the one in a VRM file. Rejects a file that Odin cannot
  // read, and keeps the avatar there was.
  loadAvatar(file:ArrayBuffer):Promise<void>
  // Moves the avatar for the next frame, if there is one.
  moveAvatar(motion:AvatarMotion):void
}
type Exports=Omit<Renderer,'castShadows'|'drawMeshes'|'floatDebris'|'loadAvatar'|'moveAvatar'|'stats'|'settle'> & AvatarExports & {
  memory:WebAssembly.Memory
  render_alloc(size:number):number
  render_stats():number
  render_settle():void
  render_cast(positions:number,vertices:number,indices:number,count:number,instances:number,copies:number,twoSided:boolean):void
  render_cut_out(uvs:number,rgba:number,width:number,height:number,cutoff:number,sways:boolean):void
  render_shadows(era:number):void
  render_paint(vertices:number,vertexCount:number,indices:number,count:number,body:number,twoSided:boolean):void
  render_studs(
    instances:number,copies:number,red:number,green:number,blue:number,roughness:number,metalness:number,body:number
  ):void
  render_textured(vertices:number,vertexCount:number,indices:number,count:number,material:number,body:number):void
  render_plant(
    vertices:number,vertexCount:number,indices:number,count:number,
    kind:number,roughness:number,cutoff:number,picture:number,anisotropy:number
  ):void
  render_picture(width:number,height:number,srgb:boolean,mipmapped:boolean):number
  render_debris(print:number):void
  render_loaded(asset:number,data:number,size:number):void
}
// Defined by the two scripts above, which ship with the Odin compiler.
type OdinRuntime={
  WasmMemoryInterface:new()=>{exports:Exports,loadString(at:number,length:number):string,loadCstring(at:number):string}
  WebGPUInterface:new(memory:unknown)=>{
    getInterface():object
    queues:{get(at:number):{copyExternalImageToTexture(source:object,target:object,size:number[]):void}}
    textures:{get(at:number):unknown}
  }
  runWasm(url:string,console:null,imports:object,memory:unknown):Promise<void>
}

function canvasPixels(canvas:HTMLCanvasElement) {
  return canvas.getContext('2d')!.getImageData(0,0,canvas.width,canvas.height).data
}

async function read(name:string) {
  if(name==='scuffs')return canvasPixels(scuffMap())
  if(name==='erosion')return await decayMap()
  const response=await fetch(import.meta.env.BASE_URL+name)
  if(!response.ok)throw Error(`${name}: ${response.status}`)
  return new Uint8Array(await response.arrayBuffer())
}

// Odin frees what it is handed.
function give(exports:Exports,data:Uint8Array|Uint8ClampedArray|Int32Array|Uint32Array|Float32Array|Float64Array) {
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

// Matches `Paint_Vertex` in render/paint.odin. Batched paint keeps its roughness
// and metalness in the UVs.
function paintVertices(mesh:Mesh) {
  const {position,normal,uv,color,emissiveGain}=mesh.geometry.attributes
  const material=mesh.material as MeshStandardMaterial
  const isPaint=material.userData.finish==='paint'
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
    signed[short+9]=Math.round((isPaint?uv.getY(i):material.metalness)*32767)
    unsigned[short+10]=Math.round((color?color.getX(i):material.color.r)*65535)
    unsigned[short+11]=Math.round((color?color.getY(i):material.color.g)*65535)
    unsigned[short+12]=Math.round((color?color.getZ(i):material.color.b)*65535)
    unsigned[short+13]=Math.round((isPaint?uv.getX(i):material.roughness)*65535)
    reals[i*8+7]=emissiveGain?.getX(i)??0
  }
  return reals
}

// Matches `Textured_Vertex` in render/textured.odin.
function texturedVertices(mesh:Mesh) {
  const {position,normal,uv,emissiveGain}=mesh.geometry.attributes
  const material=mesh.material as MeshStandardMaterial
  const glow=material.emissiveMap?material.emissiveIntensity:0
  const reals=new Float32Array(position.count*8)
  const signed=new Int16Array(reals.buffer)
  for(let i=0;i<position.count;i++){
    reals[i*8]=position.getX(i)
    reals[i*8+1]=position.getY(i)
    reals[i*8+2]=position.getZ(i)
    signed[i*16+6]=Math.round(normal.getX(i)*32767)
    signed[i*16+7]=Math.round(normal.getY(i)*32767)
    signed[i*16+8]=Math.round(normal.getZ(i)*32767)
    reals[i*8+5]=uv.getX(i)
    reals[i*8+6]=uv.getY(i)
    reals[i*8+7]=emissiveGain?.getX(i)??glow
  }
  return reals
}

// Matches `Plant_Vertex` in render/plants.odin.
function plantVertices(mesh:Mesh) {
  const {position,normal,uv,color}=mesh.geometry.attributes
  const reals=new Float32Array(position.count*10)
  const signed=new Int16Array(reals.buffer)
  for(let i=0;i<position.count;i++){
    reals[i*10]=position.getX(i)
    reals[i*10+1]=position.getY(i)
    reals[i*10+2]=position.getZ(i)
    signed[i*20+6]=Math.round(normal.getX(i)*32767)
    signed[i*20+7]=Math.round(normal.getY(i)*32767)
    signed[i*20+8]=Math.round(normal.getZ(i)*32767)
    reals[i*10+5]=uv.getX(i)
    reals[i*10+6]=uv.getY(i)
    reals[i*10+7]=color.getX(i)
    reals[i*10+8]=color.getY(i)
    reals[i*10+9]=color.getZ(i)
  }
  return reals
}

// Matches `Plant_Kind` in render/plants.odin. Only the plants of 2126 have colored
// vertices.
const plantFinishes=['groundcover','crown','riverGrass','pond']
function plantKind({userData,vertexColors}:MeshStandardMaterial) {
  return vertexColors?plantFinishes.indexOf(userData.finish):-1
}

// Matches `Wear` in render/textured.odin.
function wear(material:MeshStandardMaterial,body:number) {
  const isAlive=material.userData.organic || (material.alphaTest && material.side===DoubleSide)
  if(body!==bodies.ruins || isAlive)return 0
  return material.userData.finish==='enamel'?2:1
}

// Matches `Variant` in render/textured.odin.
function variant(material:MeshStandardMaterial) {
  const twoSided=material.side===DoubleSide
  if(material.transparent)return twoSided?5:4
  if(material.userData.finish==='crown')return 3
  if(material.alphaTest)return 2
  return material.polygonOffset?1:0
}

// Matches `Textured_Material` in render/textured.odin. A metalness map is always the
// roughness map too.
function texturedMaterial(material:MeshStandardMaterial,body:number,id:(texture:Texture|null)=>number) {
  const {color,map,normalMap,metalnessMap,emissiveMap,userData}=material
  const packed=!!map && material.roughnessMap===map
  const reals=new Float32Array(20)
  color.toArray(reals)
  reals.set([
    material.opacity,material.roughness,material.metalness,
    normalMap?material.normalScale.x:0,material.alphaTest,packed?1:0
  ],3)
  const integers=new Int32Array(reals.buffer)
  integers[9]=wear(material,body)
  reals[10]=metalnessMap?1:0
  integers.set([
    id(map),id(normalMap),id(packed?null:material.roughnessMap),id(userData.atlasEmissive?map:emissiveMap),
    variant(material),map?.wrapS===RepeatWrapping?1:0,map?.anisotropy??1
  ],12)
  return reals
}

function castShadows(exports:Exports,meshes:Mesh[],era:number) {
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
        canvas.width,canvas.height,material.alphaTest,!!material.userData.sway
      )
    }else if(material.userData.sway){
      const opaque=new Uint8Array(4).fill(255)
      exports.render_cut_out(give(exports,uv.array as Float32Array),give(exports,opaque),1,1,-1,true)
    }
  }
  exports.render_shadows(era)
}

// `onProgress` hears the share of Odin's files that have arrived. `onLost` hears when the
// GPU goes away, which can also leave this promise waiting.
export function loadRenderer(onProgress:(loaded:number)=>void,onLost:(error:StartupError)=>void):Promise<Renderer> {
  if(!('gpu' in navigator))return Promise.reject(new StartupError('webgpu'))
  const {odin}=window as unknown as {odin:OdinRuntime}
  const memory=new odin.WasmMemoryInterface()
  const gpu=new odin.WebGPUInterface(memory)
  const assets=new Map<string,number>()
  const pictures=new WeakMap<Texture,number>()
  // What `render_picture` copies.
  let copied:{image:ImageBitmap|HTMLCanvasElement,flipY:boolean}

  const picture=(image:ImageBitmap|HTMLCanvasElement,flipY:boolean,srgb:boolean,mipmapped:boolean)=>{
    copied={image,flipY}
    return memory.exports.render_picture(image.width,image.height,srgb,mipmapped)
  }

  // Odin's number for a texture: one of its own files, or a copy of an image.
  const textureId=(texture:Texture|null)=>{
    if(!texture)return -1
    if(!texture.image){
      const id=assets.get(`textures/${texture.name}.ktx2`)
      if(id===undefined)throw Error('Odin does not load '+texture.name)
      return id
    }
    let id=pictures.get(texture)
    if(id===undefined){
      id=picture(texture.image as HTMLCanvasElement,texture.flipY,texture.colorSpace===SRGBColorSpace,texture.generateMipmaps)
      pictures.set(texture,id)
    }
    return id
  }

  const drawMeshes=(meshes:Mesh[],body:number)=>{
    const {exports}=memory
    for(const mesh of meshes){
      const material=mesh.material as MeshStandardMaterial
      const {finish}=material.userData
      if(finish==='floor'||finish==='edge')continue
      if(mesh instanceof InstancedMesh){
        // Only the studs of the tactile paving, whose shape Odin has.
        const {color:{r,g,b},roughness,metalness}=material
        exports.render_studs(give(exports,transforms(mesh)),mesh.count,r,g,b,roughness,metalness,body)
        continue
      }
      const vertices=mesh.geometry.attributes.position.count
      const index=mesh.geometry.index!
      const indices=give(exports,Uint32Array.from(index.array))
      const kind=plantKind(material)
      if(kind>=0){
        exports.render_plant(
          give(exports,plantVertices(mesh)),vertices,indices,index.count,
          kind,material.roughness,material.alphaTest||-1,textureId(material.map),material.map?.anisotropy??1
        )
      }else if(finish==='paint'||material.vertexColors){
        exports.render_paint(
          give(exports,paintVertices(mesh)),vertices,indices,index.count,
          body,material.side===DoubleSide
        )
      }else{
        exports.render_textured(
          give(exports,texturedVertices(mesh)),vertices,indices,index.count,
          give(exports,texturedMaterial(material,body,textureId)),body
        )
      }
    }
  }

  let settled=()=>{}
  const settle=()=>new Promise<void>(resolve=>{
    settled=resolve
    memory.exports.render_settle()
  })
  // Matches `Stats` in render/stats.odin.
  const stats=()=>{
    const view=new DataView(memory.exports.memory.buffer,memory.exports.render_stats())
    return {draws:view.getUint32(0,true),triangles:view.getUint32(4,true),gpuMs:view.getFloat32(8,true)}
  }

  return new Promise((resolve,reject)=>{
    let arrived=0
    const load=async(asset:number,name:string)=>{
      const bytes=await read(name)
      onProgress(++arrived/assets.size)
      memory.exports.render_loaded(asset,give(memory.exports,bytes),bytes.length)
    }
    odin.runWasm(url,null,{wgpu:gpu.getInterface(),page:{
      // Matches `Limits` in render/render.odin.
      limits:()=>Number(isMobile) | Number(forceNoBC)<<1,
      load:(asset:number,at:number,length:number)=>{
        const name=memory.loadString(at,length)
        assets.set(name,asset)
        load(asset,name).catch(reject)
      },
      copy_image:(queue:number,texture:number)=>{
        const {image:source,flipY}=copied
        gpu.queues.get(queue).copyExternalImageToTexture(
          {source,flipY},{texture:gpu.textures.get(texture)},[source.width,source.height]
        )
      },
      ready:()=>resolve({
        ...memory.exports,
        castShadows:(meshes,era)=>castShadows(memory.exports,meshes,era),
        drawMeshes,stats,settle,
        floatDebris:ticket=>memory.exports.render_debris(textureId(ticket)),
        ...avatarHandler(
          memory.exports,data=>give(memory.exports,data),at=>memory.loadCstring(at),
          (image,srgb,mipmapped)=>picture(image,false,srgb,mipmapped)
        )
      }),
      settled:()=>settled(),
      // `failure` matches `Failure` in render/render.odin.
      fail:(failure:number,at:number,length:number)=>{
        const cause=Error(memory.loadString(at,length))
        console.error(cause)
        if(failure===1)onLost(new StartupError('lost',cause))
        reject(failure===0?new StartupError('webgpu',cause):cause)
      }
    }},memory).catch(reject)
  })
}
