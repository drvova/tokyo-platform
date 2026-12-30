import vertex from '../render/generated/avatarVertex.glsl?raw'
import fragment from '../render/generated/avatarFragment.glsl?raw'

export function avatarRenderer(gl,link,white){
  const program=link(gl,vertex,fragment)
  gl.useProgram(program)
  gl.uniform1i(gl.getUniformLocation(program,'jointMap_0'),1)
  gl.uniform1i(gl.getUniformLocation(program,'stationDepth_0'),2)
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
  const camera=block('Camera',0,112),material=block('Material',1,16),sun=block('Sun',2,64)
  const bones=gl.createTexture()
  gl.bindTexture(gl.TEXTURE_2D,bones)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.NEAREST)
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.NEAREST)
  const buffers=[],shapes=[],parts=[],textures=[],poses=[]
  const hardware=[]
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
      shapes.length=buffers.length=textures.length=parts.length=0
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
    part(shape,image,r,g,b,a,...runs){
      const indices=runs.map(data=>data.length?{buffer:upload(data,gl.ELEMENT_ARRAY_BUFFER),count:data.length/4}:null)
      parts.push({shape,image,tint:[r,g,b,a],indices})
    },
    begin(alpha,projection){
      shadowProjection=projection
      opacity=alpha
      poses.length=0
    },
    pose(side,matrices){poses[side]=matrices},
    sun,
    cast(){
      if(!poses[0])return null
      const view=new Float32Array(28)
      view[11]=1
      for(let row=0;row<3;row++){
        for(let col=0;col<4;col++)view[16+row*4+col]=shadowProjection[4*col+row]
      }
      this.draw(view,1)
      return shadowProjection
    },
    draw(view,light){
      if(!poses.length){fly=null;return}
      gl.useProgram(program)
      camera(view)
      gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false)
      poses.forEach((matrices,side)=>{
        gl.activeTexture(gl.TEXTURE1)
        gl.bindTexture(gl.TEXTURE_2D,bones)
        gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA32F,4,matrices.length/16,0,gl.RGBA,gl.FLOAT,matrices)
        gl.activeTexture(gl.TEXTURE0)
        for(const part of parts){
          const run=part.indices[side]
          if(!run)continue
          const [r,g,b,a]=part.tint
          material([r*light,g*light,b*light,a*(side?1:opacity)])
          gl.bindTexture(gl.TEXTURE_2D,textures[part.image]??white)
          gl.bindVertexArray(shapes[part.shape].vao)
          gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,run.buffer)
          gl.drawElements(gl.TRIANGLES,run.count,gl.UNSIGNED_INT,0)
        }
      })
      if(fly&&!view[11]){
        gl.vertexAttribI4ui(3,0,0,0,0)
        fly[10]=garment?1:0
        function drawMesh(mesh,mode){
          view[7]=mode
          camera([...view,...fly])
          material([light,light,light,1])
          gl.bindTexture(gl.TEXTURE_2D,textures[mesh.image]??white)
          gl.bindVertexArray(mesh.vao)
          gl.drawArrays(gl.TRIANGLES,0,mesh.count)
        }
        if(garment)drawMesh(garment,2)
        for(const mesh of hardware)drawMesh(mesh,1)
        // Generic attributes are context state. Station UVs at slot 3 are floats.
        gl.vertexAttrib2f(3,0,0)
        fly=null
      }
      gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true)
    }
  }
}
