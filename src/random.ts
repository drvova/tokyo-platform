// Matches `random` in model/random.odin.
export function random(seed:number):()=>number {
  return ()=>(seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296
}
