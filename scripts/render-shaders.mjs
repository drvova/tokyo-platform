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

function kernels(name,required,stage='Fragment'){
  const compile=compiler(name,name+stage)
  for(const target of ['glsl','wgsl']){
    const source=readFileSync(compile(target),'utf8').replaceAll('\r','').replace(/^#line .*\n/gm,'')
    let functions=source.match(/^(?:fn|vec[234]|float) (?:station\w+|saturate|readBlocker|compareShadow)_\d+\([^\n]*\n\{[\s\S]*?^\}/gm)
    // Keep one copy of helpers shared by linked shader modules.
    if(name==='radiance')functions=functions.filter(fn=>!/^\w+ station(GGX|Weight|FilterLevel)_/.test(fn))
    // Weather links with surface, which already emits its material functions.
    if(name==='weather')functions=functions.filter(fn=>/^\w+ station(BlendedPatch|Weathered)_/.test(fn))
    if(name==='material')functions=functions.filter(fn=>fn.includes(' stationMaterial'))
    for(const key of required){
      if(!functions?.some(fn=>fn.includes(' station'+key+'_0(')))throw Error('Missing lighting function '+key)
    }
    // WebGL reads depth in the opposite direction. Its depth adapters live in webgl.js.
    const code=target==='wgsl'
      ? functions.join('\n\n').replaceAll('depthMap_0','shadow_map').replaceAll('depthSampler_0','shadow_sampler')
      : functions.filter(fn=>!/^float (readBlocker|compareShadow)_/.test(fn)).join('\n\n').replaceAll('saturate_',name+'Saturate_')
    writeFileSync(out+'/'+name+'.'+target,code+'\n')
  }
  native(compile)
}

kernels('environment',['Air','Lobe','Direct','Inside','Falloff','Room','Passage','LampColor','Lamp','LampShine','Ambient','ProbeCell','ProbeFace','Probe','TrainRange','TrainShadow','DepthWeight','LocalShine','FilmLight','Lens','Encode','Eclipse','Electricity','Sky','Agx','Grade','Panorama','Leaving','Develop'])
kernels('surface',['Shadow','Spiral','Paint','Paving','Seeded','TileVariation','TileUV','Grout','Decay','Ruin','TrackBed','Weather','WeatherUV','SoilFinish','Window','Growth','PatchIndex','Patches','Moss','Flakes','Soil','Tilt','Mirror','Shafts','Thickness','Lily','Transmission','Leaf','LeafOptics','LeafSun','LeafBounce','LeafLight','LeafUV','LeafFinish','Glare','Drowned','Scramble','Noise','Cloud','Exposure','Relief','Variation','Wear','Depth','ScanFrame','ScanRange','Scan','Emboss','TileSlope','TileNormal','Crown','Steel','Coat','Coating','Slide','Glass'])
kernels('reflections',['FilterLevel','GGX','Weight','SampleLobe','IntegrateLobe','Prefilter'])
kernels('weather',['BlendedPatch','Weathered'])
kernels('material',['MaterialPlace','MaterialTrace'])
kernels('relief',['March','TileDepth','ScanDepth'])
kernels('bloom',['Bright','Bloom'])
kernels('singularity',['Nebula','Stars','Plasma','NightSky'])
kernels('watertrace',['Trace','Crossing','Wet','MirrorUV','Reflected','View','Project','Waves','Flood','Water','WaveUV','FineWaveUV','CausticUV','Caustic','Ring','DropSeed','FootRipple','WaterNormal','Slope','Bend','Through','Bed'])
kernels('resolve',['Facing','Towards','ViewNormal','Blocked','Ray','Turn','Block','Open','Occluded'])
kernels('temporal',['Compress','Expand','Cubic','Motion','Temporal','History','Resolve'])
kernels('film',['Crisp','Toned','Focus','Shutter','Glow','SunVisibility','Grain'])
kernels('meter',['Meter'])
kernels('foliage',['Flutter','Push','Stream','Rustle','Plant','PlantCell','Swim'],'Vertex')
kernels('bounces',['Follow','Volume','Remember','Recall','BounceAge'])
kernels('radiance',['Soften','BlurWeight','Rough','Multiple','SpecularOpen','Indirect','BounceRay','Entered','PixelNoise','PackDiffuse','UnpackDiffuse','Relight','Scroll','Ball','Toon'])
