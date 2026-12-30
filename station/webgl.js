import lighting from '../render/generated/environment.glsl?raw'
import surface from './environment.frag.glsl?raw'
import {daylight} from './daylight.js'
import {avatarRenderer} from './avatar-gl.js'
// The compatibility renderer consumes the same world-space batches as WebGPU.
const vertex=`#version 300 es
layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in vec3 color;
layout(location=3) in vec2 uv;
layout(location=4) in vec3 coating;
out vec3 finish;
uniform vec3 eye, offset, right, up, forward;
uniform vec2 scale;
uniform bool skyPass;
out vec3 world, direction, albedo;
out vec2 st;
void main(){
  world=position+offset;
  vec3 p=world-eye;
  float depth=dot(forward,p);
  gl_Position=vec4(vec2(dot(right,p),dot(up,p))*scale,depth*1.0001-.08,depth);
  direction=normal;
  albedo=color;
  finish=coating;
  st=uv;
  if(skyPass){
    vec2 corner=vec2((gl_VertexID&1)*4-1,(gl_VertexID>>1)*4-1);
    direction=forward+right*corner.x/scale.x+up*corner.y/scale.y;
    gl_Position=vec4(corner,1.,1.);
  }
}`
const fragment=`#version 300 es
precision highp float;
${lighting}
${surface}`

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
  const gl=canvas.getContext('webgl2',{alpha:false,antialias:true})
  if(!gl)return false
  const film=link(gl,`#version 300 es
    out vec2 uv;
    void main(){
      uv=vec2((gl_VertexID&1)*2,(gl_VertexID>>1)*2);
      gl_Position=vec4(uv*2.-1.,0.,1.);
    }`,`#version 300 es
    precision highp float;
    uniform sampler2D frame;
    in vec2 uv;
    out vec4 pixel;
    void main(){
      vec3 center=textureLod(frame,uv,0.).rgb;
      vec3 soft=textureLod(frame,uv,1.).rgb;
      vec3 wide=textureLod(frame,uv,3.).rgb;
      vec3 glow=max(soft-.62,0.)*.12+max(wide-.52,0.)*.18;
      pixel=vec4(mix(center,soft,.21)+glow,1.);
    }`)
  const frame=gl.createTexture()
  gl.bindTexture(gl.TEXTURE_2D,frame)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
  const program=link(gl,vertex,fragment)
  gl.useProgram(program)
  const u={}
  for(const name of ['eye','offset','right','up','forward','scale','tint','skyPass','light','sunMatrix','sun','power','fogColor','glow','density','fall','summer','night','lamps','shadow','probes','panorama','tile','water','time','viewport','moss','mirror','clipHeight','reflectionPass']){
    u[name]=gl.getUniformLocation(program,name)
  }
  gl.enable(gl.DEPTH_TEST)
  gl.enable(gl.BLEND)
  gl.blendFunc(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA)
  gl.polygonOffset(-1,-1)
  const sources=import.meta.glob('../texture-sources/surfaces/*_diff_*.jpg',{eager:true,import:'default'})
  const surfaces=new Map()
  for(const [path,url] of Object.entries(sources)){
    const image=new Image()
    image.src=url
    surfaces.set(path.split('/').pop().split('_diff_')[0],image)
  }
  const textures=new WeakMap(),batches=[]
  const illuminate=daylight(gl,link,program,u,batches)
  const white=gl.createTexture()
  function solid(id){
    gl.bindTexture(gl.TEXTURE_2D,id)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false)
    gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,1,1,0,gl.RGBA,gl.UNSIGNED_BYTE,new Uint8Array(4).fill(255))
    gl.generateMipmap(gl.TEXTURE_2D)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true)
  }
  solid(white)
  // Cap the diffuse atlases while both years and the avatar share GPU memory.
  const scratch=document.createElement('canvas')
  function texture(image){
    if(!image)return white
    if(textures.has(image))return textures.get(image)
    if(image instanceof HTMLImageElement&&image.complete&&!image.naturalWidth)return white
    const id=gl.createTexture()
    function copy(){
      gl.bindTexture(gl.TEXTURE_2D,id)
      const scale=1536/Math.max(image.width,image.height)
      if(scale<1){
        scratch.width=Math.max(1,Math.round(image.width*scale))
        scratch.height=Math.max(1,Math.round(image.height*scale))
        scratch.getContext('2d').drawImage(image,0,0,scratch.width,scratch.height)
      }
      gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,scale<1?scratch:image)
      gl.generateMipmap(gl.TEXTURE_2D)
    }
    if(image instanceof HTMLImageElement&&!image.complete){
      // The station can finish building before a surface image arrives.
      solid(id)
      image.addEventListener('load',copy,{once:true})
    }else copy()
    textures.set(image,id)
    return id
  }
  // Typed views must never survive a call back into Wasm (the heap can grow).
  window.uploadWebGL=(train,ruins,pos,n,normals,colors,uv,indices,count,image,file,r,g,b,a,decal,roughness,metalness,glow,finishes,cutoff,floor,edge,twoSided)=>{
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
    if(image&&uv)attribute(3,uv,2)
    upload(gl.ELEMENT_ARRAY_BUFFER,new Uint32Array(memory.buffer,indices,count))
    batches.push({vao,train,ruins,count,texture:texture(image),tint:[r,g,b,a],finish:[roughness,metalness,glow],cutoff,twoSided,tile:floor?1:edge?2:0,decal})
  }
  let trackLevel,hallLevel
  window.stationPools=(pools,track,hall)=>{
    trackLevel=track
    hallLevel=hall
    const positions=[],indices=[]
    function pool(x,z,right,far,y){
      const base=positions.length/3
      positions.push(x,y,z,x,y,far,right,y,far,right,y,z)
      indices.push(base,base+1,base+2,base,base+2,base+3)
    }
    for(let i=0;i<pools.length;i+=4)pool(...pools.subarray(i,i+4),track)
    pool(-5.7,-38.5,3.8,-16,hall)
    const vao=gl.createVertexArray()
    gl.bindVertexArray(vao)
    gl.bindBuffer(gl.ARRAY_BUFFER,gl.createBuffer())
    gl.bufferData(gl.ARRAY_BUFFER,new Float32Array(positions),gl.STATIC_DRAW)
    gl.enableVertexAttribArray(0)
    gl.vertexAttribPointer(0,3,gl.FLOAT,false,0,0)
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,gl.createBuffer())
    gl.bufferData(gl.ELEMENT_ARRAY_BUFFER,new Uint32Array(indices),gl.STATIC_DRAW)
    batches.push({vao,water:true,ruins:true,count:indices.length,texture:white,tint:[1,1,1,.79],finish:[.4,0,0],tile:0})
  }
  gl.uniform1i(u.moss,5)
  const moss=texture(surfaces.get('concrete_moss'))
  const avatar=window.avatarGL=avatarRenderer(gl,link,white)
  gl.useProgram(program)
  const reflection=gl.createFramebuffer(),mirror=gl.createTexture(),depth=gl.createRenderbuffer()
  gl.uniform1i(u.mirror,6)
  let sx,vertical,mw,mh
  window.resizeWebGL=(width,height,fov)=>{
    canvas.width=width
    canvas.height=height
    gl.bindTexture(gl.TEXTURE_2D,frame)
    gl.texImage2D(gl.TEXTURE_2D,0,gl.RGB,width,height,0,gl.RGB,gl.UNSIGNED_BYTE,null)
    mw=Math.max(1,width>>1)
    mh=Math.max(1,height>>1)
    gl.bindTexture(gl.TEXTURE_2D,mirror)
    gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,mw,mh,0,gl.RGBA,gl.UNSIGNED_BYTE,null)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
    gl.bindRenderbuffer(gl.RENDERBUFFER,depth)
    gl.renderbufferStorage(gl.RENDERBUFFER,gl.DEPTH_COMPONENT24,mw,mh)
    gl.bindFramebuffer(gl.FRAMEBUFFER,reflection)
    gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,mirror,0)
    gl.framebufferRenderbuffer(gl.FRAMEBUFFER,gl.DEPTH_ATTACHMENT,gl.RENDERBUFFER,depth)
    if(gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE)throw Error('Reflection target unavailable')
    gl.bindFramebuffer(gl.FRAMEBUFFER,null)
    gl.viewport(0,0,width,height)
    gl.uniform2f(u.viewport,width,height)
    const focal=1/Math.tan(fov*Math.PI/360)
    sx=focal*height/width
    vertical=focal
    gl.uniform2f(u.scale,sx,vertical)
  }
  window.drawWebGL=(x,y,z,yaw,pitch,roll,track,nose,age,night)=>{
    const sy=Math.sin(yaw),cy=Math.cos(yaw),sp=Math.sin(pitch),cp=Math.cos(pitch)
    const sr=Math.sin(roll),cr=Math.cos(roll)
    const light=(1-.7*night)*(1-.85*Math.sin(Math.PI*age))
    illuminate(age>=.5,night)
    gl.uniform1f(u.time,performance.now()*.001)
    gl.activeTexture(gl.TEXTURE5)
    gl.bindTexture(gl.TEXTURE_2D,moss)
    gl.activeTexture(gl.TEXTURE0)
    gl.uniform1f(u.light,light)
    const plane=y<0?hallLevel:trackLevel
    gl.uniform1f(u.clipHeight,plane)
    // Reflect the eye and all three basis vectors. Reflected surfaces reverse winding.
    function scene(reflected){
      const sign=reflected?-1:1
      gl.frontFace(reflected?gl.CW:gl.CCW)
      gl.uniform1i(u.reflectionPass,+reflected)
      gl.uniform3f(u.eye,x,reflected?2*plane-y:y,z)
      gl.uniform3f(u.forward,-sy*cp,sp*sign,-cy*cp)
      gl.uniform3f(u.right,cy*cr+sy*sp*sr,cp*sr*sign,-sy*cr+cy*sp*sr)
      gl.uniform3f(u.up,sy*sp*cr-cy*sr,cp*cr*sign,cy*sp*cr+sy*sr)
      gl.clear(gl.DEPTH_BUFFER_BIT)
      gl.vertexAttrib3f(2,1,1,1)
      gl.bindVertexArray(null)
      gl.bindTexture(gl.TEXTURE_2D,white)
      gl.disable(gl.DEPTH_TEST)
      gl.uniform1i(u.skyPass,1)
      gl.drawArrays(gl.TRIANGLES,0,3)
      gl.uniform1i(u.skyPass,0)
      gl.enable(gl.DEPTH_TEST)
      for(const transparent of [false,true]){
        if(reflected&&transparent)break
        gl.depthMask(!transparent)
        for(const batch of batches){
          if(batch.ruins!==(age>=.5)||(batch.tint[3]<1)!==transparent)continue
          if(batch.decal)gl.enable(gl.POLYGON_OFFSET_FILL)
          gl.uniform3f(u.offset,batch.train?track:0,0,batch.train?nose:0)
          gl.uniform4fv(u.tint,batch.tint)
          gl.vertexAttrib3fv(4,batch.finish)
          gl.uniform1i(u.tile,batch.tile)
          gl.uniform1i(u.water,batch.water?1:0)
          gl.bindTexture(gl.TEXTURE_2D,batch.texture)
          gl.bindVertexArray(batch.vao)
          gl.drawElements(gl.TRIANGLES,batch.count,gl.UNSIGNED_INT,0)
          if(batch.decal)gl.disable(gl.POLYGON_OFFSET_FILL)
        }
      }
      gl.depthMask(true)
    }
    if(age>=.5){
      gl.activeTexture(gl.TEXTURE6)
      gl.bindTexture(gl.TEXTURE_2D,white)
      gl.activeTexture(gl.TEXTURE0)
      gl.bindFramebuffer(gl.FRAMEBUFFER,reflection)
      gl.viewport(0,0,mw,mh)
      gl.uniform2f(u.viewport,mw,mh)
      scene(true)
      gl.bindFramebuffer(gl.FRAMEBUFFER,null)
      gl.viewport(0,0,canvas.width,canvas.height)
      gl.uniform2f(u.viewport,canvas.width,canvas.height)
    }
    gl.activeTexture(gl.TEXTURE6)
    gl.bindTexture(gl.TEXTURE_2D,mirror)
    gl.activeTexture(gl.TEXTURE0)
    scene(false)
    avatar.draw([x,y,z,.08,
      (cy*cr+sy*sp*sr)*sx,cp*sr*sx,(-sy*cr+cy*sp*sr)*sx,0,
      (sy*sp*cr-cy*sr)*vertical,cp*cr*vertical,(cy*sp*cr+sy*sr)*vertical,0,
      -sy*cp,sp,-cy*cp,1.0001],light*(age>=.5 ? .63 : .78))
    // Resolve the multisampled canvas once, including the avatar.
    gl.useProgram(film)
    gl.bindVertexArray(null)
    gl.bindTexture(gl.TEXTURE_2D,frame)
    gl.copyTexSubImage2D(gl.TEXTURE_2D,0,0,0,0,0,canvas.width,canvas.height)
    gl.generateMipmap(gl.TEXTURE_2D)
    gl.disable(gl.DEPTH_TEST)
    gl.drawArrays(gl.TRIANGLES,0,3)
    gl.enable(gl.DEPTH_TEST)
    gl.useProgram(program)
  }
  return true
}
