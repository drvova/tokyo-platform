import * as T from 'three'
import { BVHShaderGLSL as glsl, MeshBVH, MeshBVHUniformStruct, FloatVertexAttributeTexture, SAH } from 'three-mesh-bvh'
import { FullScreenQuad } from 'three/addons/postprocessing/Pass.js'
import { HDRLoader } from 'three/addons/loaders/HDRLoader.js'
import '../render/odin.js'
import url from './bake/bake.wasm?url'
import { loadPhotos } from '../src/posterArt'
import { pictureHandler } from '../src/renderPictures'

const sunDir = new T.Vector3(.55,.245,-.8).normalize()
const solarPower = new T.Color(15.8,9.18,4.77)
// The summer sun sits high behind the viewer's right shoulder. Keep its
// direction identical in the HDR sky, probe bake, shadows and water.
const summerSun = new T.Vector3(.729,1,.534).normalize()
const summerPower = new T.Color(9.6,9.26,8.12)
const cells = new T.Vector3(32,12,224)
const origin = new T.Vector3(-7.75,-.75,-55.75)
const pitch = .5

// Align the solar disc with the key light, preserving the panorama's horizon.
const skyGLSL=/*glsl*/`
  uniform sampler2D panorama;
  uniform vec3 sunDir;
  vec3 skyRadiance(vec3 ray) {
    float elev = asin(clamp(ray.y,-1.,1.));
    float azi = atan(ray.z,ray.x)-atan(sunDir.z,sunDir.x);
    #ifdef SUMMER
    return textureLod(panorama,vec2(.595+azi*.15915494,.5+elev*.31830989),0.).rgb;
    #else
    float sunHeight = asin(sunDir.y);
    float tilt = (sunHeight-.0399)*(1.-smoothstep(sunHeight,1.55,elev));
    vec2 uv = vec2(.60034+azi*.15915494,.5+(elev-tilt)*.31830989);
    return textureLod(panorama,uv,0.).rgb;
    #endif
  }
`
// Of the water on the tracks of 2126.
const trackLevel=-.5
const waterExtinction=new T.Vector3(.66,.28,.19)

type Exports={memory:WebAssembly.Memory,bake_scene(isFuture:boolean):number}
// Ships with the Odin compiler.
type OdinRuntime={
  WasmMemoryInterface:new()=>{exports:Exports,loadString(at:number,length:number):string}
  runWasm(url:string,console:null,imports:object,memory:unknown):Promise<void>
}

// Offline diffuse transport for the fixed time of day, through the actual architecture.
// Odin lists its triangles in scripts/bake/scene.odin.
async function buildScene(images:Map<string,CanvasImageSource>,future:boolean) {
  const {odin}=window as unknown as {odin:OdinRuntime}
  const memory=new odin.WasmMemoryInterface()
  const {canvases,imports}=pictureHandler(memory)
  const ctx=document.createElement('canvas').getContext('2d',{willReadFrequently:true})!
  const average=(image:CanvasImageSource,rgb:number)=>{
    ctx.drawImage(image,0,0,1,1)
    new Uint8Array(memory.exports.memory.buffer).set(ctx.getImageData(0,0,1,1).data.subarray(0,3),rgb)
  }
  await loadPhotos()
  await odin.runWasm(url,null,{page:{
    ...imports,
    average_picture:(picture:number,rgb:number)=>average(canvases[picture],rgb),
    average_file:(at:number,length:number,rgb:number)=>{
      const name=memory.loadString(at,length)
      const image=images.get(name)
      if(!image)throw Error('No source of '+name)
      average(image,rgb)
    }
  }},memory)
  const at=memory.exports.bake_scene(future)
  const {buffer}=memory.exports.memory
  // Two dynamic arrays, each with its address, length, capacity and allocator.
  const triangles=new Uint32Array(buffer,at,7)
  const count=triangles[1]
  const positions=new Float32Array(buffer,triangles[0],count*9).slice()
  const finishes=new Float32Array(buffer,triangles[5],count*12).slice()
  const geo=new T.BufferGeometry()
  geo.setAttribute('position',new T.BufferAttribute(positions,3))
  const paint=new FloatVertexAttributeTexture()
  paint.updateFrom(new T.BufferAttribute(finishes,4))
  const bvh=new MeshBVHUniformStruct()
  bvh.updateFrom(new MeshBVH(geo,{strategy:SAH,targetLeafSize:5,maxDepth:45}))
  console.log('Baking '+count+' triangles')
  return {bvh,paint}
}

