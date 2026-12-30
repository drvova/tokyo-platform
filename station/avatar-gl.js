import vertex from '../render/generated/avatarVertex.glsl?raw'
import fragment from '../render/generated/avatarFragment.glsl?raw'

export function avatarRenderer(gl,link,white,hdr){
  const program=link(gl,vertex,fragment)
  gl.useProgram(program)
  gl.uniform1i(gl.getUniformLocation(program,'jointMap_0'),1)
  gl.uniform1i(gl.getUniformLocation(program,'stationDepth_0'),2)
  const units=[0,5,6,7,8,9,10,11,12]
  const names=['picture','normalMap','glowMap','shadeMap','shiftMap','rimMap','matcapMap','outlineMap','movementMap']
  names.forEach((name,i)=>gl.uniform1i(gl.getUniformLocation(program,name+'_0'),units[i]))
  gl.uniform1i(gl.getUniformLocation(program,'bodyDepth_0'),13)
  const samplers=[gl.REPEAT,gl.MIRRORED_REPEAT,gl.CLAMP_TO_EDGE].map(wrap=>{
    const sampler=gl.createSampler()
    for(const axis of [gl.TEXTURE_WRAP_S,gl.TEXTURE_WRAP_T])gl.samplerParameteri(sampler,axis,wrap)
    gl.samplerParameteri(sampler,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)
    return sampler
  })
  function mapsFor(maps,wrap){
    units.forEach((unit,i)=>{
      gl.activeTexture(gl.TEXTURE0+unit)
      gl.bindSampler(unit,samplers[wrap])
      gl.bindTexture(gl.TEXTURE_2D,textures[maps[i]]??white)
    })
  }
  function block(name,index,size){
    const slot=gl.getUniformBlockIndex(program,'block_SLANG_ParameterGroup_'+name+'_0')
    gl.uniformBlockBinding(program,slot,index)
    const buffer=gl.createBuffer()
    gl.bindBufferBase(gl.UNIFORM_BUFFER,index,buffer)
    gl.bufferData(gl.UNIFORM_BUFFER,size,gl.DYNAMIC_DRAW)
    return values=>{
      gl.bindBuffer(gl.UNIFORM_BUFFER,buffer)
      gl.bufferSubData(gl.UNIFORM_BUFFER,0,new Float32Array(values))
    }
  }
  const camera=block('Camera',0,112),material=block('Material',1,592),sun=block('Sun',2,1360)
  const bones=gl.createTexture()
  gl.bindTexture(gl.TEXTURE_2D,bones)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.NEAREST)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.NEAREST)
  const buffers=[],shapes=[],parts=[],textures=[],poses=[]
  const hardware=[],materials=[],drawBlock=new Float32Array(148),lighting=new Float32Array(340)
  let uniforms
  let garment,fly,shadowProjection,opacity=0
  function clothing(data,stride){
    const vao=gl.createVertexArray()
    gl.bindVertexArray(vao)
    const buffer=gl.createBuffer()
    gl.bindBuffer(gl.ARRAY_BUFFER,buffer)
    gl.bufferData(gl.ARRAY_BUFFER,data,gl.STATIC_DRAW)
    gl.vertexAttribPointer(0,3,gl.FLOAT,false,stride,0)
    gl.vertexAttribPointer(1,3,gl.FLOAT,false,stride,16)
    gl.vertexAttribPointer(4,1,gl.FLOAT,false,stride,12)
    for(const i of [0,1,4])gl.enableVertexAttribArray(i)
    if(stride===36){
      gl.vertexAttribPointer(2,2,gl.FLOAT,false,stride,28)
      gl.enableVertexAttribArray(2)
    }
    gl.bindVertexArray(null)
    return {vao,buffer,count:data.length/stride}
  }
  function upload(data,target=gl.ARRAY_BUFFER){
    const buffer=gl.createBuffer()
    buffers.push(buffer)
    gl.bindBuffer(target,buffer)
    gl.bufferData(target,data,gl.STATIC_DRAW)
    return buffer
  }
  return {
    flyMesh(data){hardware.push(clothing(data,32))},
    flyPose(values){fly=values},
    garment(data,image){garment={...clothing(data,36),image}},
    reset(images){
      if(garment){
        gl.deleteVertexArray(garment.vao)
        gl.deleteBuffer(garment.buffer)
        garment=null
      }
      gl.bindVertexArray(null)
      for(const shape of shapes)gl.deleteVertexArray(shape.vao)
      for(const buffer of buffers)gl.deleteBuffer(buffer)
      for(const texture of textures)gl.deleteTexture(texture)
      materials.length=shapes.length=buffers.length=textures.length=parts.length=0
      for(const image of images){
        const texture=gl.createTexture()
        gl.bindTexture(gl.TEXTURE_2D,texture)
        gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,image)
        gl.generateMipmap(gl.TEXTURE_2D)
        textures.push(texture)
      }
    },
    shape(vertices,skin){
      const vao=gl.createVertexArray()
      gl.bindVertexArray(vao)
      const buffer=upload(vertices)
      // vrm.Vertex and vrm.Skinning, in avatar.slang input order.
      gl.vertexAttribPointer(0,3,gl.FLOAT,false,24,0)
      gl.vertexAttribPointer(1,3,gl.FLOAT,false,24,12)
      upload(skin)
      gl.vertexAttribPointer(2,2,gl.FLOAT,false,32,0)
      gl.vertexAttribIPointer(3,4,gl.UNSIGNED_SHORT,32,8)
      gl.vertexAttribPointer(4,4,gl.FLOAT,false,32,16)
      for(let i=0;i<5;i++)gl.enableVertexAttribArray(i)
      gl.bindVertexArray(null)
      shapes.push({vao,buffer})
    },
    morph(index,vertices){
      gl.bindBuffer(gl.ARRAY_BUFFER,shapes[index].buffer)
      gl.bufferSubData(gl.ARRAY_BUFFER,0,vertices)
    },
    material(maps,wrap,outline,twoSided,casts){materials.push({maps,wrap,outline,twoSided,casts})},
    toons(values){uniforms=values},
    part(shape,index,...runs){
      gl.bindVertexArray(null)
      const indices=runs.map(data=>data.length?{buffer:upload(data,gl.ELEMENT_ARRAY_BUFFER),count:data.length/4}:null)
      parts.push({shape,index,indices})
    },
    begin(alpha,projection,key,fill,feet,wake,eyes,neck){
      this.eyes=eyes
      this.neck=neck
      lighting.set([...eyes,0,...neck,0],332)
      this.feet=feet
      this.wake=wake
      lighting.set([...key,fill],20)
      shadowProjection=projection
      opacity=alpha
      poses.length=0
    },
    pose(side,matrices){poses[side]=matrices},
    sun(day,time,summer){
      lighting.set(day.sunBlock)
      lighting.set([+summer,+!!poses[0],...day.sun,time],14)
      lighting.set([...day.fog,day.density,...day.glow,day.fall],24)
      for(let row=0;row<3;row++){
        for(let col=0;col<4;col++)lighting[32+row*4+col]=shadowProjection[4*col+row]
      }
      lighting.set(day.lamps,44)
      sun(lighting)
    },
    cast(){
      if(!poses[0])return null
      const view=new Float32Array(28)
      view[11]=1
      for(let row=0;row<3;row++){
        for(let col=0;col<4;col++)view[16+row*4+col]=shadowProjection[4*col+row]
      }
      this.draw(view,white)
      return shadowProjection
    },
    draw(view,bodyDepth){
      if(!poses.length){fly=null;return}
      gl.useProgram(program)
      camera(view)
      gl.activeTexture(gl.TEXTURE13)
      gl.bindTexture(gl.TEXTURE_2D,bodyDepth)
      gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false)
      poses.forEach((matrices,side)=>{
        gl.activeTexture(gl.TEXTURE1)
        gl.bindTexture(gl.TEXTURE_2D,bones)
        gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA32F,4,matrices.length/16,0,gl.RGBA,gl.FLOAT,matrices)
        gl.activeTexture(gl.TEXTURE0)
        for(const part of parts){
          const run=part.indices[side]
          if(!run)continue
          const {maps,wrap,outline,twoSided,casts}=materials[part.index]
          if(view[11]&&!casts)continue
          mapsFor(maps,wrap)
          drawBlock.set([side?1:opacity,0,+(outline===2),+hdr])
          drawBlock.set(uniforms.subarray(part.index*144,part.index*144+144),4)
          material(drawBlock)
          if(!twoSided)gl.enable(gl.CULL_FACE)
          gl.bindVertexArray(shapes[part.shape].vao)
          gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,run.buffer)
          gl.drawElements(gl.TRIANGLES,run.count,gl.UNSIGNED_INT,0)
          if(outline&&!view[11]){
            gl.enable(gl.CULL_FACE)
            gl.cullFace(gl.FRONT)
            drawBlock[1]=1
            material(drawBlock)
            gl.drawElements(gl.TRIANGLES,run.count,gl.UNSIGNED_INT,0)
            gl.cullFace(gl.BACK)
          }
          gl.disable(gl.CULL_FACE)
        }
      })
      if(fly&&!view[11]){
        gl.vertexAttribI4ui(3,0,0,0,0)
        fly[10]=garment?1:0
        function drawMesh(mesh,mode){
          view[7]=mode
          camera([...view,...fly])
          mapsFor([mesh.image],0)
          drawBlock.fill(0)
          drawBlock.set([1,0,0,+hdr,1,1,1,1,.7,.7,.7,.8])
          drawBlock[30]=1
          for(let i=40;i<148;i+=12)drawBlock[i]=drawBlock[i+5]=drawBlock[i+10]=1
          material(drawBlock)
          gl.bindVertexArray(mesh.vao)
          gl.drawArrays(gl.TRIANGLES,0,mesh.count)
        }
        if(garment)drawMesh(garment,2)
        for(const mesh of hardware)drawMesh(mesh,1)
        // Generic attributes are context state. Station UVs at slot 3 are floats.
        gl.vertexAttrib2f(3,0,0)
        fly=null
      }
      for(const unit of units)gl.bindSampler(unit,null)
      gl.activeTexture(gl.TEXTURE0)
      gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true)
    }
  }
}
