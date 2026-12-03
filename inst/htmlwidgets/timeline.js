function(el, x, data) {
  "use strict";
  var map = this;
  if (el._eurocartoTimeline) el._eurocartoTimeline.cleanup();
  function asArray(value) { return Array.isArray(value) ? value : [value]; }
  var ids = asArray(data.ids), names = asArray(data.names), times = asArray(data.times);
  var frames = asArray(data.frames);
  frames.forEach(function(frame) {
    frame.colors = asArray(frame.colors);
    frame.values = asArray(frame.values);
  });
  var layers = ids.map(function(id) { return map.layerManager.getLayer("shape", id); });
  var index = 0, timer = null;
  var control = L.control({position: "topright"});
  var button, slider, output;
  control.onAdd = function() {
    var box = L.DomUtil.create("div", "eurocarto-panel eurocarto-timeline");
    box.style.cssText = "padding:9px 12px;border-radius:8px;font:13px system-ui,sans-serif";
    button = document.createElement("button");
    button.type = "button"; button.className = "eurocarto-button";
    button.textContent = "Play"; button.setAttribute("aria-label", "Play the map time series");
    slider = document.createElement("input");
    slider.type = "range"; slider.min = "0"; slider.max = String(times.length - 1);
    slider.step = "1"; slider.value = "0"; slider.setAttribute("aria-label", "Map time period");
    output = document.createElement("output");
    output.setAttribute("aria-live", "polite");
    box.appendChild(button); box.appendChild(slider); box.appendChild(output);
    L.DomEvent.disableClickPropagation(box);
    L.DomEvent.disableScrollPropagation(box);
    return box;
  };
  control.addTo(map);
  function tooltip(i, value) {
    var box = document.createElement("div");
    var name = document.createElement("strong"); name.textContent = names[i];
    box.appendChild(name); box.appendChild(document.createElement("br"));
    box.appendChild(document.createTextNode(ids[i]));
    box.appendChild(document.createElement("br"));
    box.appendChild(document.createTextNode((data.title || "Value") + ": " + value));
    box.appendChild(document.createElement("br"));
    box.appendChild(document.createTextNode(times[index]));
    return box;
  }
  function render(next) {
    index = next;
    var frame = frames[index];
    layers.forEach(function(layer, i) {
      if (!layer) return;
      layer.setStyle({fillColor: frame.colors[i]});
      var tip = tooltip(i, frame.values[i]);
      if (layer.getTooltip && layer.getTooltip()) layer.setTooltipContent(tip);
      else layer.bindTooltip(tip);
      if (layer.getPopup && layer.getPopup()) layer.setPopupContent(tooltip(i, frame.values[i]));
      else layer.bindPopup(tooltip(i, frame.values[i]));
    });
    slider.value = String(index);
    slider.setAttribute("aria-valuetext", String(times[index]));
    output.textContent = times[index];
    el.dataset.eurocartoFrame = String(index);
  }
  function pause() {
    if (timer !== null) window.clearInterval(timer);
    timer = null;
    button.textContent = "Play";
    button.setAttribute("aria-label", "Play the map time series");
    button.setAttribute("aria-pressed", "false");
  }
  function play() {
    if (times.length < 2) return;
    if (index === times.length - 1) render(0);
    button.textContent = "Pause";
    button.setAttribute("aria-label", "Pause the map time series");
    button.setAttribute("aria-pressed", "true");
    timer = window.setInterval(function() {
      if (!el.isConnected) { pause(); return; }
      if (index + 1 >= times.length) {
        if (data.loop) render(0); else pause();
      } else render(index + 1);
    }, data.interval);
  }
  button.addEventListener("click", function() { if (timer === null) play(); else pause(); });
  slider.addEventListener("input", function() { pause(); render(Number(slider.value)); });
  function visibility() { if (document.hidden) pause(); }
  document.addEventListener("visibilitychange", visibility);
  if (times.length < 2) { button.disabled = true; slider.disabled = true; }
  render(0);
  map.on("unload", pause);
  el._eurocartoTimeline = {render: render, pause: pause, cleanup: function() {
    pause(); map.removeControl(control); map.off("unload", pause);
    document.removeEventListener("visibilitychange", visibility);
  }};
}
