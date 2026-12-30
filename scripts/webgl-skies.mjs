// Sample the original Radiance skies for WebGL devices without BC6H.
import {readFileSync,writeFileSync} from 'node:fs'
import assert from 'node:assert/strict'

for(const [name,source] of [['sunrise','qwantani_sunrise_puresky'],['summer','kloofendal_48d_partly_cloudy_puresky_4k']]){
  const data=readFileSync('texture-sources/'+source+'.hdr')
  const header=data.subarray(0,2048).toString('ascii').match(/-Y (\d+) \+X (\d+)\n/)
  const h=Number(header[1]),w=Number(header[2]),stride=w/512
  assert.equal(h*2,w)
  assert.ok(Number.isInteger(stride))
  const row=Buffer.alloc(w*4),output=Buffer.alloc(512*256*4)
  let i=header.index+header[0].length
  for(let y=0;y<h;y++){
    assert.equal(data.readUInt32BE(i),0x02020000+w)
    i+=4
    for(let j=0;j<row.length;){
      const n=data[i++]
      assert.ok(n)
      if(n>128){
        row.fill(data[i++],j,j+n-128)
        j+=n-128
      }else{
        data.copy(row,j,i,i+n)
        i+=n
        j+=n
      }
    }
    if(y%stride!==Math.floor(stride/2))continue
    let pixel=(255-Math.floor(y/stride))*512*4
    for(let x=Math.floor(stride/2);x<w;x+=stride){
      for(let k=0;k<4;k++)output[pixel++]=row[x+k*w]
    }
  }
  writeFileSync('public/textures/'+name+'.rgbe',output)
}
