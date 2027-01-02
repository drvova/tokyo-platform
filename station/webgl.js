import {radianceGL} from './radiance-gl.js'
import radiance from '../render/generated/radiance.glsl?raw'
import foliage from '../render/generated/foliage.glsl?raw'
import probes from './probes.glsl?raw'
import {detailsGL,unpackBC5} from './detail-gl.js'
import bloomShader from '../render/generated/bloom.glsl?raw'
import singularity from '../render/generated/singularity.glsl?raw'
import watertrace from '../render/generated/watertrace.glsl?raw'
import materialShader from '../render/generated/material.glsl?raw'
import reliefShader from '../render/generated/relief.glsl?raw'
import bounces from '../render/generated/bounces.glsl?raw'
import meterShader from '../render/generated/meter.glsl?raw'
import film from '../render/generated/film.glsl?raw'
import temporal from '../render/generated/temporal.glsl?raw'
import resolve from '../render/generated/resolve.glsl?raw'
import detail from '../render/generated/surface.glsl?raw'
import lighting from '../render/generated/environment.glsl?raw'
import composite from './composite.frag.glsl?raw'
import surface from './environment.frag.glsl?raw'
import {daylight} from './daylight.js'
import {avatarRenderer} from './avatar-gl.js'
// The compatibility renderer consumes the same world-space batches as WebGPU.
const vertex=`#version 300 es
${foliage}
uniform vec3 feet,wake;
uniform bool crown;
layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in vec4 color;
layout(location=3) in vec2 uv;
layout(location=4) in vec3 coating;
layout(location=5) in mat4 instance;
layout(location=9) in vec3 instanceTint;
uniform bool studs,drifter;
uniform vec2 jitter,depthRange;
uniform mat4 view;
uniform bool alternateView;
uniform float plant,time,materialScan;
flat out float scan;
flat out int distant;
out vec3 finish;
uniform vec3 eye, offset, right, up, forward;
uniform vec2 scale;
uniform bool skyPass;
out vec3 world, direction, albedo;
out vec2 st;
void main(){
  world=position+offset;
  direction=normal;
  distant=int(plant>=0.&&color.a<1.);
  if(studs){
    vec3 point=position;
    if(drifter&&plant<0.)point=stationSwim_0(position,float(gl_InstanceID),time);
    world=(instance*vec4(point,1)).xyz;
    mat3 basis=mat3(instance);
    vec3 squared=vec3(dot(basis[0],basis[0]),dot(basis[1],basis[1]),dot(basis[2],basis[2]));
    direction=normalize(basis*(normal/squared));
  }else if(distant!=0){
    world=stationPlantCell_0(world,color.a,uint(gl_VertexID),right,up);
  }else if(plant>=0.){
    world=stationPlant_0(world,uv.y,time,crown?4.:plant,feet,wake);
  }
  vec3 p=world-eye;
  vec3 local=alternateView?vec3(dot(right,p),dot(up,p),-dot(forward,p)):(view*vec4(world,1)).xyz;
  float depth=-local.z;
  gl_Position=vec4(local.xy*scale,depth*depthRange.x-depthRange.y,depth);
  gl_Position.xy-=jitter*depth;
  // Street trees move in clip space but receive light at their resting positions.
  if(crown)world=position+offset;
  albedo=drifter?color.rgb*instanceTint:color.rgb;
  finish=vec3(coating.xy,max(0.,coating.z));
  scan=max(materialScan,-coating.z);
  st=uv;
  if(skyPass){
    vec2 corner=vec2((gl_VertexID&1)*4-1,(gl_VertexID>>1)*4-1);
    vec2 ray=(corner+jitter)/scale;
    direction=forward+right*ray.x+up*ray.y;
    gl_Position=vec4(corner,1.,1.);
  }
}`
const shared=`#version 300 es
precision highp float;
precision highp int;
precision highp sampler2D;
uniform highp sampler2D shadow;
// Slang and WebGPU use reversed depth. Interpolate depth comparisons, never raw depth.
// Round in top-left coordinates before converting to the WebGL texture origin.
float readBlocker_0(ivec2 at){
  at.y=textureSize(shadow,0).y-1-at.y;
  return 1.-texelFetch(shadow,at,0).r;
}
float compareShadow_0(vec2 uv,float z){
  ivec2 extent=textureSize(shadow,0);
  vec2 p=clamp(uv*vec2(extent)-.5,vec2(0),vec2(extent-1));
  ivec2 a=ivec2(p),b=min(a+1,extent-1);
  vec4 depth=vec4(readBlocker_0(a),readBlocker_0(ivec2(b.x,a.y)),readBlocker_0(ivec2(a.x,b.y)),readBlocker_0(b));
  vec4 lit=step(depth,vec4(z));
  vec2 f=fract(p);
  return mix(mix(lit.x,lit.y,f.x),mix(lit.z,lit.w,f.x),f.y);
}
uniform bool castsShadow;
uniform mat4 avatarProjection;
float playerShadow(highp sampler2D avatarDepth,vec3 p){
  if(!castsShadow)return 1.;
  vec3 q=(avatarProjection*vec4(p,1.)).xyz;
  if(any(greaterThanEqual(abs(q-.5),vec3(.5))))return 1.;
  float visible=0.;
  for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++)
    visible+=step(1.-q.z-.00045,textureLod(avatarDepth,q.xy+vec2(i,j)/vec2(textureSize(avatarDepth,0)),0.).r);
  return visible/9.;
}
${lighting}
${detail}
${radiance}
${probes}
`

function link(gl,vertex,fragment){
  const program=gl.createProgram()
  for(const [type,source] of [[gl.VERTEX_SHADER,vertex],[gl.FRAGMENT_SHADER,fragment]]){
    const shader=gl.createShader(type)
    gl.shaderSource(shader,source)
    gl.compileShader(shader)
    if(!gl.getShaderParameter(shader,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(shader))
    gl.attachShader(program,shader)
    gl.deleteShader(shader)
  }
  gl.linkProgram(program)
  if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program))
  return program
}

