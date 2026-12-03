function(el, x, data) {
  "use strict";
  if (el._eurocartoTheme) el._eurocartoTheme.cleanup();
  var map = data.backend === "leaflet" ? this : null;
  var media = window.matchMedia("(prefers-color-scheme: dark)");
  var followsSystem = data.theme === "auto";
  var dark = followsSystem ? media.matches : data.theme === "dark";
  var style = document.createElement("style");
  style.textContent = ".eurocarto-root{background:var(--ec-bg);color:var(--ec-fg)}" +
    ".eurocarto-root .eurocarto-panel,.eurocarto-root .leaflet-control-attribution," +
    ".eurocarto-root .leaflet-control-zoom a{background:var(--ec-panel);color:var(--ec-fg)}" +
    ".eurocarto-root .eurocarto-panel{box-shadow:0 1px 5px #0002}" +
    ".eurocarto-root .leaflet-popup-content-wrapper,.eurocarto-root .leaflet-popup-tip," +
    ".eurocarto-root .leaflet-tooltip{background:var(--ec-panel);color:var(--ec-fg)}" +
    ".eurocarto-root .leaflet-tooltip.eurocarto-label{background:transparent;border:0;box-shadow:none;padding:0;pointer-events:none;color:#14212b;font-weight:600;text-shadow:1px 0 1px #fff,-1px 0 1px #fff,0 1px 1px #fff,0 -1px 1px #fff}" +
    ".eurocarto-root .leaflet-tooltip.eurocarto-label:before{display:none}" +
    ".eurocarto-root .eurocarto-button{font:12px system-ui,sans-serif;padding:7px 10px;" +
    "border:1px solid var(--ec-line);border-radius:6px;cursor:pointer;background:var(--ec-panel);color:var(--ec-fg)}" +
    ".eurocarto-root .eurocarto-button:focus-visible,.eurocarto-root input:focus-visible{outline:3px solid #d6a542;outline-offset:2px}" +
    ".eurocarto-root .eurocarto-timeline{display:flex;align-items:center;gap:9px;max-width:calc(100vw - 80px);flex-wrap:wrap}" +
    ".eurocarto-root .eurocarto-timeline input{width:min(230px,40vw);accent-color:#2786a3}" +
    ".eurocarto-root .eurocarto-timeline output{font-variant-numeric:tabular-nums;min-width:4em;text-align:center}";
  el.appendChild(style);
  el.classList.add("eurocarto-root");
  var button = document.createElement("button");
  button.type = "button";
  button.className = "eurocarto-button";
  button.setAttribute("aria-label", "Switch between light and dark map theme");
  var control, legend, labelFrame = null;
  if (map) {
    control = L.control({position: "topright"});
    control.onAdd = function() {
      var box = L.DomUtil.create("div", "eurocarto-theme-control");
      box.appendChild(button);
      L.DomEvent.disableClickPropagation(box);
      L.DomEvent.disableScrollPropagation(box);
      return box;
    };
    control.addTo(map);
  } else {
    button.style.cssText = "position:absolute;right:12px;top:10px;z-index:20";
    el.style.position = "relative";
    el.appendChild(button);
    if (data.legend) {
      legend = document.createElement("div");
      legend.style.cssText = "position:absolute;right:20px;bottom:80px;z-index:10";
      legend.innerHTML = data.legend;
      el.appendChild(legend);
    }
  }
  function apply() {
    var bg = dark ? "#14212b" : "#ffffff";
    var fg = dark ? "#f3f6f9" : "#182c3a";
    el.style.setProperty("--ec-bg", bg);
    el.style.setProperty("--ec-fg", fg);
    el.style.setProperty("--ec-panel", dark ? "#1c2d39" : "#ffffff");
    el.style.setProperty("--ec-line", dark ? "#506675" : "#c2d0d9");
    el.style.backgroundColor = bg;
    el.dataset.eurocartoTheme = dark ? "dark" : "light";
    button.textContent = dark ? "Light theme" : "Dark theme";
    button.setAttribute("aria-pressed", String(dark));
    if (map) {
      if (labelFrame !== null) window.cancelAnimationFrame(labelFrame);
      labelFrame = window.requestAnimationFrame(function() {
        labelFrame = null;
        map.eachLayer(function(layer) {
          var tooltip = layer.getTooltip ? layer.getTooltip() : null;
          var element = tooltip && tooltip.getElement ? tooltip.getElement() : null;
          if (element && element.classList.contains("eurocarto-label")) tooltip.update();
        });
      });
    }
    if (!map && window.Plotly) {
      var changes = {paper_bgcolor: bg, plot_bgcolor: bg, "font.color": fg,
        "title.font.color": fg, "legend.bgcolor": bg, "legend.font.color": fg};
      if (el.layout && Array.isArray(el.layout.annotations)) {
        el.layout.annotations.forEach(function(a, i) {
          changes["annotations[" + i + "].font.color"] = fg;
        });
      }
      Plotly.relayout(el, changes);
    }
  }
  button.addEventListener("click", function() { followsSystem = false; dark = !dark; apply(); });
  function systemChanged(e) { if (followsSystem) { dark = e.matches; apply(); } }
  if (media.addEventListener) media.addEventListener("change", systemChanged);
  else if (media.addListener) media.addListener(systemChanged);
  apply();
  el._eurocartoTheme = {cleanup: function() {
    if (media.removeEventListener) media.removeEventListener("change", systemChanged);
    else if (media.removeListener) media.removeListener(systemChanged);
    if (map && control) map.removeControl(control);
    if (labelFrame !== null) window.cancelAnimationFrame(labelFrame);
    if (button.parentNode) button.parentNode.removeChild(button);
    if (style.parentNode) style.parentNode.removeChild(style);
    if (legend && legend.parentNode) legend.parentNode.removeChild(legend);
  }};
}