const rays=384
const rows=384
const pathTrace=/*glsl*/`
  precision highp usampler2D;
  precision highp isampler2D;
  ${glsl.common_functions}
  ${glsl.bvh_struct_definitions}
  ${glsl.bvh_ray_functions}
  ${skyGLSL}
  uniform BVH sceneBVH;
  uniform sampler2D swatches;
  uniform vec3 solarPower, origin, cells;
  uniform float pitch, firstRow;
  uniform sampler2D directions;
  float seed;
  float rng() {
    seed=fract(seed*.1031+17.071);
    seed*=seed+33.33;
    seed*=seed+seed;
    return fract(seed);
  }
  vec3 trace(vec3 pos,vec3 dir) {
    vec3 sum=vec3(0), weight=vec3(1);
    uvec4 ids=uvec4(0);
    vec3 n=vec3(0),uv=vec3(0);
    float side=0.,dist=0.;
    for(int bounce=0;bounce<=2;bounce++) {
      bool hit=bvhIntersectFirstHit(sceneBVH,pos,dir,ids,n,uv,side,dist);
      if(!hit){
        vec3 sky=clamp(skyRadiance(dir),vec3(0.),vec3(3.2));
        #ifdef SUMMER
        sum+=weight*mix(vec3(.12,.18,.14),sky*vec3(1.43,1.66,1.86),smoothstep(-.09,.1,dir.y));
        #else
        sum+=weight*mix(vec3(.105,.092,.082),sky*vec3(.32,.36,.41),smoothstep(-.09,.1,dir.y));
        #endif
        break;
      }
      if(bounce==0 && side<0. && dist<.31) return vec3(-1);
      pos+=dir*dist+n*.001;
      vec4 finish=texelFetch1D(swatches,ids.x);
      sum+=weight*finish.rgb*finish.a;
      weight*=min(finish.rgb,vec3(.84));
      #ifdef SUMMER
      // Transport through the flooded track bed. Narrow moving caustics
      // are resolved at display time, only the average tint belongs here.
      if(pos.y<${trackLevel} && (abs(pos.x)>4.25 || abs(pos.z)>54.) && abs(pos.x)<8.36)
        weight*=exp(vec3(${waterExtinction.toArray().join(',')})*(pos.y-(${trackLevel})));
      #endif
      vec3 surf=n;
      float cosine=max(0.,dot(sunDir,surf));
      if(cosine>0. && !bvhIntersectFirstHit(sceneBVH,pos,sunDir,ids,n,uv,side,dist))
        sum+=weight*solarPower*(cosine*.31830989);
      if(bounce==2) break;
      float y=rng()*2.-1., phi=rng()*6.2831853;
      vec2 xz=vec2(cos(phi),sin(phi))*sqrt(1.-y*y);
      dir=normalize(surf+vec3(xz.x,y,xz.y));
    }
    return sum;
  }
  void main() {
    float k=firstRow+floor(gl_FragCoord.y);
    vec3 grid=vec3(mod(k,cells.x),mod(floor(k/cells.x),cells.y),floor(k/(cells.x*cells.y)));
    vec3 pos=origin+grid*pitch;
    vec3 dir=texelFetch(directions,ivec2(int(gl_FragCoord.x),0),0).xyz;
    seed=fract(sin(dot(gl_FragCoord.xy,vec2(31.3,1.24)))*689.43);
    vec3 light=trace(pos,dir);
    gl_FragColor=vec4(light,1.);
  }`

