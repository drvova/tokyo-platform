// Only starts the program in main.odin, with the libraries of the Odin compiler.
import './odin.js'
import './wgpu.js'
import url from './station.wasm?url'
import { start } from '../web/web.js'

const {odin}=window
const memory=new odin.WasmMemoryInterface()
odin.gpu=new odin.WebGPUInterface(memory)
// Vite only finds a worker that is written like this.
window.openTracker=name=>new Worker(new URL('../tracking/tracking.js',import.meta.url),{type:'module',name})

start(url,{
  imports:{...odin.setupDefaultImports(memory),wgpu:odin.gpu.getInterface()},
  started(exports) {
    memory.setExports(exports)
    memory.setMemory(exports.memory)
  },
  failed() {
    if(document.body.classList.contains('ready'))return
    document.getElementById('loading').classList.add('failed')
    document.getElementById('status').replaceChildren(document.getElementById('loadFailure').content.cloneNode(true))
  }
})
