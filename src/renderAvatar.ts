import {
  DoubleSide, MeshBasicMaterial, MirroredRepeatWrapping, RepeatWrapping,
  Mesh, type Material, type Matrix3, type Skeleton, SkinnedMesh, type Texture
} from 'three'
import type { VRM } from '@pixiv/three-vrm'
import { MToonNodeMaterial } from '@pixiv/three-vrm/nodes'
import type { createAvatar } from './avatar'

// Page side of render/avatar.odin. three-vrm reads the file and moves the bones, and
// Odin draws the result.
export type AvatarExports={
  render_avatar(joints:number):void
  render_avatar_shape(points:number,skin:number,vertices:number):void
  render_avatar_morph(offsets:number,count:number):void
  render_avatar_toon(maps:number,wrap:number):void
  render_avatar_part(
    shape:number,toon:number,indices:number,count:number,
    veil:number,twoSided:boolean,outlined:boolean,casts:boolean
  ):void
  render_avatar_pose(pose:number,joints:number,weights:number,toons:number):void
  render_discard(picture:number):void
}
type Toon=MToonNodeMaterial|MeshBasicMaterial
type Loaded={
  joints:Float32Array
  skeletons:[Skeleton,number][] // With the place of the first joint.
  rigid:[Mesh,number][]
  morphed:Mesh[]
  morphs:number
  toons:Toon[]
}

const jointSize=16,toonSize=144

// Matches `Avatar_Point` and `Avatar_Skin` in render/avatar.odin. A mesh without bones
// hangs from a joint of its own.
function shape({geometry}:Mesh,firstJoint:number) {
  const {position,normal,uv,skinIndex,skinWeight}=geometry.attributes
  const points=new Float32Array(position.count*6)
  const skin=new Float32Array(position.count*8)
  const joints=new Uint16Array(skin.buffer)
  for(let i=0;i<position.count;i++){
    points.set([position.getX(i),position.getY(i),position.getZ(i),normal.getX(i),normal.getY(i),normal.getZ(i)],i*6)
    if(uv)skin.set([uv.getX(i),uv.getY(i)],i*8)
    skin[i*8+4]=1
    for(let j=0;j<4;j++){
      joints[i*16+4+j]=firstJoint+(skinIndex?.getComponent(i,j)??0)
      if(skinWeight)skin[i*8+4+j]=skinWeight.getComponent(i,j)
    }
  }
  return {points,skin}
}

// Matches `Avatar_Offset` in render/avatar.odin.
function morph({geometry}:Mesh,index:number) {
  const position=geometry.morphAttributes.position?.[index]
  const normal=geometry.morphAttributes.normal?.[index]
  const {count}=geometry.attributes.position
  const reals=new Float32Array(count*7)
  const vertices=new Uint32Array(reals.buffer)
  let used=0
  for(let i=0;i<count;i++){
    const offset=[
      position?.getX(i)??0,position?.getY(i)??0,position?.getZ(i)??0,
      normal?.getX(i)??0,normal?.getY(i)??0,normal?.getZ(i)??0
    ]
    if(offset.every(v=>v===0))continue
    vertices[used*7]=i
    reals.set(offset,used*7+1)
    used++
  }
  return {offsets:reals.slice(0,used*7),count:used}
}

// In the order of the maps in render/avatar.wgsl.
function maps(material:Toon):(Texture|null)[] {
  if(material instanceof MeshBasicMaterial)return [material.map,null,material.map,null,null,null,null,null,null]
  return [
    material.map,material.normalMap,material.emissiveMap,material.shadeMultiplyTexture,material.shadingShiftTexture,
    material.rimMultiplyTexture,material.matcapTexture,material.outlineWidthMultiplyTexture,material.uvAnimationMaskTexture
  ]
}

function writeMatrix(matrix:Matrix3,to:Float32Array,at:number) {
  const e=matrix.elements
  for(let column=0;column<3;column++)for(let row=0;row<3;row++)to[at+column*4+row]=e[column*3+row]
}

// Matches `Toon` in render/avatar.odin. Expressions change these from frame to frame.
function toonNumbers(material:Toon) {
  const reals=new Float32Array(toonSize)
  reals[3]=material.transparent?material.opacity:1
  reals[32]=material.alphaTest||-1
  if(material instanceof MeshBasicMaterial){
    // An unlit material is all glow.
    material.color.toArray(reals,8)
  }else{
    material.color.toArray(reals,0)
    material.shadeColorFactor.toArray(reals,4)
    reals[7]=material.shadingToonyFactor
    material.emissive.toArray(reals,8)
    for(let i=8;i<11;i++)reals[i]*=material.emissiveIntensity
    reals[11]=material.shadingShiftFactor
    if(material.matcapTexture)material.matcapFactor.toArray(reals,12)
    if(material.shadingShiftTexture)reals[15]=material.shadingShiftTextureScale
    material.parametricRimColorFactor.toArray(reals,16)
    reals[19]=material.parametricRimLiftFactor
    material.outlineColorFactor.toArray(reals,20)
    reals[23]=material.outlineWidthFactor
    if(material.normalMap)material.normalScale.toArray(reals,24)
    reals.set([
      material.parametricRimFresnelPowerFactor,material.rimLightingMixFactor,
      material.uvAnimationScrollXOffset,material.uvAnimationScrollYOffset,
      material.uvAnimationRotationPhase,material.outlineLightingMixFactor
    ],26)
    new Uint32Array(reals.buffer)[33]=Number(material.outlineWidthMode==='screenCoordinates')
  }
  maps(material).forEach((map,i)=>{
    if(map){
      if(map.matrixAutoUpdate)map.updateMatrix()
      writeMatrix(map.matrix,reals,36+i*12)
    }
  })
  return reals
}

