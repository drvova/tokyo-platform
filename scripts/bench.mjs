// Puts what station/bench.odin exports on `window.bench`. Only in this Vite server.
export const bench={name:'bench',enforce:'pre',transform(src,id){
  if(id.endsWith('/station/main.js'))
    return src.replace('memory.setExports(exports)','memory.setExports(window.bench=exports)')
}}
