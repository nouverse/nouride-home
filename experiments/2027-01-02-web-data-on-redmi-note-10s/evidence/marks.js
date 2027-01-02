// In the page before any of its scripts (the kit's own marks, kit/measure.mjs): when each thing a person waits for is first
// there, on the page's clock. What was seen goes to between.ts once, when the page has been quiet for a while.
(() => {
  const seen = {};
  const note = (name) => { if (!(name in seen)) seen[name] = performance.now(); };
  const look = () => {
    if (document.querySelector("#root > *")) note("app");
    if (document.querySelector('[aria-busy="true"][aria-label="loading"]')) note("skeleton");
    const one = document.querySelector("[data-person], [data-agent]");
    if (one && !("message" in seen)) {
      note("message");
      // And when the browser had put it on the screen: the frame after the one it was drawn in.
      requestAnimationFrame(() => requestAnimationFrame(() => note("painted")));
      seen.answersBefore = performance.getEntriesByType("resource").filter((each) => each.name.includes("/api/") && each.responseEnd > 0 && each.responseEnd < seen.message).length;
      seen.askedBefore = performance.getEntriesByType("resource").filter((each) => each.name.includes("/api/")).length;
    }
    if (document.querySelector("[data-copy]")) note("copy");
    else if ("message" in seen) note("current");
    const line = document.querySelector("[data-from-device]")?.textContent;
    if (line) seen.line = line;
  };
  new MutationObserver(look).observe(document, { childList: true, subtree: true, attributes: true, attributeFilter: ["data-copy"] });
  new PerformanceObserver((list) => { for (const entry of list.getEntries()) if (entry.name === "first-contentful-paint") seen.fcp = entry.startTime; }).observe({ type: "paint", buffered: true });
  window.__marks = { seen, origin: performance.timeOrigin };
})();