// Six clamped cosine lobes, packed as adjacent slabs on X for trilinear sampling.
function integrate(batch:Float32Array, first:number, dir:Float32Array, dst:Uint16Array) {
  const sum=new Float64Array(24)
  for(let r=0;r<rows;r++){
    sum.fill(0)
    for(let s=0;s<rays;s++){
      const i=(r*rays+s)*4
      if(batch[i]<0)continue
      for(let axis=0;axis<3;axis++){
        const d=dir[s*4+axis],w=Math.abs(d)
        const k=(axis*2+(d<0?1:0))*4
        for(let j=0;j<3;j++) sum[k+j]+=w*batch[i+j]
        sum[k+3]+=w
      }
    }
    const index=first+r, x=index%cells.x
    for(let lobe=0;lobe<6;lobe++){
      const count=sum[lobe*4+3]
      const off=((index-x)*6+cells.x*lobe+x)*4
      for(let j=0;j<3;j++) {
        const v=count>1?sum[lobe*4+j]/count:.06
        if(!Number.isFinite(v))throw Error('Invalid irradiance')
        dst[off+j]=T.DataUtils.toHalfFloat(v)
      }
      dst[off+3]=T.DataUtils.toHalfFloat(1)
    }
  }
}

async function bake() {
  const renderer=new T.WebGLRenderer()
  const gl=renderer.getContext()
  const debug=gl.getExtension('WEBGL_debug_renderer_info')
  console.log(debug?gl.getParameter(debug.UNMASKED_RENDERER_WEBGL):'WebGL2')
  renderer.debug.onShaderError=(gl,program,vs,fs)=>{
    throw new Error([gl.getProgramInfoLog(program),gl.getShaderInfoLog(vs),gl.getShaderInfoLog(fs)].join(' '))
  }
  const future=location.search==='?future'
  // Bake against the source radiance and colour swatches, before BC encoding.
  const base='/texture-sources/'
  const loader=new T.TextureLoader()
  const images=new Map<string,CanvasImageSource>()
  const [sky]=await Promise.all([
    new HDRLoader().loadAsync(base+(future?'kloofendal_48d_partly_cloudy_puresky_4k.hdr':'qwantani_sunrise_puresky.hdr')),
    ...['asphalt_02','concrete_floor','concrete_floor_worn_001','corrugated_iron','ballast'].map(async key=>{
      const res=key==='asphalt_02'||key==='corrugated_iron'?'1k':'2k'
      const {image}=await loader.loadAsync(base+(key==='ballast'?'rails/Diffuse.jpg':'surfaces/'+key+'_diff_'+res+'.jpg'))
      images.set(key,image)
    })
  ])
  sky.wrapS=T.RepeatWrapping
  const {bvh,paint}=await buildScene(images,future)
  const dir=new Float32Array(rays*4)
  for(let i=0;i<rays;i++){
    const az=i*2.39996323
    const y=1-(i+.5)*2/rays
    const r=Math.sqrt(1-y*y)
    dir.set([Math.cos(az)*r,y,Math.sin(az)*r,0],i*4)
  }
  const directions=new T.DataTexture(dir,rays,1,T.RGBAFormat,T.FloatType)
  directions.needsUpdate=true
  const firstRow={value:0}
  const shader=new T.ShaderMaterial({
    defines:future?{SUMMER:1}:{},
    uniforms:{
      sceneBVH:{value:bvh},swatches:{value:paint},sunDir:{value:future?summerSun:sunDir},
      solarPower:{value:future?summerPower:solarPower},
      panorama:{value:sky},origin:{value:origin},cells:{value:cells},pitch:{value:pitch},
      directions:{value:directions},firstRow
    },
    vertexShader:'void main(){gl_Position=vec4(position.xy,0.,1.);}',
    fragmentShader:pathTrace
  })
  const quad=new FullScreenQuad(shader)
  const rt=new T.WebGLRenderTarget(rays,rows,{type:T.FloatType,depthBuffer:false})
  const buf=new Float32Array(rows*rays*4)
  const count=cells.x*cells.y*cells.z
  const data=new Uint16Array(count*24)
  renderer.setRenderTarget(rt)
  for(let i=0;i<count;i+=rows) {
    firstRow.value=i
    quad.render(renderer)
    await renderer.readRenderTargetPixelsAsync(rt,0,0,rays,rows,buf)
    integrate(buf,i,dir,data)
    if(i%(rows*32)===0)console.log('slice',i/rows,'/',count/rows)
  }
  if(!data.some((v,i)=>i%4!==3 && v>0))throw Error('All probes are black')
  const a=document.createElement('a')
  a.href=URL.createObjectURL(new Blob([data.buffer]))
  a.download=future?'afterlight.bin':'daylight.bin'
  a.click()
}
bake().catch(e=>{throw e})