export function startWebGL(canvas,memory){
  const gl=canvas.getContext('webgl2',{alpha:false,antialias:false})
  if(!gl)return false
  const screen=`#version 300 es
    out vec2 uv;
    void main(){
      uv=vec2((gl_VertexID&1)*2,(gl_VertexID>>1)*2);
      gl_Position=vec4(uv*2.-1.,0.,1.);
    }`
  // Filter reflections and temporal history in linear light where renderable.
  const hdr=!!gl.getExtension('EXT_color_buffer_float')
  const colorFormat=hdr?gl.RGBA16F:gl.RGBA8
  const colorType=hdr?gl.HALF_FLOAT:gl.UNSIGNED_BYTE
  // Match the packed temporal history and bloom targets in post.odin.
  const postFormat=hdr?gl.R11F_G11F_B10F:gl.RGBA8
  const postChannels=hdr?gl.RGB:gl.RGBA
  const postType=hdr?gl.UNSIGNED_INT_10F_11F_11F_REV:gl.UNSIGNED_BYTE
  const post=link(gl,screen,shared+`
    float resolveDepth_0(vec2 place,vec2 offset);
  `+resolve+`
    vec3 glowRead_0(vec2 uv,float level);
    vec3 filmRead_0(vec2 uv);
    float filmDepth_0(vec2 uv);
  `+film+composite+temporal+watertrace+meterShader+bloomShader+bounces)
  gl.useProgram(post)
  gl.uniform1i(gl.getUniformLocation(post,'linearFrames'),+hdr)
  const c={}
  for(const name of ['walking','castsShadow','avatarProjection','camera','eye','scale','levels','sunMatrix','sun','fogColor','light','night','summer','time','stage','elapsed','jitter','previousClipMatrix','firstFrame','train','power','density','fall','eyes','neck','footsteps','puddleShare','planar','bloomLevel','eclipse']){
    c[name]=gl.getUniformLocation(post,name)
  }
  for(const [name,unit] of Object.entries({dry:0,sceneDepth:1,shadow:2,occlusion:3,currentFrame:4,history:5,mirror:6,puddles:7,waves:8,shafts:9,reflectionCube:10,avatarDepthOrBloom:13,erosion:11,banks:12,probes:14,cubes:15})){
    gl.uniform1i(gl.getUniformLocation(post,name),unit)
  }
  // The sky triangle reuses the diffuse unit for the eclipse noise sheet.
  const skyNoise=`
    uniform highp sampler2D picture;
    vec4 eddy_0(vec2 at){return textureLod(picture,at/256.,0.);}
    float cloudSample_0(vec2 at){return texture(picture,at/256.).r;}
  `
  const program=link(gl,vertex,shared+skyNoise+singularity+surface+reliefShader+materialShader)
  gl.useProgram(program)
  const u={}
  for(const name of ['eye','view','offset','studs','drifter','alternateView','scans','tiles','jitter','right','up','forward','scale','tint','skyPass','sunMatrix','sun','power','fogColor','glow','density','fall','summer','night','lamps','shadow','probes','panorama','tile','plant','steel','crown','strength','measured','materialScan','materialShape','packedRoughness','facade','slides','transparent','cutoff','time','viewport','terrain','feet','wake','clipHeight','reflectionPass','linearFrames','mirrorStrength','trainNose','isTrain','eclipse','groundMaps','compressedTerrain','marks','normalMap','roughMap','painted','erosion','banks','dfgTable','avatarDepth','castsShadow','avatarProjection','wear','reflectionCube']){
    u[name]=gl.getUniformLocation(program,name)
  }
  gl.enable(gl.DEPTH_TEST)
  gl.enable(gl.BLEND)
  gl.blendFunc(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA)
  gl.polygonOffset(0,-4)
  const bptc=gl.getExtension('EXT_texture_compression_bptc')
  const sources=import.meta.glob('../texture-sources/surfaces/*_diff_*.jpg',{eager:true,import:'default'})
  const surfaces=new Map()
  if(!bptc)for(const [path,url] of Object.entries(sources)){
    const image=new Image()
    image.src=url
    surfaces.set(path.split('/').pop().split('_diff_')[0],image)
  }
  const details=import.meta.glob(['../texture-sources/relief/ballast.png','../texture-sources/relief/ballast-normal.png','../texture-sources/wear/paper-normal.png','../texture-sources/wear/marks.png','../texture-sources/surfaces/*_nor_gl_*.jpg','../texture-sources/surfaces/*_rough_*.jpg'],{eager:true,import:'default'})
  if(!bptc)for(const [path,url] of Object.entries(details)){
    const image=new Image()
    image.src=url
    surfaces.set(path.split('/').pop().replace(/(_[12]k)?\.(jpg|png)$/,''),image)
  }
  const textures=new WeakMap(),colorsSRGB=new WeakMap(),batches=[]
  gl.uniform1i(u.linearFrames,+hdr)
  window.stationBPTC=()=>!!bptc
  const illuminate=daylight(gl,link,program,u,batches,bptc)
  const white=gl.createTexture()
  function solid(id){
    gl.bindTexture(gl.TEXTURE_2D,id)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false)
    gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,1,1,0,gl.RGBA,gl.UNSIGNED_BYTE,new Uint8Array(4).fill(255))
    gl.generateMipmap(gl.TEXTURE_2D)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true)
  }
  solid(white)
  const detailsRenderer=detailsGL(gl,batches,white,filterSurface)
  gl.uniform1i(u.tiles,1)
  gl.uniform1i(u.scans,6)
  // Cap the diffuse atlases while both years and the avatar share GPU memory.
  const scratch=document.createElement('canvas')
  const anisotropic=gl.getExtension('EXT_texture_filter_anisotropic')
  const maxTextureSize=gl.getParameter(gl.MAX_TEXTURE_SIZE)
  window.stationTextureLimit=maxTextureSize
  const maxAnisotropy=anisotropic?gl.getParameter(anisotropic.MAX_TEXTURE_MAX_ANISOTROPY_EXT):1
  function texture(image,srgb=false,anisotropy=1,repeats=true){
    if(!image)return white
    const cache=srgb?colorsSRGB:textures
    if(cache.has(image))return cache.get(image)
    if(image instanceof HTMLImageElement&&image.complete&&!image.naturalWidth)return white
    const id=gl.createTexture()
    function copy(){
      gl.bindTexture(gl.TEXTURE_2D,id)
      const scale=(!repeats?maxTextureSize:1536)/Math.max(image.width,image.height)
      if(srgb||!repeats||anisotropy>1){
        if(!repeats){
          gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE)
          gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
        }
        gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)
        if(anisotropic)gl.texParameterf(gl.TEXTURE_2D,anisotropic.TEXTURE_MAX_ANISOTROPY_EXT,Math.min(maxAnisotropy,anisotropy))
      }
      if(scale<1){
        scratch.width=Math.max(1,Math.round(image.width*scale))
        scratch.height=Math.max(1,Math.round(image.height*scale))
        scratch.getContext('2d').drawImage(image,0,0,scratch.width,scratch.height)
      }
      // Match WebGPU color maps so filtering operates on linear color and unchanged alpha.
      gl.texImage2D(gl.TEXTURE_2D,0,srgb?gl.SRGB8_ALPHA8:gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,scale<1?scratch:image)
      gl.generateMipmap(gl.TEXTURE_2D)
    }
    if(image instanceof HTMLImageElement&&!image.complete){
      // The station can finish building before a surface image arrives.
      solid(id)
      image.addEventListener('load',copy,{once:true})
    }else copy()
    cache.set(image,id)
    return id
  }
  // Typed views must never survive a call back into Wasm (the heap can grow).
  window.uploadWebGL=(train,ruins,pos,n,normals,colors,uv,indices,count,image,file,r,g,b,a,decal,roughness,metalness,glow,finishes,cutoff,floor,edge,twoSided,wear,casts,plant,normalFile,relief,steel,crown,anisotropy,srgb,repeats,painted,slides,transparent,facadeSurface,facadeLights,materialScan,roughFile,depth,columns,rows,sways)=>{
    const vao=gl.createVertexArray()
    gl.bindVertexArray(vao)
    function upload(target,data){
      gl.bindBuffer(target,gl.createBuffer())
      gl.bufferData(target,data,gl.STATIC_DRAW)
    }
    function attribute(slot,address,size,short=false){
      if(!address)return
      const Type=short?Int16Array:Float32Array
      upload(gl.ARRAY_BUFFER,new Type(memory.buffer,address,n*size))
      gl.enableVertexAttribArray(slot)
      gl.vertexAttribPointer(slot,size,short?gl.SHORT:gl.FLOAT,short,0,0)
    }
    attribute(0,pos,3)
    attribute(1,normals,3,true)
    attribute(2,colors,3)
    attribute(4,finishes,3)
    image??=surfaces.get(file)
    if((image||file||plant>=0||steel||normalFile)&&uv)attribute(3,uv,2)
    upload(gl.ELEMENT_ARRAY_BUFFER,new Uint32Array(memory.buffer,indices,count))
    // Facades have no normal map. Use that texture unit for the window lights.
    const facade=!!facadeSurface
    const normal=surfaces.get(normalFile)??surfaces.get(file+'_nor_gl')
    const rough=surfaces.get(file+'_rough')
    const packed=bptc&&file&&roughFile===file
    const traced=bptc&&depth>0
    const base=bptc&&file?fileMap(file):texture(image,srgb,anisotropy,plant>=0?false:repeats)
    const normalTexture=facade?texture(facadeLights,true,anisotropy,repeats):bptc&&normalFile?fileMap(normalFile):texture(normal)
    const finishMap=facade?texture(facadeSurface,false,anisotropy,repeats):traced?fileMap(roughFile):packed?white:texture(rough)
    batches.push({vao,train,ruins,count,detail:detailsRenderer.take(),texture:base,tint:[r,g,b,a],finish:[roughness,metalness,glow],
      normal:normalTexture,rough:finishMap,strength:normalTexture!==white&&!facade?relief:0,measured:finishMap!==white,
      steel,crown,facade,materialScan:facade?materialScan:0,sways,packed,depth:traced?depth:0,columns,rows,
      wear,casts,plant,painted,slides,transparent,cutoff,twoSided,tile:floor?1:edge?2:0,decal})
  }
  const eddies=gl.createTexture()
  window.stationEddies=(data,size)=>{
    gl.bindTexture(gl.TEXTURE_2D,eddies)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false)
    gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,size,size,0,gl.RGBA,gl.UNSIGNED_BYTE,data)
    gl.generateMipmap(gl.TEXTURE_2D)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true)
  }
  const waves=gl.createTexture()
  let trackLevel,hallLevel,trackScale,puddleScale,footsteps
  window.stationSteps=values=>{footsteps=values}
  window.stationWater=(data,size,track,hall,trackRatio,puddleRatio,steps)=>{
    trackScale=trackRatio
    puddleScale=puddleRatio
    footsteps=steps
    trackLevel=track
    hallLevel=hall
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false)
    gl.bindTexture(gl.TEXTURE_2D,waves)
    gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,size,size,0,gl.RGBA,gl.UNSIGNED_BYTE,data)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true)
  }
  const illuminateSurfaces=radianceGL(gl,link,screen,program,u,hdr)
  // Asphalt and mud are 1K, moss and rust 2K. The alpha channel stores surface height.
  // Mesh construction and KTX2 downloads can complete in either order.
  const fileMaps=new Map()
  function fileMap(name){
    if(!fileMaps.has(name))fileMaps.set(name,gl.createTexture())
    return fileMaps.get(name)
  }
  const terrain=[gl.createTexture(),gl.createTexture()]
  function filterSurface(target){
    gl.texParameteri(target,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)
    if(anisotropic)gl.texParameterf(target,anisotropic.TEXTURE_MAX_ANISOTROPY_EXT,Math.min(maxAnisotropy,8))
  }
  gl.uniform1i(u.terrain,5)
  gl.uniform1i(u.groundMaps,7)
  const array=gl.TEXTURE_2D_ARRAY
  if(bptc){
    const format=bptc.COMPRESSED_SRGB_ALPHA_BPTC_UNORM_EXT
    const rgtc=gl.getExtension('EXT_texture_compression_rgtc')
    const allocated=new Set()
    window.stationTerrain=(name,channels,index,level,count,width,height,blocks)=>{
      if(index===0||index>=4){
        const target=gl.TEXTURE_2D
        const storage=channels?(rgtc?.COMPRESSED_RED_GREEN_RGTC2_EXT??gl.RG8):format
        gl.bindTexture(target,fileMap(name))
        if(level===0){
          gl.texStorage2D(target,count,storage,width,height)
          filterSurface(target)
        }
        if(storage===gl.RG8){
          gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false)
          gl.pixelStorei(gl.UNPACK_ALIGNMENT,1)
          gl.texSubImage2D(target,level,0,0,width,height,gl.RG,gl.UNSIGNED_BYTE,unpackBC5(blocks,width,height))
          gl.pixelStorei(gl.UNPACK_ALIGNMENT,4)
          gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true)
        }else gl.compressedTexSubImage2D(target,level,0,0,width,height,storage,blocks)
        if(index>=4)return
      }
      const map=terrain[index>>1]
      gl.bindTexture(array,map)
      if(!allocated.has(map)){
        gl.texStorage3D(array,count,format,width,height,2)
        filterSurface(array)
        allocated.add(map)
      }
      gl.compressedTexSubImage3D(array,level,0,0,index%2,width,height,1,format,blocks)
    }
  }else{
    for(const map of terrain){
      gl.bindTexture(array,map)
      gl.texStorage3D(array,11,gl.SRGB8_ALPHA8,1024,1024,2)
      filterSurface(array)
    }
    const loaded=[0,0]
    for(const [index,name] of ['asphalt_02','brown_mud_03','concrete_moss','rusty_metal_04'].entries()){
      const image=surfaces.get(name)
      function upload(){
        scratch.width=scratch.height=1024
        const ctx=scratch.getContext('2d')
        ctx.translate(0,1024)
        ctx.scale(1,-1)
        ctx.drawImage(image,0,0,1024,1024)
        gl.bindTexture(array,terrain[index>>1])
        gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false)
        gl.texSubImage3D(array,0,0,0,index%2,1024,1024,1,gl.RGBA,gl.UNSIGNED_BYTE,scratch)
        if(++loaded[index>>1]===2)gl.generateMipmap(array)
        gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true)
      }
      if(image.complete&&image.naturalWidth)upload()
      else image.addEventListener('load',upload,{once:true})
    }
  }
  gl.uniform1i(u.compressedTerrain,+!!bptc)
  let marks,erosionMap,banksMap
  window.stationWear=(banks,width,height,erosion,erosionSize,scuffs,scuffsSize)=>{
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false)
    function repeating(data,size,format,channels){
      const map=gl.createTexture()
      gl.bindTexture(gl.TEXTURE_2D,map)
      gl.texImage2D(gl.TEXTURE_2D,0,format,size,size,0,channels,gl.UNSIGNED_BYTE,data)
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)
      gl.generateMipmap(gl.TEXTURE_2D)
      return map
    }
    marks=repeating(scuffs,scuffsSize,gl.R8,gl.RED)
    filterSurface(gl.TEXTURE_2D)
    erosionMap=repeating(erosion,erosionSize,gl.RGBA8,gl.RGBA)
    banksMap=gl.createTexture()
    gl.bindTexture(gl.TEXTURE_2D,banksMap)
    gl.texImage2D(gl.TEXTURE_2D,0,gl.R8,width,height,0,gl.RED,gl.UNSIGNED_BYTE,banks)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true)
  }
  gl.uniform1i(u.erosion,11)
  gl.uniform1i(u.banks,12)
  gl.uniform1i(u.avatarDepth,14)
  const avatarTarget=gl.createFramebuffer(),avatarDepth=gl.createTexture()
  gl.bindTexture(gl.TEXTURE_2D,avatarDepth)
  gl.texStorage2D(gl.TEXTURE_2D,1,gl.DEPTH_COMPONENT24,512,512)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.NEAREST)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.NEAREST)
  gl.bindFramebuffer(gl.FRAMEBUFFER,avatarTarget)
  gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.DEPTH_ATTACHMENT,gl.TEXTURE_2D,avatarDepth,0)
  gl.drawBuffers([gl.NONE])
  gl.readBuffer(gl.NONE)
  if(gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE)throw Error('Avatar shadow target unavailable')
  gl.bindFramebuffer(gl.FRAMEBUFFER,null)
  gl.uniform1i(u.marks,8)
  gl.uniform1i(u.normalMap,9)
  gl.uniform1i(u.roughMap,10)
  const avatar=window.avatarGL=avatarRenderer(gl,link,white,hdr)
  gl.useProgram(program)
  const reflection=gl.createFramebuffer(),mirror=gl.createTexture(),puddles=gl.createTexture(),depth=gl.createRenderbuffer()
  // HDR packs diffuse into scene alpha, leaving the second target for accurate distance.
  // The byte path keeps diffuse here and samples the hardware depth buffer instead.
  const surfaceData=gl.createTexture()
  const dry=gl.createTexture(),sceneDepth=gl.createTexture(),shafts=gl.createTexture()
  const sceneTarget=gl.createFramebuffer(),shaftTarget=gl.createFramebuffer()
  function target(buffer,color,width,height,z,second,format=colorFormat,auxiliary=gl.RGBA8){
    gl.bindFramebuffer(gl.FRAMEBUFFER,buffer)
    for(const map of [color,z,second].filter(Boolean)){
      const isDepth=map===z
      const internal=isDepth?gl.DEPTH_COMPONENT24:map===second?auxiliary:format
      const packed=internal===gl.R11F_G11F_B10F
      const channels=isDepth?gl.DEPTH_COMPONENT:packed?gl.RGB:internal===gl.RG16F?gl.RG:gl.RGBA
      const type=isDepth?gl.UNSIGNED_INT:packed?postType:internal===gl.RGBA8?gl.UNSIGNED_BYTE:gl.HALF_FLOAT
      gl.bindTexture(gl.TEXTURE_2D,map)
      gl.texImage2D(gl.TEXTURE_2D,0,internal,width,height,0,channels,type,null)
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,isDepth?gl.NEAREST:gl.LINEAR)
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,isDepth?gl.NEAREST:gl.LINEAR)
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE)
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
      gl.framebufferTexture2D(gl.FRAMEBUFFER,isDepth?gl.DEPTH_ATTACHMENT:map===second?gl.COLOR_ATTACHMENT1:gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,map,0)
    }
    if(gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE)throw Error('Scene target unavailable')
  }
  const indirect=Array.from({length:2},()=>({target:gl.createFramebuffer(),light:gl.createTexture(),info:gl.createTexture()}))
  const currentFrame=gl.createTexture(),currentTarget=gl.createFramebuffer(),waterTarget=gl.createFramebuffer()
  const history=[gl.createTexture(),gl.createTexture()]
  const historyTargets=[gl.createFramebuffer(),gl.createFramebuffer()]
  let previous=null,frameIndex=0
  const bloom=gl.createTexture(),bloomScratch=gl.createTexture(),bloomTarget=gl.createFramebuffer()
  let bloomLevels
  const meter=gl.createTexture(),meterTarget=gl.createFramebuffer()
  target(meterTarget,meter,1,1,null,null)
  gl.clearBufferfv(gl.COLOR,0,new Float32Array(hdr?[1,1,1,1]:[.5,.5,.5,1]))
  gl.bindFramebuffer(gl.FRAMEBUFFER,null)
  let sx,vertical,mw,mh,pw,ph,lastTime,jitters
  let depthRange
  window.stationProjection=(data,near,far)=>{
    jitters=data
    depthRange=[(far+near)/(far-near),2*far*near/(far-near)]
    for(const shader of [post,program]){
      gl.useProgram(shader)
      gl.uniform2fv(gl.getUniformLocation(shader,'depthRange'),depthRange)
    }
  }
  window.resizeWebGL=(width,height,scaleX,scaleY)=>{
    canvas.width=width
    canvas.height=height
    previous=null
    for(let i=0;i<2;i++)target(historyTargets[i],history[i],width,height,null,null,postFormat)
    target(currentTarget,currentFrame,width,height,null,null)
    for(const pass of indirect)target(pass.target,pass.light,Math.ceil(width/2),Math.ceil(height/2),null,pass.info,colorFormat,hdr?gl.RG16F:gl.RGBA8)
    target(sceneTarget,dry,width,height,sceneDepth,surfaceData,colorFormat,hdr?gl.RG16F:gl.RGBA8)
    // Reuse the scene color after relighting. Water reads the original depth, so it
    // needs a framebuffer without the depth attachment.
    gl.bindFramebuffer(gl.FRAMEBUFFER,waterTarget)
    gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,dry,0)
    target(shaftTarget,shafts,Math.ceil(width/4),Math.ceil(height/4),null,null)
    mw=Math.ceil(width*trackScale)
    mh=Math.ceil(height*trackScale)
    pw=Math.ceil(width*puddleScale)
    ph=Math.ceil(height*puddleScale)
    const bw=Math.max(1,width>>1),bh=Math.max(1,height>>1)
    target(bloomTarget,bloomScratch,bw,bh,null,null,postFormat)
    gl.bindTexture(gl.TEXTURE_2D,bloom)
    bloomLevels=Math.min(5,1+Math.floor(Math.log2(Math.max(bw,bh))))
    for(let i=0;i<bloomLevels;i++){
      gl.texImage2D(gl.TEXTURE_2D,i,postFormat,Math.max(1,bw>>i),Math.max(1,bh>>i),0,postChannels,postType,null)
    }
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAX_LEVEL,bloomLevels-1)
    // The whole mip chain must be initialized before its first shader read.
    for(let i=0;i<bloomLevels;i++){
      gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,bloom,i)
      gl.clear(gl.COLOR_BUFFER_BIT)
    }
    gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,bloomScratch,0)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)
    for(const target of [mirror,puddles]){
      gl.bindTexture(gl.TEXTURE_2D,target)
      gl.texImage2D(gl.TEXTURE_2D,0,colorFormat,mw,mh,0,gl.RGBA,colorType,null)
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR)
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE)
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
    }
    gl.bindRenderbuffer(gl.RENDERBUFFER,depth)
    gl.renderbufferStorage(gl.RENDERBUFFER,gl.DEPTH_COMPONENT24,mw,mh)
    gl.bindFramebuffer(gl.FRAMEBUFFER,reflection)
    gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,mirror,0)
    gl.framebufferRenderbuffer(gl.FRAMEBUFFER,gl.DEPTH_ATTACHMENT,gl.RENDERBUFFER,depth)
    if(gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE)throw Error('Reflection target unavailable')
    gl.bindFramebuffer(gl.FRAMEBUFFER,null)
    gl.viewport(0,0,width,height)
    gl.uniform2f(u.viewport,width,height)
    sx=scaleX
    vertical=scaleY
    gl.uniform2f(u.scale,sx,vertical)
  }
  window.drawWebGL=(x,y,z,transforms,track,nose,age,night,time,planar,seconds,disk,crossingZ,walking,trainSpeed)=>{
    const view=transforms.subarray(0,16)
    const camera=transforms.subarray(16,32)
    const clip=transforms.subarray(32)
    const light=1-.85*Math.sin(Math.PI*age)
    if(age>=.5){seconds=-1;night=disk=0}
    const day=illuminate(age>=.5,night)
    avatar.sun(day,time,age>=.5)
    gl.uniform3fv(u.feet,avatar.feet)
    gl.uniform3fv(u.wake,avatar.wake)
    gl.bindFramebuffer(gl.FRAMEBUFFER,avatarTarget)
    gl.viewport(0,0,512,512)
    gl.clear(gl.DEPTH_BUFFER_BIT)
    const projection=avatar.cast()
    gl.useProgram(program)
    gl.bindFramebuffer(gl.FRAMEBUFFER,null)
    gl.viewport(0,0,canvas.width,canvas.height)
    if(projection)gl.uniformMatrix4fv(u.avatarProjection,false,projection)
    gl.activeTexture(gl.TEXTURE1)
    gl.bindTexture(gl.TEXTURE_2D,detailsRenderer.tiles)
    gl.activeTexture(gl.TEXTURE6)
    gl.bindTexture(gl.TEXTURE_2D_ARRAY,detailsRenderer.scans)
    gl.activeTexture(gl.TEXTURE14)
    gl.bindTexture(gl.TEXTURE_2D,avatarDepth)
    gl.activeTexture(gl.TEXTURE12)
    gl.bindTexture(gl.TEXTURE_2D,banksMap)
    gl.activeTexture(gl.TEXTURE11)
    gl.bindTexture(gl.TEXTURE_2D,erosionMap)
    gl.activeTexture(gl.TEXTURE7)
    gl.bindTexture(array,terrain[0])
    gl.activeTexture(gl.TEXTURE8)
    gl.bindTexture(gl.TEXTURE_2D,marks)
    for(const unit of [9,10]){
      gl.activeTexture(gl.TEXTURE0+unit)
      gl.bindTexture(gl.TEXTURE_2D,white)
    }
    gl.activeTexture(gl.TEXTURE5)
    gl.bindTexture(array,terrain[1])
    gl.activeTexture(gl.TEXTURE0)
    const plane=y<0?hallLevel:trackLevel
    const crossing=age>0&&age<1
    const index=frameIndex*2%jitters.length
    const jitter=crossing?[0,0]:[2*jitters[index]/canvas.width,2*jitters[index+1]/canvas.height]
    // Reflect the eye and all three basis vectors. Reflected surfaces reverse winding.
    gl.uniformMatrix4fv(u.view,false,view)
    const right=[view[0],view[4],view[8]]
    const up=[view[1],view[5],view[9]]
    const forward=[-view[2],-view[6],-view[10]]
    function scene(reflected,level=plane,face=null){
      const detailView=face?'cube':!reflected?'main':level===plane?'mirror':'puddles'
      gl.uniform2fv(u.jitter,reflected?[0,0]:jitter)
      gl.uniform1f(u.clipHeight,level)
      const sign=reflected?-1:1
      gl.frontFace(reflected&&!face?gl.CW:gl.CCW)
      // Cube faces use another camera, but retain full surface and leaf shading.
      gl.uniform1i(u.alternateView,+reflected)
      gl.uniform1i(u.reflectionPass,+(reflected&&!face))
      gl.uniform3f(u.eclipse,face?-1:seconds,face?0:disk,crossingZ)
      gl.uniform1f(u.trainNose,face?-1000:nose)
      gl.uniform1f(u.time,face?0:time)
      gl.uniform1i(u.castsShadow,+(!face&&!!projection))
      gl.uniform3f(u.eye,x,reflected?2*level-y:y,z)
      for(const [location,[a,b,c]] of [[u.right,right],[u.up,up],[u.forward,forward]]){
        gl.uniform3f(location,a,b*sign,c)
      }
      if(face){
        gl.uniform3fv(u.eye,face.eye)
        gl.uniform3fv(u.right,face.axes[0])
        gl.uniform3fv(u.up,face.axes[1])
        gl.uniform3fv(u.forward,face.axes[2])
      }
      gl.clear(gl.DEPTH_BUFFER_BIT)
      gl.vertexAttrib3f(2,1,1,1)
      gl.bindVertexArray(null)
      gl.bindTexture(gl.TEXTURE_2D,eddies)
      gl.disable(gl.DEPTH_TEST)
      gl.disable(gl.BLEND)
      gl.uniform1i(u.skyPass,1)
      gl.drawArrays(gl.TRIANGLES,0,3)
      gl.uniform1i(u.skyPass,0)
      gl.enable(gl.DEPTH_TEST)
      gl.depthFunc(gl.LEQUAL)
      for(const transparent of [false,true]){
        if(reflected&&!face&&transparent)break
        if(transparent){
          gl.enable(gl.BLEND)
          gl.colorMask(true,true,true,false)
        }
        gl.depthMask(!transparent)
        for(const batch of batches){
          if((batch.fish||batch.studs)&&reflected&&!face)continue
          if(batch.ruins!==(age>=.5)||!!batch.transparent!==transparent)continue
          if(face&&batch.train)continue
          gl.uniform1i(u.isTrain,+!!batch.train)
          if(batch.twoSided||batch.plant>=0)gl.disable(gl.CULL_FACE)
          else gl.enable(gl.CULL_FACE)
          if(batch.decal)gl.enable(gl.POLYGON_OFFSET_FILL)
          gl.uniform3f(u.offset,batch.train?track:0,0,batch.train?nose:0)
          gl.uniform4fv(u.tint,batch.tint)
          gl.vertexAttrib3fv(4,batch.finish)
          gl.uniform1f(u.wear,batch.wear)
          gl.uniform1i(u.tile,batch.tile)
          gl.uniform1i(u.painted,batch.painted?1:0)
          gl.uniform1f(u.plant,batch.plant)
          gl.uniform1f(u.slides,batch.slides??0)
          gl.uniform1i(u.transparent,+transparent)
          gl.uniform1f(u.cutoff,batch.cutoff)
          gl.uniform1f(u.strength,batch.strength??0)
          gl.uniform1f(u.materialScan,batch.materialScan??0)
          gl.uniform3f(u.materialShape,batch.depth??0,batch.columns??0,batch.rows??0)
          gl.uniform1i(u.packedRoughness,+!!batch.packed)
          gl.uniform1i(u.facade,batch.facade?1:0)
          gl.uniform1i(u.measured,batch.measured?1:0)
          gl.uniform1i(u.crown,batch.crown?1:0)
          gl.uniform1i(u.steel,batch.steel?1:0)
          if(batch.tile||batch.strength||batch.measured){
            gl.activeTexture(gl.TEXTURE9)
            gl.bindTexture(gl.TEXTURE_2D,batch.normal)
            gl.activeTexture(gl.TEXTURE10)
            gl.bindTexture(gl.TEXTURE_2D,batch.rough)
            gl.activeTexture(gl.TEXTURE0)
          }
          gl.bindTexture(gl.TEXTURE_2D,batch.texture)
          gl.bindVertexArray(batch.vao)
          gl.uniform1i(u.studs,batch.instances?1:0)
          gl.uniform1i(u.drifter,+!!batch.poses)
          if(batch.detail)detailsRenderer.draw(batch.detail,detailView)
          else if(batch.studs){
            const row=batch.studs
            gl.drawElementsInstanced(gl.TRIANGLES,face?row.cubeCount:row.count,gl.UNSIGNED_SHORT,2*(face?row.cubeFirst:row.first),batch.instances)
          }else gl.drawElementsInstanced(gl.TRIANGLES,batch.count,batch.poses?gl.UNSIGNED_SHORT:gl.UNSIGNED_INT,0,batch.instances??1)
          if(batch.decal)gl.disable(gl.POLYGON_OFFSET_FILL)
        }
      }
      gl.disable(gl.CULL_FACE)
      gl.colorMask(true,true,true,true)
      gl.enable(gl.BLEND)
      gl.depthMask(true)
    }
    const reflectionCube=illuminateSurfaces(+(age>=.5),scene)
    gl.viewport(0,0,canvas.width,canvas.height)
    gl.uniform2f(u.viewport,canvas.width,canvas.height)
    gl.uniform2f(u.scale,sx,vertical)
    if(age>=.5&&planar){
      gl.bindFramebuffer(gl.FRAMEBUFFER,reflection)
      if(y>=0){
        gl.viewport(0,0,pw,ph)
        gl.uniform2f(u.viewport,pw,ph)
        // Platform puddles sit above the flooded tracks.
        gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,puddles,0)
        scene(true,.008)
        gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,mirror,0)
      }
      gl.viewport(0,0,mw,mh)
      gl.uniform2f(u.viewport,mw,mh)
      scene(true)
      gl.bindFramebuffer(gl.FRAMEBUFFER,null)
      gl.viewport(0,0,canvas.width,canvas.height)
      gl.uniform2f(u.viewport,canvas.width,canvas.height)
    }
    gl.bindFramebuffer(gl.FRAMEBUFFER,sceneTarget)
    gl.drawBuffers([gl.COLOR_ATTACHMENT0,gl.COLOR_ATTACHMENT1])
    scene(false)
    avatar.draw([x,y,z,depthRange[1],
      ...right.map((v,i)=>v*sx-forward[i]*jitter[0]),0,
      ...up.map((v,i)=>v*vertical-forward[i]*jitter[1]),0,
      ...forward,depthRange[0]],avatarDepth)
    const next=frameIndex%2
    const first=!previous||previous.summer!==(age>=.5)||crossing
    gl.useProgram(post)
    gl.bindVertexArray(null)
    gl.uniform3f(c.eye,x,y,z)
    gl.uniformMatrix4fv(c.camera,false,camera)
    gl.uniform2fv(c.jitter,jitter)
    gl.uniform1i(c.firstFrame,+first)
    gl.uniform1f(c.walking,walking)
    gl.uniform1i(c.castsShadow,+!!projection)
    if(projection)gl.uniformMatrix4fv(c.avatarProjection,false,projection)
    if(!first)gl.uniformMatrix4fv(c.previousClipMatrix,false,previous.clip)
    gl.uniform3f(c.train,track,nose,trainSpeed)
    previous=crossing?null:{clip,summer:age>=.5}
    if(!crossing)frameIndex++
    gl.uniformMatrix4fv(c.sunMatrix,false,day.projection)
    gl.activeTexture(gl.TEXTURE14)
    gl.bindTexture(gl.TEXTURE_3D,day.probes)
    gl.uniform3fv(c.eyes,avatar.eyes)
    gl.uniform3fv(c.neck,avatar.neck)
    gl.uniform1f(c.density,day.density)
    gl.uniform1f(c.fall,day.fall)
    gl.uniform3fv(c.power,day.power)
    gl.uniform3fv(c.sun,day.sun)
    gl.uniform3fv(c.fogColor,day.fog)
    gl.uniform2f(c.scale,sx,vertical)
    gl.uniform2f(c.levels,trackLevel,hallLevel)
    gl.uniform1i(c.planar,+planar)
    gl.uniform2f(c.puddleShare,pw/mw,ph/mh)
    gl.uniform4fv(c.footsteps,footsteps)
    gl.uniform1f(c.time,time)
    gl.uniform1f(c.light,light)
    gl.uniform1f(c.night,night)
    gl.uniform2f(c.eclipse,seconds,disk)
    gl.uniform1i(c.summer,+(age>=.5))
    // Hold exposure through the crossing, as post_still does on WebGPU.
    const now=Math.fround(time)
    gl.uniform1f(c.elapsed,crossing?0:now-(lastTime??0))
    lastTime=now
    gl.activeTexture(gl.TEXTURE10)
    gl.bindTexture(gl.TEXTURE_CUBE_MAP,reflectionCube)
    gl.bindFramebuffer(gl.FRAMEBUFFER,shaftTarget)
    for(const [unit,map] of [[0,dry],[1,hdr?surfaceData:sceneDepth],[3,white],[4,hdr?white:surfaceData],[5,first?white:history[1-next]],[6,planar&&age>=.5?mirror:white],[7,planar&&age>=.5&&y>=0?puddles:white],[8,waves],[9,white],[11,erosionMap],[12,banksMap],[13,avatarDepth]]){
      gl.activeTexture(gl.TEXTURE0+unit)
      gl.bindTexture(gl.TEXTURE_2D,map)
    }
    gl.disable(gl.DEPTH_TEST)
    gl.disable(gl.BLEND)
    gl.viewport(0,0,Math.ceil(canvas.width/4),Math.ceil(canvas.height/4))
    gl.uniform1i(c.stage,3)
    gl.drawArrays(gl.TRIANGLES,0,3)
    // Units 3 and 9 hold incident light and its reprojection data until the final pass.
    function bindIndirect(pass){
      gl.activeTexture(gl.TEXTURE3)
      gl.bindTexture(gl.TEXTURE_2D,pass.light)
      gl.activeTexture(gl.TEXTURE9)
      gl.bindTexture(gl.TEXTURE_2D,pass.info)
    }
    bindIndirect(indirect[1-next])
    gl.bindFramebuffer(gl.FRAMEBUFFER,indirect[next].target)
    gl.drawBuffers([gl.COLOR_ATTACHMENT0,gl.COLOR_ATTACHMENT1])
    gl.viewport(0,0,Math.ceil(canvas.width/2),Math.ceil(canvas.height/2))
    gl.uniform1i(c.stage,4)
    gl.drawArrays(gl.TRIANGLES,0,3)
    gl.bindFramebuffer(gl.FRAMEBUFFER,currentTarget)
    bindIndirect(indirect[next])
    gl.viewport(0,0,canvas.width,canvas.height)
    gl.uniform1i(c.stage,5)
    gl.drawArrays(gl.TRIANGLES,0,3)
    if(age>=.5){
      gl.bindFramebuffer(gl.FRAMEBUFFER,waterTarget)
      gl.activeTexture(gl.TEXTURE0)
      gl.bindTexture(gl.TEXTURE_2D,currentFrame)
      gl.uniform1i(c.stage,7)
      gl.drawArrays(gl.TRIANGLES,0,3)
    }
    gl.enable(gl.BLEND)
    gl.bindFramebuffer(gl.FRAMEBUFFER,meterTarget)
    gl.activeTexture(gl.TEXTURE4)
    gl.bindTexture(gl.TEXTURE_2D,age>=.5?dry:currentFrame)
    gl.viewport(0,0,1,1)
    gl.uniform1i(c.stage,1)
    gl.drawArrays(gl.TRIANGLES,0,3)
    gl.bindFramebuffer(gl.FRAMEBUFFER,historyTargets[next])
    gl.viewport(0,0,canvas.width,canvas.height)
    gl.uniform1i(c.stage,6)
    gl.drawArrays(gl.TRIANGLES,0,3)
    gl.bindFramebuffer(gl.FRAMEBUFFER,bloomTarget)
    gl.activeTexture(gl.TEXTURE5)
    gl.bindTexture(gl.TEXTURE_2D,history[next])
    gl.activeTexture(gl.TEXTURE13)
    gl.bindTexture(gl.TEXTURE_2D,bloom)
    gl.uniform1i(c.stage,2)
    // A separate attachment keeps the sampled mip chain out of the draw framebuffer.
    for(let i=0;i<bloomLevels;i++){
      const w=Math.max(1,canvas.width>>(i+1)),h=Math.max(1,canvas.height>>(i+1))
      gl.viewport(0,0,w,h)
      gl.uniform1i(c.bloomLevel,i)
      gl.drawArrays(gl.TRIANGLES,0,3)
      gl.copyTexSubImage2D(gl.TEXTURE_2D,i,0,0,0,0,w,h)
    }
    gl.bindFramebuffer(gl.FRAMEBUFFER,null)
    // Unit 4 is shared with the sky panorama on the next scene pass.
    gl.activeTexture(gl.TEXTURE4)
    gl.bindTexture(gl.TEXTURE_2D,day.sky)
    // The final pass reads exposure from the unit used for track reflections.
    gl.activeTexture(gl.TEXTURE6)
    gl.bindTexture(gl.TEXTURE_2D,meter)
    gl.activeTexture(gl.TEXTURE3)
    gl.bindTexture(gl.TEXTURE_2D,indirect[next].info)
    gl.activeTexture(gl.TEXTURE9)
    gl.bindTexture(gl.TEXTURE_2D,shafts)
    gl.activeTexture(gl.TEXTURE0)
    gl.viewport(0,0,canvas.width,canvas.height)
    gl.uniform1i(c.stage,0)
    gl.enable(gl.DEPTH_TEST)
    gl.depthFunc(gl.ALWAYS)
    gl.drawArrays(gl.TRIANGLES,0,3)
    gl.depthFunc(gl.LESS)
    gl.useProgram(program)
  }
  return true
}
