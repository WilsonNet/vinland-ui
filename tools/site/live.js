// Mounts the WebAssembly examples (vinland-ui rendered with WebGL2) over the static
// screenshots. If WebGL2 or WebAssembly is unavailable the screenshots stay.
(function () {
  const wasm = document.currentScript.dataset.wasm;
  const canvases = document.querySelectorAll('.preview canvas');
  if (!wasm || !canvases.length || !window.odin || !window.WebAssembly) return;
  try {
    const c = document.createElement('canvas');
    if (!c.getContext('webgl2')) return;
  } catch (e) { return; }
  // The download is large: wait until an example is near the viewport
  const io = new IntersectionObserver(es => {
    if (!es.some(e => e.isIntersecting)) return;
    io.disconnect();
    window.odin.runWasm(wasm).catch(err => console.warn('vinland-ui live demos unavailable:', err));
  }, { rootMargin: '600px' });
  canvases.forEach(c => io.observe(c.parentElement));
})();
