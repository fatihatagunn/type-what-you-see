# Spike: Vertex AI with participants' API keys

PROJECT_SPEC.md §7.8.1. Session 1 ran on 2026-11-29 in a personal test project (`twys-spike`). The key was bound to a service account that has only **Vertex AI User**, and it was restricted to the Vertex AI API. The script is `backend/scripts/spike/vertex_spike.py`; it never prints the key.

**Status:** questions 1–4 answered. Question 5 (broken setups) and 6 (calibration) are still open; see "Next steps".

## Summary

| Question | Answer |
| --- | --- |
| 1. Image generation with a service-account-bound API key | **Works.** `gemini-3.1-flash-image`, aspect ratio set with `image_config.aspect_ratio`. 15–17 s per image |
| 2. Image embeddings with the same key | **`gemini-embedding-2` does not work** (401, API keys not supported). **`multimodalembedding@001` works** through the REST `predict` endpoint. No project ID needed |
| 3. Commentary (text generation with image input) | **Works.** `gemini-3.1-flash-lite`, about 4.7 s with two 512 px JPEGs |
| 4. Cheapest useful validation | `countTokens` on `gemini-3.1-flash-lite`. It is free and catches an invalid or deleted key. Whether it catches missing billing or a missing role is still to be tested (question 5) |
| Does the request need the project ID? | **No.** With the key alone, the service resolves the key's own project and uses `europe-west1`. The setup guide doesn't need to ask for the project ID |

Fallbacks A and B from the spec are **not needed**: `multimodalembedding@001` is a working multimodal embedding with API keys.

## Setting up the key (what the console shows in November 2026)

- The console now calls Vertex AI the **"Agent Platform API"**. The setup guide must use this name, and mention "Vertex AI" alongside it.
- **Create credentials → API key** opens one dialog. Choose the API under "Select API restrictions" first. The **service account** field appears only after the Agent Platform API or the Gemini API is selected.
- The dialog says that only the Agent Platform (Vertex) API and the Gemini API support keys bound to a service account. It also says that an organisation policy can block such keys in projects that belong to an organisation.
- Leave "Application restrictions" at **None**. Requests come from Cloud Run, whose IPs aren't fixed.

## Endpoints and SDK

- **SDK:** `genai.Client(vertexai=True, api_key=key)` with no project or location. Requests go to `https://aiplatform.googleapis.com/`. Error messages show that the server resolves them to `projects/<project number>/locations/europe-west1/…`.
- **Embeddings:** call `POST https://aiplatform.googleapis.com/v1/publishers/google/models/multimodalembedding@001:predict` with httpx and the key in the `x-goog-api-key` header, never in the URL. Body: `{"instances": [{"image": {"bytesBase64Encoded": …}}]}`. The response holds `predictions[0].imageEmbedding`, a vector of 1408 floats.
  - The SDK's `embed_content` **drops the image** for this model ("Non-text part found, only returning text parts") and gets `400 Empty instances`. Use REST.
- **Danger, SDK fallback:** when `api_key` is missing, `genai.Client(vertexai=True)` falls back to Application Default Credentials and the project from the environment. On Cloud Run that is the app's own service account and project. The backend must:
  - always pass `api_key` explicitly and refuse to build a client without one;
  - never set `GOOGLE_API_KEY`, `GOOGLE_CLOUD_PROJECT` or `GOOGLE_GENAI_USE_VERTEXAI` in the runtime.

  The disabled Vertex AI API in the app project, and the missing IAM role, are the second and third lines of defence.
- **`global` versus the default region:** with project and `location=global`, `gemini-embedding-2` is visible but rejects API keys. With the key alone (region `europe-west1`) it isn't found at all.
- **Which calls used which mode:**
  - with project and `location=global`: the two image generations and the first commentary;
  - with the key alone: the embeddings, the second commentary and `countTokens` on the image model.
  - **Recommendation:** use the key alone everywhere. Confirm image generation in key-only mode with one call in session 2.
