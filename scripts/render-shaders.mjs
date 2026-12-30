// Slang 2026.24.2. Browser sources ship with the project so normal builds need no SDK.
import {execFileSync} from 'node:child_process'
import {mkdirSync,readFileSync,writeFileSync} from 'node:fs'

const out='render/generated'
mkdirSync(out,{recursive:true})
function compiler(name,entry){
  mkdirSync('.cache/'+name,{recursive:true})
  return (target,...args)=>{
    const file='.cache/'+name+'/'+entry+'.'+target
    execFileSync('slangc',['render/'+name+'.slang','-entry',entry,'-target',target,...args,'-o',file],{stdio:'inherit'})
    return file
  }
}

function native(compile){
  compile('spirv')
  compile('metal')
  compile('dxil','-profile','sm_6_0')
}

for(const stage of ['Vertex','Fragment']){
  const entry='avatar'+stage
  const compile=compiler('avatar',entry)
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
  native(compile)
}

const environment=compiler('environment','environmentFragment')
for(const target of ['glsl','wgsl']){
  const source=readFileSync(environment(target),'utf8').replaceAll('\r','').replace(/^#line .*\n/gm,'')
  const functions=source.match(/^(?:fn|vec[234]|float) (?:station\w+|saturate)_\d+\([^\n]*\n\{[\s\S]*?^\}/gm)
  for(const name of ['Air','Lobe','Direct','Inside','Falloff','Sky','Agx','Grade','Panorama']){
    if(!functions?.some(fn=>fn.includes(' station'+name+'_0(')))throw Error('Missing lighting function '+name)
  }
  writeFileSync(out+'/environment.'+target,functions.join('\n\n')+'\n')
}
native(environment)
