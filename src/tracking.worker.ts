import { FaceLandmarker, HandLandmarker, PoseLandmarker, type NormalizedLandmark } from '@mediapipe/tasks-vision'
import wasmLoaderPath from '@mediapipe/tasks-vision/vision_wasm_module_internal.js?url'
import wasmBinaryPath from '@mediapipe/tasks-vision/vision_wasm_module_internal.wasm?url'

const models={face:'face_landmarker',body:'pose_landmarker_lite',hands:'hand_landmarker'}
export type Tracker=keyof typeof models

const points=(landmarks:{x:number,y:number,z:number}[])=>landmarks.flatMap(({x,y,z})=>[x,y,z])
const joints=(landmarks:NormalizedLandmark[])=>landmarks.flatMap(({x,y,z,visibility})=>[x,y,z,visibility])

// Separate workers keep lip sync independent of pose and hand inference. What they find
// matches render/webcam/results.odin.
async function start(kind:Tracker,base:string):Promise<(frame:VideoFrame,time:number)=>number[]> {
  const files={wasmLoaderPath,wasmBinaryPath}
  const options={runningMode:'VIDEO' as const,baseOptions:{
    modelAssetPath:base+models[kind]+'.task'
  }}
  if(kind==='face'){
    const task=await FaceLandmarker.createFromOptions(files,{
      ...options,outputFaceBlendshapes:true,outputFacialTransformationMatrixes:true
    })
    return (frame,time)=>{
      const {faceLandmarks,faceBlendshapes,facialTransformationMatrixes}=task.detectForVideo(frame,time)
      if(!facialTransformationMatrixes.length)return []
      const scores:number[]=[]
      for(const {index,score} of faceBlendshapes[0].categories)scores[index]=score
      return [
        frame.displayWidth,frame.displayHeight,
        ...facialTransformationMatrixes[0].data,...points(faceLandmarks[0]),...scores
      ]
    }
  }
  if(kind==='hands'){
    const task=await HandLandmarker.createFromOptions(files,{...options,numHands:2})
    return (frame,time)=>{
      const {landmarks,worldLandmarks,handedness}=task.detectForVideo(frame,time)
      return worldLandmarks.flatMap((world,i)=>[
        Number(handedness[i][0].categoryName==='Left'),handedness[i][0].score,
        ...points(landmarks[i]),...points(world)
      ])
    }
  }
  const task=await PoseLandmarker.createFromOptions(files,options)
  return (frame,time)=>{
    const {landmarks,worldLandmarks}=task.detectForVideo(frame,time)
    return worldLandmarks.length?[...joints(landmarks[0]),...joints(worldLandmarks[0])]:[]
  }
}

let detect:Awaited<ReturnType<typeof start>>
self.onmessage=async({data})=>{
  const frame:VideoFrame|undefined=data.frame
  try{
    if(frame){
      self.postMessage({answer:Float64Array.from(detect(frame,data.time))})
    }else{
      detect=await start(data.kind,data.base)
      self.postMessage({ready:true})
    }
  }catch(error){
    self.postMessage({error:String(error)})
  }finally{
    frame?.close()
  }
}
