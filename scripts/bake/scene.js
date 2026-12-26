// Only starts the program in scene.odin.
import url from './bake.wasm?url'
import { start } from '../../web/web.js'

// Outside of the promise, so that scripts/bake.mjs hears of it.
start(url,{failed:error=>setTimeout(()=>{throw error})})