- **API keys are not supported by:**
  - `ModelGardenService.ListPublisherModels`, so we can't list models with a participant's key;
  - `PredictionService.EmbedContent` (`gemini-embedding-2`).

## Models and cost

| Use | Model | Measured | Price (check the Vertex AI pricing page before the event) |
| --- | --- | --- | --- |
| Image generation | `gemini-3.1-flash-image` | 1120 output tokens per image at 1K. 1:1 → 1024×1024, 16:9 → 1376×768. PNG, about 2.2 MB | $30 per 1M image output tokens → **about $0.034 per image** |
| Alternative | `gemini-2.5-flash-image` | Available (countTokens) | About $0.039 per image; retirement listed for 2027-03-15 |
| Embedding | `multimodalembedding@001` | 1408 dimensions, 2–3.4 s | About $0.0001 per image |
| Commentary | `gemini-3.1-flash-lite` | 2221 input tokens for two 512 px images, about 20 output tokens | A fraction of a cent |
| Validation | `countTokens` on `gemini-3.1-flash-lite` | 0.5 s | Free |

Model IDs that returned 404 (not found in this project or region): `gemini-3.1-flash-lite-preview`, `gemini-2.5-flash-lite`, `gemini-3.1-flash-image-preview`, `gemini-embedding-2-preview`.

**Recommendation:**
- `IMAGE_MODEL=gemini-3.1-flash-image`
- `EMBEDDING_MODEL=multimodalembedding@001`
- `COMMENTARY_MODEL=gemini-3.1-flash-lite`
- `KEY_CHECK_MODEL=gemini-3.1-flash-lite` (validated with `countTokens`)
- `IMAGE_COST_ESTIMATE_USD=0.04` stays as a rounded-up hint.

## Latency and image handling

- Images take 15–17 s. The round timers and the "generating…" state must allow for 20 s or more.
- Commentary with two original 2 MB PNGs took **87 s**; with 512 px JPEGs it took **4.7 s**. Always downscale images before sending them to commentary or embeddings, and store them as JPEG or WebP rather than the model's PNG.

## Error codes seen so far

| Situation | HTTP | `status` | `reason` | Message |
| --- | --- | --- | --- | --- |
| Invalid or unknown key | 401 | `UNAUTHENTICATED` | `CREDENTIALS_MISSING` | "API keys are not supported by this API. Expected OAuth2 access token…" |
| Endpoint that doesn't accept API keys | 401 | `UNAUTHENTICATED` | `CREDENTIALS_MISSING` | Same message as above |
| Wrong project ID in the path | 403 | `PERMISSION_DENIED` | `CONSUMER_INVALID` | "Permission denied on resource project …" |
| Unknown model ID | 404 | `NOT_FOUND` | — | "Publisher model `…` was not found or your project does not have access to it" |

An invalid key and an unsupported endpoint return the **same** error. So validation must use an endpoint known to accept keys (`countTokens`); a 401 there means the key is wrong or deleted.

## Similarity

- The same prompt rendered at 1:1 and 16:9 (same subject, different composition) gives cosine **0.854** with `multimodalembedding@001`.
- Calibration (question 6) is still to be done.

## Calls used

Session 1:
- **8 billed calls succeeded:** 2 images, 3 embeddings, 2 commentary, 1 text.
- **4 calls were rejected at authentication** (401/400), so they aren't billed.
- Estimated cost: **under $0.08**.

## Next steps

1. **Question 5, broken setups.** Done in `twys-spike` one at a time, each restored right after, each tested with `countTokens`, all free:
   - remove the service account's role;
   - restrict the key to a different API;
   - disable the Agent Platform API (Fatih runs this);
   - unlink billing (Fatih, optional).
2. **Question 6, calibration.** About 24 images: 8 subjects × (original, close rewording, different style). This is about $0.82 for the images plus 24 embeddings. Unrelated pairs come from cross-pairing at no extra cost. Pick `SIMILARITY_FLOOR` and `SIMILARITY_CEIL` from the distribution.
3. Update `docs/participant-setup.md` and the in-app guide with the console names and error messages above.
