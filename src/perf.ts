import type { Renderer } from './render'

// Odin measures the frames and fills the panel in.
export function perfMonitor(odin: Renderer, initialVisible: boolean, resize: () => void) {
  const root = document.getElementById('perf')!
  const toggle = document.getElementById('toggleStats')!
  const ratio = document.querySelector<HTMLSelectElement>('#pixelRatio')!
  const ratioKey = 'koenji.pixelRatio'
  try { ratio.value = localStorage.getItem(ratioKey) ?? '' } catch { /* Storage may be blocked. */ }
  if (ratio.selectedIndex < 0) ratio.selectedIndex = 0
  ratio.onchange = () => {
    resize()
    try { localStorage.setItem(ratioKey, ratio.value) } catch { /* Use this page only. */ }
  }

  const { memory } = performance as unknown as { memory?: { usedJSHeapSize: number } }
  if (!memory) {
    document.getElementById('perfHeapRow')!.hidden = true
    document.getElementById('perfHeap')!.hidden = true
  }

  function show(visible: boolean) {
    document.body.classList.toggle('perf', visible)
    root.setAttribute('aria-hidden', String(!visible))
    toggle.setAttribute('aria-expanded', String(visible))
    odin.render_perf_show(visible)
    return visible
  }
  show(initialVisible)

  return {
    get pixelRatio() { return Number(ratio.value) },
    toggle: () => show(!document.body.classList.contains('perf')),
    begin: odin.render_perf_begin,
    end(now: number, future: boolean) {
      odin.render_perf_end(now, window.visualViewport?.width ?? innerWidth, memory?.usedJSHeapSize ?? 0, future)
    }
  }
}
