import {avatarRenderer} from './avatar-gl.js'
// The compatibility renderer consumes the same world-space batches as WebGPU.
const vertex=`#version 300 es
layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in vec3 color;
layout(location=3) in vec2 uv;
uniform vec3 eye, offset, right, up, forward;
uniform vec2 scale;
out vec3 lit;
out vec2 st;
out float depth;
void main(){
  vec3 p=position+offset-eye;
  depth=dot(forward,p);
  gl_Position=vec4(vec2(dot(right,p),dot(up,p))*scale,depth*1.0001-.08,depth);
  lit=color*(.57+.43*dot(normal,vec3(.48,.8,.36)));
  st=uv;
}`
const fragment=`#version 300 es
precision highp float;
in vec3 lit;
in vec2 st;
in float depth;
uniform sampler2D picture;
uniform vec4 tint;
uniform vec3 sky;
uniform float light;
out vec4 pixel;
void main(){
  vec4 tex=texture(picture,st);
  if(tex.a<.35) discard;
  vec3 rgb=sqrt(max(lit*tint.rgb,vec3(0)))*tex.rgb*light;
  pixel=vec4(mix(rgb,sky,smoothstep(25.,230.,depth)),tex.a*tint.a);
}`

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
  const program=link(gl,vertex,fragment)
  gl.useProgram(program)
  const u={}
  for(const name of ['eye','offset','right','up','forward','scale','tint','sky','light']){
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
  window.uploadWebGL=(train,ruins,pos,n,normals,colors,uv,indices,count,image,file,r,g,b,a,decal)=>{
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
    image??=surfaces.get(file)
    if(image&&uv)attribute(3,uv,2)
    upload(gl.ELEMENT_ARRAY_BUFFER,new Uint32Array(memory.buffer,indices,count))
    batches.push({vao,train,ruins,count,texture:texture(image),tint:[r,g,b,a],decal})
  }
  const avatar=window.avatarGL=avatarRenderer(gl,link,white)
  gl.useProgram(program)
  let sx,vertical
  window.resizeWebGL=(width,height,fov)=>{
    canvas.width=width
    canvas.height=height
    gl.viewport(0,0,width,height)
    const focal=1/Math.tan(fov*Math.PI/360)
    sx=focal*height/width
    vertical=focal
    gl.uniform2f(u.scale,sx,vertical)
  }
  window.drawWebGL=(x,y,z,yaw,pitch,roll,track,nose,age,night)=>{
    const sy=Math.sin(yaw),cy=Math.cos(yaw),sp=Math.sin(pitch),cp=Math.cos(pitch)
    const sr=Math.sin(roll),cr=Math.cos(roll)
    gl.uniform3f(u.eye,x,y,z)
    gl.uniform3f(u.forward,-sy*cp,sp,-cy*cp)
    gl.uniform3f(u.right,cy*cr+sy*sp*sr,cp*sr,-sy*cr+cy*sp*sr)
    gl.uniform3f(u.up,sy*sp*cr-cy*sr,cp*cr,cy*sp*cr+sy*sr)
    const light=(1-.7*night)*(1-.85*Math.sin(Math.PI*age))
    const sky=[.65*light,.8*light,.91*light]
    gl.uniform3fv(u.sky,sky)
    gl.uniform1f(u.light,light)
    gl.clearColor(...sky,1)
    gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT)
    gl.vertexAttrib3f(2,1,1,1)
    for(const transparent of [false,true]){
      gl.depthMask(!transparent)
      for(const batch of batches){
        if(batch.ruins!==(age>=.5)||(batch.tint[3]<1)!==transparent)continue
        if(batch.decal)gl.enable(gl.POLYGON_OFFSET_FILL)
        gl.uniform3f(u.offset,batch.train?track:0,0,batch.train?nose:0)
        gl.uniform4fv(u.tint,batch.tint)
        gl.bindTexture(gl.TEXTURE_2D,batch.texture)
        gl.bindVertexArray(batch.vao)
        gl.drawElements(gl.TRIANGLES,batch.count,gl.UNSIGNED_INT,0)
        if(batch.decal)gl.disable(gl.POLYGON_OFFSET_FILL)
      }
    }
    gl.depthMask(true)
    avatar.draw([x,y,z,.08,
      (cy*cr+sy*sp*sr)*sx,cp*sr*sx,(-sy*cr+cy*sp*sr)*sx,0,
      (sy*sp*cr-cy*sr)*vertical,cp*cr*vertical,(cy*sp*cr+sy*sr)*vertical,0,
      -sy*cp,sp,-cy*cp,1.0001],light)
    gl.useProgram(program)
  }
  return true
}
