// A microtask would continue inside the same long task. Return control to
// the browser between CPU batches so input and the loading sign can update.
export function yieldPage() {
  return new Promise<void>(resolve=>setTimeout(resolve,0))
}
