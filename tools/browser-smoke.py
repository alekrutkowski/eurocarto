"""Exercise the generated widgets and capture actual README illustrations.

Run tools/render-tutorials.R first. Developer-only requirements:
    python -m pip install playwright pillow
    python -m playwright install chromium
    python tools/browser-smoke.py

EUROCARTO_CHROMIUM may point to a compatible Chromium/headless-shell executable.
No website is published. Only the local, generated example files are opened.
"""
from __future__ import annotations

import io
import json
import os
from datetime import datetime, timezone
from pathlib import Path

from PIL import Image
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]
FIGURES = ROOT / "docs" / "figures"
EXAMPLES = ROOT / "docs" / "interactive"


def require(condition, message):
    if not condition:
        raise AssertionError(message)


def require_transparent_labels(page, filename):
    if filename not in {"hex-map.html", "timeline.html"}:
        return
    labels = page.locator(".leaflet-tooltip.eurocarto-label")
    require(labels.count() == 41, f"{filename}: all country labels are present")
    clear = labels.evaluate_all("""elements => elements.every(element => {
      const style = getComputedStyle(element);
      return style.backgroundColor === 'rgba(0, 0, 0, 0)' && style.boxShadow === 'none';
    })""")
    require(clear, f"{filename}: permanent labels leave map colours visible")
    aligned = page.evaluate("""() => {
      const map = HTMLWidgets.find('.leaflet').getMap();
      const origin = map.getContainer().getBoundingClientRect();
      const errors = [];
      map.eachLayer(layer => {
        const tip = layer.getTooltip && layer.getTooltip();
        if (!tip || tip.options.className !== 'eurocarto-label') return;
        const box = tip.getElement().getBoundingClientRect();
        const point = map.latLngToContainerPoint(tip.getLatLng());
        errors.push(Math.abs(box.left + box.width / 2 - origin.left - point.x),
                    Math.abs(box.top + box.height / 2 - origin.top - point.y));
      });
      return errors.length === 82 && errors.every(value => value <= 2);
    }""")
    require(aligned, f"{filename}: permanent labels stay centred on their locations")
    unobscured = labels.evaluate_all("""elements => {
      const controls = Array.from(document.querySelectorAll('.leaflet-control'),
                                  node => node.getBoundingClientRect());
      return elements.every(element => {
        const box = element.getBoundingClientRect();
        const x = box.left + box.width / 2, y = box.top + box.height / 2;
        return controls.every(control => x < control.left || x > control.right ||
                                           y < control.top || y > control.bottom);
      });
    }""")
    require(unobscured, f"{filename}: map controls leave every country label visible")


