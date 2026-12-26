// Only starts the program in tracking.odin, with MediaPipe.
import { FaceLandmarker, HandLandmarker, PoseLandmarker } from '@mediapipe/tasks-vision'
import wasmLoaderPath from '@mediapipe/tasks-vision/vision_wasm_module_internal.js?url'
import wasmBinaryPath from '@mediapipe/tasks-vision/vision_wasm_module_internal.wasm?url'
import url from './tracking.wasm?url'
import { start } from '../web/web.js'

self.vision={FaceLandmarker,HandLandmarker,PoseLandmarker,files:{wasmLoaderPath,wasmBinaryPath}}
start(url,{failed:error=>self.postMessage({error:String(error)})})
