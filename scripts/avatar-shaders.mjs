// Slang 2026.24.2. Browser sources ship with the project so normal builds need no SDK.
import {execFileSync} from 'node:child_process'
import {mkdirSync,readFileSync,writeFileSync} from 'node:fs'

const out='render/generated'
mkdirSync(out,{recursive:true})
mkdirSync('.cache/avatar',{recursive:true})
for(const stage of ['Vertex','Fragment']){
  const entry='avatar'+stage
  function compile(target,...args){
    const file='.cache/avatar/'+entry+'.'+target
    execFileSync('slangc',['render/avatar.slang','-entry',entry,'-target',target,...args,'-o',file],{stdio:'inherit'})
    return file
  }
  // WebGL 2 links varyings by name and assigns resource bindings at runtime.
  const glsl=readFileSync(compile('glsl','-DWEBGL'),'utf8').replaceAll('\r','')
    .replace(/^#version .*/, '#version 300 es\nprecision highp float;\nprecision highp int;\nprecision highp sampler2D;')
    .replace(/^(?:layout\(row_major\).*|layout\(binding = \d+\)|#line .*)\n/gm,'')
    .replace(/layout\(location = \d+\)\n(?=(?:in|out) vec[23] (?:input_|entryPointParam_avatarVertex_))/g,'')
    .replace(/\b(?:input_|entryPointParam_avatarVertex_)/g,'varying_')
  writeFileSync(out+'/'+entry+'.glsl',glsl.trimEnd()+'\n')
  const wgsl=readFileSync(compile('wgsl'),'utf8').replaceAll('\r','')
  if(stage==='Vertex'){
    // Keep the station's projection, shadows and MToon layers around the generated kernel.
    const storage=wgsl.match(/^@binding.*jointColumns.*;/m)
    const kernel=wgsl.match(/fn columnAt_0\([\s\S]*?fn transformVRM_0\([\s\S]*?\n}/)
    if(!storage||!kernel)throw Error('Unexpected Slang WGSL skinning layout')
    writeFileSync(out+'/skinning.wgsl',storage[0]+'\n'+kernel[0]+'\n')
  }
  compile('spirv')
  compile('metal')
  compile('dxil','-profile','sm_6_0')
}
