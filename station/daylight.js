import {drawRanges} from './detail-gl.js'
import foliage from '../render/generated/foliage.glsl?raw'
// Depth and probes are constant for each era. Reuse one shadow target across crossings.
export function daylight(gl,link,program,u,batches,bptc){
  const years=[],skies=[],lamps=new Float32Array(72*4)
  const depthProgram=link(gl,`#version 300 es
    ${foliage}
    uniform bool sway;
    layout(location=0) in vec3 position;
    layout(location=3) in vec2 uv;
    layout(location=5) in mat4 instance;
    uniform bool studs;
    out vec2 st;
    uniform mat4 sunMatrix;
    void main(){
      st=uv;
      vec3 p=sway?stationFlutter_0(position,uv.y,0.):position;
      vec4 q=sunMatrix*(studs?instance*vec4(position,1):vec4(p,1));
      gl_Position=vec4(q.xy,1.-2.*q.z,1.);
    }`,`#version 300 es
    precision highp float;
    in vec2 st;
    uniform highp sampler2D picture;
    uniform float cutoff;
    void main(){if(cutoff>0.&&texture(picture,st).a<=cutoff)discard;}`)
  const sway=gl.getUniformLocation(depthProgram,'sway')
  const studs=gl.getUniformLocation(depthProgram,'studs')
  const threshold=gl.getUniformLocation(depthProgram,'cutoff')
  const matrix=gl.getUniformLocation(depthProgram,'sunMatrix')
  // Shadow silhouettes use the same clamped mask sampler for every leaf atlas.
  const mask=gl.createSampler()
  gl.samplerParameteri(mask,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)
  gl.samplerParameteri(mask,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE)
  gl.samplerParameteri(mask,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
  const aniso=gl.getExtension('EXT_texture_filter_anisotropic')
  if(aniso)gl.samplerParameterf(mask,aniso.TEXTURE_MAX_ANISOTROPY_EXT,Math.min(8,gl.getParameter(aniso.MAX_TEXTURE_MAX_ANISOTROPY_EXT)))
  const limit=gl.getParameter(gl.MAX_TEXTURE_SIZE)
  const width=Math.min(8192,limit),height=Math.min(4096,limit)
  const shadow=gl.createTexture(),target=gl.createFramebuffer()
  gl.bindTexture(gl.TEXTURE_2D,shadow)
  gl.texStorage2D(gl.TEXTURE_2D,1,gl.DEPTH_COMPONENT24,width,height)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.NEAREST)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.NEAREST)
  gl.bindFramebuffer(gl.FRAMEBUFFER,target)
  gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.DEPTH_ATTACHMENT,gl.TEXTURE_2D,shadow,0)
  gl.drawBuffers([gl.NONE])
  gl.readBuffer(gl.NONE)
  if(gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE)throw Error('Station shadow map unavailable')
  gl.bindFramebuffer(gl.FRAMEBUFFER,null)
  gl.uniform1i(u.shadow,2)
  gl.uniform1i(u.panorama,4)
  window.stationSky=(era,file,width,height)=>{
    const sky=skies[era]=gl.createTexture()
    gl.bindTexture(gl.TEXTURE_2D,sky)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false)
    if(bptc){
      gl.compressedTexImage2D(gl.TEXTURE_2D,0,bptc.COMPRESSED_RGB_BPTC_UNSIGNED_FLOAT_EXT,width,height,0,file)
    }else{
      const rgbe=new Uint8Array(file),rgb=new Float32Array(rgbe.length)
      for(let i=0;i<rgbe.length;i+=4){
        const gain=2**(rgbe[i+3]-128)/255
        for(let j=0;j<3;j++)rgb[i+j]=rgbe[i+j]*gain
      }
      gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA16F,512,256,0,gl.RGBA,gl.FLOAT,rgb)
    }
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR)
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.LINEAR)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true)
  }
  gl.uniform1i(u.probes,3)
  window.stationLamp=(i,from,reach,to,day,color)=>lamps.set([...from,reach,...to,+day,...color,0],12*i)
  window.stationLight=(era,file,projection,sun,power,fog,density,glow,fall,nightFog,nightDensity)=>{
    const probes=gl.createTexture()
    gl.bindTexture(gl.TEXTURE_3D,probes)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false)
    gl.texImage3D(gl.TEXTURE_3D,0,gl.RGBA16F,192,12,224,0,gl.RGBA,gl.HALF_FLOAT,new Uint16Array(file))
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true)
    gl.texParameteri(gl.TEXTURE_3D,gl.TEXTURE_MIN_FILTER,gl.LINEAR)
    gl.texParameteri(gl.TEXTURE_3D,gl.TEXTURE_MAG_FILTER,gl.LINEAR)
    const sunBlock=new Float32Array(16)
    for(let row=0;row<3;row++){
      for(let col=0;col<4;col++)sunBlock[4*row+col]=projection[4*col+row]
    }
    sunBlock.set([width,height],12)
    years[era]={sunBlock,probes,projection,sun,power,fog,density,glow,fall,nightFog,nightDensity}
  }
  let current
  return (summer,night)=>{
    const d=years[+summer]
    if(current!==d){
      current=d
      gl.useProgram(depthProgram)
      gl.uniformMatrix4fv(matrix,false,d.projection)
      gl.bindFramebuffer(gl.FRAMEBUFFER,target)
      gl.viewport(0,0,width,height)
      gl.clear(gl.DEPTH_BUFFER_BIT)
      gl.depthFunc(gl.LEQUAL)
      gl.cullFace(gl.FRONT)
      gl.bindSampler(0,mask)
      for(const batch of batches){
        if(batch.train||batch.ruins!==summer||!batch.casts)continue
        if(!batch.twoSided)gl.enable(gl.CULL_FACE)
        gl.uniform1i(sway,+!!batch.sways)
        gl.uniform1f(threshold,batch.cutoff)
        gl.bindTexture(gl.TEXTURE_2D,batch.texture)
        gl.bindVertexArray(batch.studs?.shadow??batch.vao)
        gl.uniform1i(studs,batch.instances?1:0)
        if(batch.detail)drawRanges(gl,batch.detail.shadow)
        else gl.drawElementsInstanced(gl.TRIANGLES,batch.count,gl.UNSIGNED_INT,0,batch.instances??1)
        gl.disable(gl.CULL_FACE)
      }
      gl.bindSampler(0,null)
      gl.cullFace(gl.BACK)
      gl.depthFunc(gl.LESS)
      gl.bindFramebuffer(gl.FRAMEBUFFER,null)
      gl.viewport(0,0,gl.drawingBufferWidth,gl.drawingBufferHeight)
      gl.useProgram(program)
      gl.uniformMatrix4fv(u.sunMatrix,false,d.projection)
      gl.uniform3fv(u.sun,d.sun)
      gl.uniform3fv(u.power,d.power)
      gl.uniform1f(u.fall,d.fall)
      gl.uniform1i(u.summer,+summer)
      gl.uniform4fv(u.lamps,lamps)
      gl.activeTexture(gl.TEXTURE2)
      gl.bindTexture(gl.TEXTURE_2D,shadow)
      gl.activeTexture(gl.TEXTURE3)
      gl.bindTexture(gl.TEXTURE_3D,d.probes)
      gl.activeTexture(gl.TEXTURE4)
      gl.bindTexture(gl.TEXTURE_2D,skies[+summer])
      gl.activeTexture(gl.TEXTURE0)
    }
    gl.uniform1f(u.night,night)
    gl.uniform1f(u.density,d.density+(d.nightDensity-d.density)*night)
    const fog=d.fog.map((v,i)=>v+(d.nightFog[i]-v)*night)
    gl.uniform3fv(u.fogColor,fog)
    gl.uniform3fv(u.glow,d.glow.map(v=>v*(1-night)))
    return {sky:skies[+summer],sunBlock:d.sunBlock,projection:d.projection,sun:d.sun,fog,lamps,probes:d.probes,power:d.power,
      density:d.density+(d.nightDensity-d.density)*night,glow:d.glow.map(v=>v*(1-night)),fall:d.fall}
  }
}