def run():
    FIGURES.mkdir(parents=True, exist_ok=True)
    report = {"checked_utc": datetime.now(timezone.utc).isoformat(), "checks": []}
    with sync_playwright() as pw:
        launch = {"headless": True, "args": ["--disable-dev-shm-usage"]}
        if os.environ.get("EUROCARTO_CHROMIUM"):
            launch["executable_path"] = os.environ["EUROCARTO_CHROMIUM"]
        browser = pw.chromium.launch(**launch)
        report["browser"] = browser.version
        context = browser.new_context(viewport={"width": 1140, "height": 780},
                                      device_scale_factor=1, color_scheme="light")
        for filename, image_name in [("hex-map.html", "interactive.png"),
                                     ("regions.html", "interactive-regions.png"),
                                     ("projected-plotly.html", "plotly.png"),
                                     ("timeline.html", "timeline.png")]:
            page = context.new_page()
            errors = []
            requests = []
            page.on("pageerror", lambda error: errors.append(str(error)))
            page.on("request", lambda request: requests.append(request.url))
            page.goto((EXAMPLES / filename).as_uri(), wait_until="load")
            widget = page.locator(".eurocarto-root")
            widget.wait_for(state="visible")
            page.wait_for_timeout(350)
            require(widget.get_attribute("data-eurocarto-theme") == "light",
                    f"{filename}: initial light OS theme")
            require_transparent_labels(page, filename)
            page.emulate_media(color_scheme="dark")
            page.wait_for_timeout(250)
            require(widget.get_attribute("data-eurocarto-theme") == "dark",
                    f"{filename}: follow OS dark theme")
            require_transparent_labels(page, filename)
            page.get_by_role("button", name="Switch between light and dark map theme").click()
            page.wait_for_timeout(200)
            require(widget.get_attribute("data-eurocarto-theme") == "light",
                    f"{filename}: manual theme toggle")
            page.emulate_media(color_scheme="light")
            widget.screenshot(path=str(FIGURES / image_name))
            checks = ["rendered", "OS theme tracking", "manual theme toggle"]

            if filename == "timeline.html":
                slider = page.get_by_role("slider", name="Map time period")
                require(slider.count() == 1, "time slider exists")
                require(slider.get_attribute("max") == "4", "five frames present")
                colour = lambda: page.evaluate("""() => {
                  const map = HTMLWidgets.find('.leaflet').getMap();
                  return map.layerManager.getLayer('shape', 'MT').options.fillColor;
                }""")
                before = colour()
                slider.evaluate("el => { el.value = '4'; el.dispatchEvent(new Event('input')); }")
                page.wait_for_timeout(100)
                require(widget.get_attribute("data-eurocarto-frame") == "4", "slider updates frame")
                require(colour() != before, "slider changes a country's colour")
                tooltip = page.evaluate("""() => {
                  const layer = HTMLWidgets.find('.leaflet').getMap().layerManager.getLayer('shape', 'MT');
                  const content = layer.getTooltip().getContent();
                  return typeof content === 'string' ? content : content.textContent;
                }""")
                require("2024" in tooltip and "Malta" in tooltip, "tooltip follows selected time")
                page.get_by_role("button", name="Play the map time series").click()
                page.wait_for_function("document.querySelector('.eurocarto-root').dataset.eurocartoFrame === '1'",
                                       timeout=3000)
                page.get_by_role("button", name="Pause the map time series").click()
                stopped = widget.get_attribute("data-eurocarto-frame")
                page.wait_for_timeout(750)
                require(widget.get_attribute("data-eurocarto-frame") == stopped, "pause stops playback")
                frames = []
                for index in range(5):
                    slider.evaluate("(el, i) => { el.value = String(i); el.dispatchEvent(new Event('input')); }", index)
                    page.wait_for_timeout(100)
                    frames.append(Image.open(io.BytesIO(widget.screenshot())).convert("RGB"))
                frames[0].save(FIGURES / "timeline.gif", save_all=True, append_images=frames[1:],
                               duration=750, loop=0, optimize=True)
                checks += ["five aligned frames", "colour updates", "tooltip updates", "play", "pause"]

            if filename in {"hex-map.html", "timeline.html"}:
                present = page.evaluate("""() => {
                  const map = HTMLWidgets.find('.leaflet').getMap();
                  return ['MT', 'UA', 'UK', 'LI', 'GE'].every(id => !!map.layerManager.getLayer('shape', id));
                }""")
                require(present, "small and requested countries have actual layers")
                checks += ["MT UA UK LI GE layers present", "transparent and centred permanent labels in both themes",
                           "all country labels clear of controls"]
            if filename == "projected-plotly.html":
                traces = page.evaluate("document.querySelector('.plotly').data.length")
                require(traces >= 41, "Plotly contains country traces")
                checks.append("projected Plotly country traces present")
            require(not errors, f"{filename}: JavaScript errors: {errors}")
            remote = [url for url in requests if url.startswith(("https:", "http:"))]
            require(not remote, f"{filename}: unexpected network requests: {remote}")
            report["checks"].append({"file": filename, "passed": checks,
                                      "javascript_errors": errors, "remote_requests": remote})
            page.close()
        context.close()
        browser.close()
    output = ROOT / "docs" / "browser-validation.json"
    output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"status": "passed", "widgets": len(report["checks"]),
                      "report": str(output.relative_to(ROOT))}))


if __name__ == "__main__":
    run()
