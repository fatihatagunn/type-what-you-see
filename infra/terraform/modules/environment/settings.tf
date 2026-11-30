# App settings shared by both environments (spec §7.4), from the Vertex AI spike
# (docs/spikes/vertex-api-keys.md). var.app_settings overrides any of them.
locals {
  default_settings = {
    APP_TIME_ZONE           = "Europe/Istanbul"
    VERTEX_MODE             = "real"
    VERTEX_LOCATION         = "global"
    IMAGE_MODEL             = "gemini-3.1-flash-image"
    EMBEDDING_MODEL         = "multimodalembedding@001"
    COMMENTARY_MODEL        = "gemini-3.1-flash-lite"
    KEY_CHECK_MODEL         = "gemini-3.1-flash-lite"
    SIMILARITY_FLOOR        = "0.50"
    SIMILARITY_CEIL         = "0.92"
    CALIBRATION_VERSION     = "mme001-2026-11-30"
    IMAGE_COST_ESTIMATE_USD = "0.04"
  }
}
