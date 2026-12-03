library(eurocarto)

# Works offline after package installation. Values are synthetic.
euro_map(euro_demo(), layout = "hex", labels = TRUE)
euro_map(euro_demo(), layout = "square", labels = TRUE)
euro_facets(euro_demo("panel"), layout = "hex", ncol = 3)

# Optional interactive backend:
if (requireNamespace("leaflet", quietly = TRUE)) {
  euro_animate(euro_demo("panel"), layout = "hex", labels = TRUE)
}
