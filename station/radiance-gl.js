import reflections from '../render/generated/reflections.glsl?raw'

// Right, up and forward in WebGL cube face order.
const faces=[
  [[0,0,-1],[0,-1,0],[1,0,0]],[[0,0,1],[0,-1,0],[-1,0,0]],
  [[1,0,0],[0,0,1],[0,1,0]],[[1,0,0],[0,0,-1],[0,-1,0]],
  [[1,0,0],[0,-1,0],[0,0,1]],[[-1,0,0],[0,-1,0],[0,0,-1]]
]

export function radianceGL(gl,link,screen,program,u,hdr){
  const filter=link(gl,screen,`#version 300 es
    precision highp float;
    precision highp int;
    in vec2 uv;
    out vec4 pixel;
    uniform highp samplerCube source;
    const bool hdr=${hdr};
    uniform mat3 basis;
    uniform float fraction;
    uniform bool integrate;
    vec3 cubeLight_0(vec3 dir,float lod){
      vec3 c=textureLod(source,dir,lod).rgb;
      return hdr?c:c/max(vec3(.005),1.-c);
    }
    ${reflections}
    void main(){
      vec3 dir=basis*vec3(uv*2.-1.,1);
      vec3 color=stationPrefilter_0(dir,fraction,float(textureSize(source,0).x),integrate);
      pixel=vec4(hdr?color:color/(1.+color),1.);
    }`)
  const integrate=gl.getUniformLocation(filter,'integrate')
  const basis=gl.getUniformLocation(filter,'basis'),fraction=gl.getUniformLocation(filter,'fraction')
  const volumes=[],captures=[],dfg=gl.createTexture(),cube=gl.TEXTURE_CUBE_MAP
  let eye,size,levels,captureSize,integratedLevel,strength
  gl.uniform1i(u.dfgTable,13)
  gl.uniform1i(u.reflectionCube,15)
  window.stationRadiance=(bytes,width,position,resolution,count,extent,integrated,mirror)=>{
    captureSize=extent
    integratedLevel=integrated
    strength=mirror
    eye=position
    size=resolution
    levels=count
    gl.bindTexture(gl.TEXTURE_2D,dfg)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false)
    gl.texImage2D(gl.TEXTURE_2D,0,gl.RG16F,width,width,0,gl.RG,gl.HALF_FLOAT,new Uint16Array(bytes.buffer,bytes.byteOffset,bytes.byteLength/2))
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
  }
  window.stationCubes=(era,level,count,w,h,d,bytes)=>{
    const target=gl.TEXTURE_3D
    if(!level)volumes[era]=gl.createTexture()
    gl.bindTexture(target,volumes[era])
    if(!level){
      gl.texStorage3D(target,count,gl.RGBA8,w,h,d)
      gl.texParameteri(target,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)
      for(const axis of [gl.TEXTURE_WRAP_S,gl.TEXTURE_WRAP_T,gl.TEXTURE_WRAP_R])gl.texParameteri(target,axis,gl.CLAMP_TO_EDGE)
    }
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false)
    gl.texSubImage3D(target,level,0,0,0,w,h,d,gl.RGBA,gl.UNSIGNED_BYTE,bytes)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true)
  }
  function allocate(extent,count){
    const texture=gl.createTexture()
    gl.bindTexture(cube,texture)
    gl.texStorage2D(cube,count,hdr&&extent>1?gl.RGBA16F:gl.RGBA8,extent,extent)
    gl.texParameteri(cube,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)
    return texture
  }
  const empty=allocate(1,1)
  gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false)
  for(let i=0;i<6;i++)gl.texSubImage2D(gl.TEXTURE_CUBE_MAP_POSITIVE_X+i,0,0,0,1,1,gl.RGBA,gl.UNSIGNED_BYTE,new Uint8Array(4))
  gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true)
  function capture(scene){
    const target=gl.createFramebuffer(),depth=gl.createRenderbuffer()
    gl.bindFramebuffer(gl.FRAMEBUFFER,target)
    gl.bindRenderbuffer(gl.RENDERBUFFER,depth)
    gl.renderbufferStorage(gl.RENDERBUFFER,gl.DEPTH_COMPONENT24,captureSize,captureSize)
    gl.framebufferRenderbuffer(gl.FRAMEBUFFER,gl.DEPTH_ATTACHMENT,gl.RENDERBUFFER,depth)
    const original=allocate(captureSize,1)
    gl.uniform1f(u.mirrorStrength,0)
    gl.uniform2f(u.scale,1,1)
    gl.uniform2f(u.viewport,captureSize,captureSize)
    gl.viewport(0,0,captureSize,captureSize)
    faces.forEach((axes,i)=>{
      gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_CUBE_MAP_POSITIVE_X+i,original,0)
      scene(true,-1000,{eye,axes})
    })
    gl.framebufferRenderbuffer(gl.FRAMEBUFFER,gl.DEPTH_ATTACHMENT,gl.RENDERBUFFER,null)
    const source=allocate(size,1+Math.floor(Math.log2(size)))
    const result=allocate(size,levels)
    // Scene alpha encodes diffuse reflectance, never coverage for the cube filter.
    gl.disable(gl.BLEND)
    gl.useProgram(filter)
    gl.bindVertexArray(null)
    function filterLevel(input,output,j){
      gl.bindTexture(cube,input)
      gl.viewport(0,0,size>>j,size>>j)
      gl.uniform1i(integrate,+(j>=integratedLevel))
      gl.uniform1f(fraction,j/(levels-1))
      faces.forEach((axes,i)=>{
        gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_CUBE_MAP_POSITIVE_X+i,output,j)
        gl.uniformMatrix3fv(basis,false,axes.flat())
        gl.drawArrays(gl.TRIANGLES,0,3)
      })
    }
    filterLevel(original,source,0)
    gl.bindTexture(cube,source)
    gl.generateMipmap(cube)
    for(let j=0;j<levels;j++)filterLevel(source,result,j)
    gl.deleteTexture(original)
    gl.deleteFramebuffer(target)
    gl.deleteRenderbuffer(depth)
    gl.deleteTexture(source)
    gl.enable(gl.BLEND)
    gl.useProgram(program)
    return result
  }
  return (era,scene)=>{
    gl.activeTexture(gl.TEXTURE13)
    gl.bindTexture(gl.TEXTURE_2D,dfg)
    gl.activeTexture(gl.TEXTURE15)
    gl.bindTexture(gl.TEXTURE_3D,volumes[era])
    gl.bindTexture(cube,empty)
    gl.activeTexture(gl.TEXTURE0)
    captures[era]??=capture(scene)
    gl.activeTexture(gl.TEXTURE15)
    gl.uniform1f(u.mirrorStrength,strength)
    gl.bindTexture(cube,captures[era])
    gl.activeTexture(gl.TEXTURE0)
    return captures[era]
  }
}