function isToon(material:Material):material is Toon {
  return material instanceof MToonNodeMaterial || material instanceof MeshBasicMaterial
}

export function avatarHandler(
  exports:AvatarExports,
  give:(data:Float32Array|Uint32Array|Int32Array)=>number,
  textureId:(texture:Texture|null)=>number,
  discard:(texture:Texture)=>void
) {
  let vrm:VRM|undefined
  let loaded:Loaded

  function load(vrm:VRM):Loaded {
    const meshes:Mesh[]=[]
    vrm.scene.traverse(o=>{if(o instanceof Mesh)meshes.push(o)})
    meshes.sort((a,b)=>a.renderOrder-b.renderOrder||a.id-b.id)
    const toons:Toon[]=[],morphed:Mesh[]=[]
    const skeletons=new Map<Skeleton,number>(),rigid:[Mesh,number][]=[]
    let joints=0
    const firstJoints=meshes.map(mesh=>{
      const skeleton=mesh instanceof SkinnedMesh?mesh.skeleton as Skeleton:undefined
      const known=skeleton && skeletons.get(skeleton)
      if(known!==undefined)return known
      const first=joints
      if(skeleton)skeletons.set(skeleton,first)
      else rigid.push([mesh,first])
      joints+=skeleton?.bones.length??1
      return first
    })
    exports.render_avatar(joints)

    // The primitives of a glTF mesh share their vertices.
    const shapes=new Map<unknown,number>()
    let morphs=0
    meshes.forEach((mesh,i)=>{
      const {geometry}=mesh
      const vertices=geometry.attributes.position
      const isShared=mesh instanceof SkinnedMesh
      let shapeId=isShared?shapes.get(vertices):undefined
      if(shapeId===undefined){
        shapeId=shapes.size
        shapes.set(isShared?vertices:mesh,shapeId)
        const {points,skin}=shape(mesh,firstJoints[i])
        exports.render_avatar_shape(give(points),give(skin),vertices.count)
        const targets=mesh.morphTargetInfluences?.length??0
        for(let j=0;j<targets;j++){
          const {offsets,count}=morph(mesh,j)
          exports.render_avatar_morph(give(offsets),count)
        }
        morphed.push(mesh)
        morphs+=targets
      }
      // An outline comes as a second material that is otherwise the same.
      const [material,outline]=[mesh.material].flat()
      if(!isToon(material))throw Error(`Odin cannot draw the avatar's ${material.type} "${material.name}"`)
      let toon=toons.indexOf(material)
      if(toon<0){
        toon=toons.push(material)-1
        const wrap=material.map?.wrapS??RepeatWrapping
        exports.render_avatar_toon(
          give(Int32Array.from(maps(material),textureId)),
          // `AddressMode` in vendor:wgpu.
          wrap===RepeatWrapping?2:wrap===MirroredRepeatWrapping?3:1
        )
      }
      const indices=geometry.index
        ?Uint32Array.from(geometry.index.array)
        :Uint32Array.from({length:vertices.count},(_,j)=>j)
      exports.render_avatar_part(
        shapeId,toon,give(indices),indices.length,
        !material.transparent?0:material.depthWrite?2:1,
        material.side===DoubleSide,!!outline,
        !material.transparent || material.depthWrite || material.alphaTest>0
      )
    })
    return {joints:new Float32Array(joints*jointSize),skeletons:[...skeletons],rigid,morphed,morphs,toons}
  }

  return (avatar:ReturnType<typeof createAvatar>)=>{
    if(!avatar.vrm)return
    if(avatar.vrm!==vrm){
      const old=vrm && loaded.toons.flatMap(maps)
      // Only once it has loaded, so that a failure is not followed by a pose for its parts.
      loaded=load(avatar.vrm)
      vrm=avatar.vrm
      for(const texture of old??[])if(texture)discard(texture)
    }
    const {joints,skeletons,rigid,morphed,morphs,toons}=loaded
    avatar.root.updateMatrixWorld(true)
    for(const [skeleton,first] of skeletons){
      skeleton.update()
      joints.set(skeleton.boneMatrices!.subarray(0,skeleton.bones.length*jointSize),first*jointSize)
    }
    for(const [mesh,first] of rigid)mesh.matrixWorld.toArray(joints,first*jointSize)
    const weights=new Float32Array(Math.max(1,morphs))
    let at=0
    for(const {morphTargetInfluences} of morphed){
      weights.set(morphTargetInfluences??[],at)
      at+=morphTargetInfluences?.length??0
    }
    const numbers=new Float32Array(toons.length*toonSize)
    toons.forEach((toon,i)=>numbers.set(toonNumbers(toon),i*toonSize))

    // Matches `Avatar_Pose` in render/avatar.odin.
    const pose=new Float32Array(32)
    avatar.root.position.toArray(pose,0)
    pose[3]=avatar.opacity
    avatar.eyes.toArray(pose,4)
    avatar.neck.toArray(pose,8)
    avatar.head.toArray(pose,12)
    avatar.headMotion.toArray(pose,16)
    exports.render_avatar_pose(give(pose),give(joints),give(weights),give(numbers))
  }
}
