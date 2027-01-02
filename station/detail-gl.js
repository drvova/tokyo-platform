// BC5 stores two independent 4x4 blocks of interpolated bytes. WebGL limits RGTC to
// non-array textures, so scans always need expansion.
export function unpackBC5(blocks,width,height){
  const pixels=new Uint8Array(width*height*2)
  const palette=new Uint8Array(8)
  let at=0
  for(let y=0;y<height;y+=4)for(let x=0;x<width;x+=4)for(let c=0;c<2;c++){
    const a=blocks[at++],b=blocks[at++],steps=a>b?7:5
    palette[0]=a
    palette[1]=b
    palette[6]=0
    palette[7]=255
    for(let k=1;k<steps;k++)palette[k+1]=Math.round((a*(steps-k)+b*k)/steps)
    for(let row=0;row<4;row+=2){
      let bits=blocks[at++]|(blocks[at++]<<8)|(blocks[at++]<<16)
      for(let i=0;i<8;i++,bits>>>=3){
        const px=x+(i&3),py=y+row+(i>>2)
        if(px>=width||py>=height)continue
        const index=py*width+px
        pixels[index*2+c]=palette[bits&7]
      }
    }
  }
  return pixels
}

export function detailsGL(gl,batches,white,filterSurface){
  const rgtc=gl.getExtension('EXT_texture_compression_rgtc')
  const scans=gl.createTexture(),tiles=gl.createTexture()
  window.stationRelief=(array,blocks,w,h,layers,level,count)=>{
    const target=array?gl.TEXTURE_2D_ARRAY:gl.TEXTURE_2D
    const format=array?gl.RG8:(rgtc?.COMPRESSED_RED_GREEN_RGTC2_EXT??gl.RG8)
    gl.bindTexture(target,array?scans:tiles)
    if(level===0){
      if(array)gl.texStorage3D(target,count,format,w,h,layers)
      else gl.texStorage2D(target,count,format,w,h)
      filterSurface(target)
    }
    if(format!==gl.RG8){
      gl.compressedTexSubImage2D(target,level,0,0,w,h,format,blocks)
      return
    }
    // Preserve each authored mip, including the final partial BC5 blocks.
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false)
    gl.pixelStorei(gl.UNPACK_ALIGNMENT,1)
    const stride=Math.ceil(w/4)*Math.ceil(h/4)*16
    for(let i=0;i<layers;i++){
      const data=unpackBC5(blocks.subarray(i*stride,(i+1)*stride),w,h)
      if(array)gl.texSubImage3D(target,level,0,0,i,w,h,1,gl.RG,gl.UNSIGNED_BYTE,data)
      else gl.texSubImage2D(target,level,0,0,w,h,gl.RG,gl.UNSIGNED_BYTE,data)
    }
    gl.pixelStorei(gl.UNPACK_ALIGNMENT,4)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true)
  }
  function upload(target,data){
    const buffer=gl.createBuffer()
    gl.bindBuffer(target,buffer)
    gl.bufferData(target,data,gl.STATIC_DRAW)
    return buffer
  }
  function attribute(slot,size,type,stride,at,instance=false){
    gl.enableVertexAttribArray(slot)
    gl.vertexAttribPointer(slot,size,type,type===gl.BYTE,stride,at)
    if(instance)gl.vertexAttribDivisor(slot,1)
  }
  const rows=[]
  let studIndices
  window.stationStudIndices=indices=>{
    gl.bindVertexArray(null)
    studIndices=upload(gl.ELEMENT_ARRAY_BUFFER,indices)
  }
  window.stationStuds=(positions,indices,matrices,vertices,stride,color,metal,ruins,cubeFirst,cubeCount)=>{
    const copies=upload(gl.ARRAY_BUFFER,matrices)
    function instanced(){
      const vao=gl.createVertexArray()
      gl.bindVertexArray(vao)
      gl.bindBuffer(gl.ARRAY_BUFFER,copies)
      for(let i=0;i<4;i++)attribute(5+i,4,gl.FLOAT,64,i*16,true)
      return vao
    }
    const shadow=instanced()
    upload(gl.ARRAY_BUFFER,positions)
    attribute(0,3,gl.FLOAT,0,0)
    upload(gl.ELEMENT_ARRAY_BUFFER,indices)
    const vao=instanced()
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,studIndices)
    upload(gl.ARRAY_BUFFER,vertices)
    attribute(0,3,gl.FLOAT,stride,0)
    gl.enableVertexAttribArray(1)
    gl.vertexAttribPointer(1,3,gl.SHORT,true,stride,12)
    const studs={shadow,cubeFirst,cubeCount,first:0,count:0}
    rows.push(studs)
    batches.push({vao,studs,ruins,count:indices.length/4,instances:matrices.length/16,tint:[color[0],color[1],color[2],1],
      finish:[color[3],metal,0],texture:white,wear:ruins?1:0,casts:true,plant:-1,tile:0,painted:true,cutoff:0})
  }
  window.stationStudRanges=ranges=>{
    for(let i=0;i<rows.length;i++){
      rows[i].first=ranges[i*2]
      rows[i].count=ranges[i*2+1]
    }
  }
  // Drifter_Vertex contains position, normal and shade. Each Drifter supplies
  // a transform followed by a linear tint. Both layouts come from drifters.odin.
  const flocks={}
  window.stationFlock=(kind,vertices,indices,count,vertexStride,poseStride,tintOffset)=>{
    const vao=gl.createVertexArray()
    gl.bindVertexArray(vao)
    upload(gl.ARRAY_BUFFER,vertices)
    attribute(0,3,gl.FLOAT,vertexStride,0)
    attribute(1,3,gl.FLOAT,vertexStride,12)
    const fish=kind==='fish'
    if(fish)attribute(2,3,gl.FLOAT,vertexStride,24)
    upload(gl.ELEMENT_ARRAY_BUFFER,indices)
    const poses=gl.createBuffer()
    gl.bindBuffer(gl.ARRAY_BUFFER,poses)
    gl.bufferData(gl.ARRAY_BUFFER,count*poseStride,gl.DYNAMIC_DRAW)
    for(let i=0;i<4;i++)attribute(5+i,4,gl.FLOAT,poseStride,i*16,true)
    attribute(9,3,gl.FLOAT,poseStride,tintOffset,true)
    gl.bindVertexArray(null)
    flocks[kind]={vao,poses,fish,ruins:true,instances:count,count:indices.length/2,
      texture:white,tint:[1,1,1,1],finish:[fish ? .35 : .79,0,0],twoSided:true,plant:fish?-1:4,
      tile:0,wear:0,cutoff:0,casts:false}
    batches.push(flocks[kind])
  }
  window.stationDrifters=(fish,leaves)=>{
    for(const [flock,data] of [[flocks.fish,fish],[flocks.leaf,leaves]]){
      gl.bindBuffer(gl.ARRAY_BUFFER,flock.poses)
      gl.bufferSubData(gl.ARRAY_BUFFER,0,data)
    }
  }
  const groups=[]
  let pending
  window.stationDetail=(data,near,far,shadow)=>{
    pending={cube:{near,far},shadow}
    if(data.length){
      pending.vao=gl.createVertexArray()
      gl.bindVertexArray(pending.vao)
      pending.buffer=upload(gl.ARRAY_BUFFER,data)
    }
    groups.push(pending)
  }
  window.stationRanges=(i,view,near,far)=>{
    groups[i][view]={near,far}
  }
  return {
    scans,tiles,
    take(){
      const group=pending
      pending=null
      return group
    },
    draw(group,view){
      const {near,far}=group[view]
      drawRanges(gl,near)
      if(!far.length)return
      gl.bindVertexArray(group.vao)
      gl.bindBuffer(gl.ARRAY_BUFFER,group.buffer)
      // Plant_Cell has a 24-byte stride. WebGL lacks a base-instance argument.
      for(let i=0;i<far.length;i+=2){
        const start=far[i]*24
        attribute(0,3,gl.FLOAT,24,start,true)
        attribute(2,4,gl.HALF_FLOAT,24,start+12,true)
        attribute(1,4,gl.BYTE,24,start+20,true)
        gl.drawArraysInstanced(gl.TRIANGLES,0,6,far[i+1])
      }
    }
  }
}

// Ranges are in index units. Shadow and color passes select different levels of detail.
export function drawRanges(gl,ranges){
  for(let i=0;i<ranges.length;i+=2)gl.drawElements(gl.TRIANGLES,ranges[i+1],gl.UNSIGNED_INT,ranges[i]*4)
}
