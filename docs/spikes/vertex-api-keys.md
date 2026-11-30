# Spike: Vertex AI with participants' API keys

PROJECT_SPEC.md §7.8.1. Session 1 ran on 2026-11-29 in a personal test project (`twys-spike`). The key was bound to a service account that has only **Vertex AI User**, and it was restricted to the Vertex AI API. The script is `backend/scripts/spike/vertex_spike.py`; it never prints the key.

**Status:** done. Session 2 ran on 2026-11-30 with a new key bound to the same service account, allowed for both the Agent Platform API and the Gemini API.

## Summary

| Question | Answer |
| --- | --- |
| 1. Image generation with a service-account-bound API key | **Works.** `gemini-3.1-flash-image`, aspect ratio set with `image_config.aspect_ratio`. 15–17 s per image |
| 2. Image embeddings with the same key | **`gemini-embedding-2` does not work** (401, API keys not supported). **`multimodalembedding@001` works** through the REST `predict` endpoint. No project ID needed |
| 3. Commentary (text generation with image input) | **Works.** `gemini-3.1-flash-lite`, about 4.7 s with two 512 px JPEGs |
| 4. Cheapest useful validation | `countTokens` on `gemini-3.1-flash-lite`. It is free and catches an invalid or deleted key. It also catches a missing role, a wrong key restriction and a disabled API (session 2). Missing billing was not tested |
| Does the request need the project ID? | **Yes, for the `global` endpoint**, which we need because of the rate limits (session 2). With the key alone, the service resolves the key's own project but always uses `europe-west1`, where 429s were much more frequent. `global` needs `projects/<id or number>/locations/global/…`; the `-` wildcard is refused (403). The setup guide asks for the project ID |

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
- **`gemini-embedding-2` through the Gemini API (session 2):**
  - **Setup:** the same service-account-bound key, restricted to `generativelanguage.googleapis.com`, with the Gemini API enabled in the project. Client: `genai.Client(api_key=…)` without `vertexai`.
  - **Result:** the key authenticates, and `countTokens` works. `embed_content` on `gemini-embedding-2` returned **402 `RESOURCE_EXHAUSTED`**: "Your prepayment credits are depleted. Please go to AI Studio…"
  - **Why:** the Gemini API bills through AI Studio prepayment credits, separately from the Cloud billing account that the event credit is added to. Participants would need a second billing setup, so we keep Vertex AI with `multimodalembedding@001`.
  - **Constraint on mixing:** a key restricted to the Gemini API can't be switched back to Vertex AI, because of the constraint described under "Session 2 notes on broken setups".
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

All latencies were measured from a laptop on a slow home connection. They include uploading the request and downloading the response; a 2 MB PNG takes several seconds on that link. In production, Cloud Run (`europe-west1`) talks to Vertex AI (`europe-west1`) inside Google's network, and the browser downloads only a 512 px WebP thumbnail. Expect lower numbers there, and re-measure on test.

The `europe-west1` region the key resolves to is also the right one for us: it is close to Türkiye and to our Cloud Run service. Choosing `global` or another region doesn't help: `gemini-embedding-2` returned the same 401 in `global`, `us-central1` and `europe-west4`, because the restriction is on the method, not the region.

- Images take 15–17 s. The round timers and the "generating…" state must allow for 20 s or more.
- Commentary with two original 2 MB PNGs took **87 s**; with 512 px JPEGs it took **4.7 s**. Always downscale images before sending them to commentary or embeddings, and store them as JPEG or WebP rather than the model's PNG.

## Rate limits: 429 on image generation (session 2)

- **Sequential generation from one new project:**
  - **Key alone (`europe-west1`):** the first 3 images succeeded, then 21 of 21 requests returned `429 RESOURCE_EXHAUSTED` ("Resource exhausted. Please try again later.").
  - **`global` endpoint with project, back to back, 2 retries with jitter:** about 1 in 3 attempts succeeded.
  - **`global` endpoint with project, paced 30 s apart:** 9 of 9 succeeded. 3 needed no retry; 6 succeeded on the third attempt after two 429s.
  - **Sustained rate:** about 1 image per minute per project once the first burst was used up.
- **Why:** Google's Standard PayGo documentation says a 429 here is not a fixed quota. Throughput depends on the account's Vertex AI spend over the last 30 days, and new projects with no spend get a low baseline. Google recommends the `global` endpoint, avoiding sharp spikes, and backing off on retries.
- **What it means for the game:**
  - Each player uses their own project, so one player's limit doesn't affect another's.
  - 2 attempts per 3-minute round fits easily. Two attempts back to back may hit a 429; the backend retries twice with jitter (§7.8) and then shows "busy, try again in a moment" without using up the attempt.
  - **Use the `global` endpoint with the project ID for image generation and commentary.** This reverses the key-only recommendation above, so the setup guide asks for the project ID (stored in the encrypted key cookie, §6.1).
    - Validation calls `countTokens` on `global` with that project. A wrong project ID returns 403 `CONSUMER_INVALID`, which the setup flow reports as "project ID doesn't match the key".
    - Embeddings (`multimodalembedding@001`) stay on the regional `predict` endpoint with the key alone, which worked without 429s.
  - **The SDK picks up the environment's project.** `genai.Client(vertexai=True, api_key=…, location="global")` without `project` used `GOOGLE_CLOUD_PROJECT` from the container (`demo-twys`). Without that variable it sent `projects/None`. The backend must always pass `project` explicitly.
  - **A possible fallback, not relied on:** a key-only request to a model that doesn't exist returns a 404 whose message contains `projects/<project number>/…`. That would let the backend find the project number itself. The message format isn't a stable API, so we ask for the ID instead.
  - **A host's key is the bottleneck.** Generating a pool of 8 targets with one key takes about 8–10 minutes. Pools must be prepared before the event, and the UI must show progress and retry.
  - A 429 is not counted as an attempt, and the round timer keeps running. Re-test with the test environment and several real keys before the event.

| Situation | HTTP | `status` | `reason` | Message |
| --- | --- | --- | --- | --- |
| Invalid or unknown key | 401 | `UNAUTHENTICATED` | `CREDENTIALS_MISSING` | "API keys are not supported by this API. Expected OAuth2 access token…" |
| Endpoint that doesn't accept API keys | 401 | `UNAUTHENTICATED` | `CREDENTIALS_MISSING` | Same message as above |
| Wrong project ID in the path | 403 | `PERMISSION_DENIED` | `CONSUMER_INVALID` | "Permission denied on resource project …" |
| Unknown model ID | 404 | `NOT_FOUND` | — | "Publisher model `…` was not found or your project does not have access to it" |
| Service account lacks **Vertex AI User** (session 2) | 403 | `PERMISSION_DENIED` | `IAM_PERMISSION_DENIED` | "Permission 'aiplatform.endpoints.predict' denied on resource '//aiplatform.googleapis.com/projects/<number>/locations/europe-west1/publishers/google/models/…'" |
| Key restricted to another API (session 2) | 403 | `PERMISSION_DENIED` | `API_KEY_SERVICE_BLOCKED` | "Requests to this API aiplatform.googleapis.com method … are blocked." |
| Agent Platform API disabled in the key's project (session 2) | 403 | `PERMISSION_DENIED` | `SERVICE_DISABLED` | "Agent Platform API has not been used in project … before or it is disabled. Enable it by visiting …" The `ErrorInfo` metadata carries `activationUrl` and `consumer` |

Session 2 notes on broken setups:

- `countTokens` detects the missing role, the wrong restriction and the disabled API, so it remains the validation call. For a disabled API, the backend can show the `activationUrl` from the error details as the fix link. It identifies the participant's own project, so it is safe to show to them; it is never logged together with the key.
- **Timing:**
  - Removing the role took effect after about 1.5 minutes, and restoring it after about 1 minute.
  - After the restriction changed, requests alternated between success and `API_KEY_SERVICE_BLOCKED` for several minutes.
  - So the guide should say "wait 2–3 minutes and check again" after any fix.
- **Restoring the restriction failed.** Changing a service-account-bound key's API target back to `aiplatform.googleapis.com` with `gcloud services api-keys update` was refused with `FLOW_APIKEY_SERVICE_ACCOUNT_BINDING_FAILED_PRECONDITION`, which cites the managed constraint `iam.managed.disableServiceAccountApiKeyCreation`. The project has no organisation, so this is a Google default. The guide must tell participants to choose the Agent Platform API **when they create the key** and never change the restriction afterwards. If the restriction is wrong, delete the key and create a new one.
- **Editing the key in the console doesn't help either.** Fatih changed the restriction in the console and saved. The key didn't change, and no error was shown. Deleting the key and creating a new one worked.
- **Creating a key with both APIs is allowed.** A new key created in the console with both the Agent Platform API and the Gemini API worked with Vertex AI immediately.

An invalid key and an unsupported endpoint return the **same** error. So validation must use an endpoint known to accept keys (`countTokens`); a 401 there means the key is wrong or deleted.

## Similarity and calibration (session 2)

The same prompt rendered at 1:1 and 16:9 (same subject, different composition) gives cosine **0.854** with `multimodalembedding@001`.

**Calibration set:**
- 8 subjects with 3 generated images each (`gemini-3.1-flash-image`, 1:1):
  - **a:** the original prompt;
  - **b:** a close rewording, like a good player's attempt;
  - **c:** the same prompt in a different art style.
- Near-duplicates are image **a** cropped by 8% on each side and re-encoded as a 512 px JPEG at quality 70.
- Unrelated pairs are every image paired with every image of the other subjects (252 pairs).
- All embeddings were computed from 512 px JPEGs.
- The prompts are in `backend/scripts/spike/calibration.py`.

| Group | n | min | median | p95 | max |
| --- | --- | --- | --- | --- | --- |
| Near-duplicate (crop) | 8 | 0.823 | 0.909 | 0.945 | 0.941 |
| Rewording (a–b) | 8 | 0.788 | 0.907 | 0.958 | 0.956 |
| Different style (a–c) | 8 | 0.513 | 0.649 | 0.700 | 0.697 |
| Unrelated | 252 | 0.177 | 0.341 | 0.532 | 0.599 |

**Chosen mapping:** `score = clamp((cosine − 0.50) / (0.92 − 0.50), 0, 1) × 100`.

| Group | min | median | max |
| --- | --- | --- | --- |
| Near-duplicate | 77 | 97 | 100 |
| Rewording | 68 | 97 | 100 |
| Different style | 3 | 35 | 47 |
| Unrelated | 0 | 0 | 24 (96% score 10 or less) |

- `SIMILARITY_FLOOR=0.50`, `SIMILARITY_CEIL=0.92`, `CALIBRATION_VERSION=mme001-2026-11-30`.
- **Alternatives considered:**
  - Floor at the unrelated median (0.341) with ceiling 0.823 scores 30% of unrelated pairs above 10, and up to 53.
  - Floor 0.45 with ceiling 0.95 leaves good rewordings around 91 and spreads the top less.
- **Caveat:** 8 pairs per group is a small sample. Re-check the mapping with real attempts on the test environment before the event.

## Calls used

Session 1:
- **8 billed calls succeeded:** 2 images, 3 embeddings, 2 commentary, 1 text.
- **4 calls were rejected at authentication** (401/400), so they aren't billed.
- Estimated cost: **under $0.08**.

Session 2:
- **Calibration:** 24 images and 32 embeddings.
- **Probes:** about 30 one-token generations and free `countTokens` calls for the broken-setup tests. `watch` logs only changes, so the ledger shows fewer.
- **Not billed:** 54 image requests rejected with 429 and the 401/402 probes.
- Estimated cost: **about $0.83**.
- **Both sessions:** about $0.90.

## Next steps

1. **Re-check calibration and 429 handling** on the test environment with several real keys and real player prompts.
2. **Update the setup guide.** Update `docs/participant-setup.md` and the in-app guide with:
   - the console names;
   - the project ID step;
   - "choose the API when you create the key; if it is wrong, delete the key and create a new one";
   - "wait 2–3 minutes after a fix";
   - the error messages above.
3. **Set the runtime configuration from this report:**
   - `IMAGE_MODEL=gemini-3.1-flash-image`
   - `EMBEDDING_MODEL=multimodalembedding@001`
   - `COMMENTARY_MODEL=gemini-3.1-flash-lite`
   - `KEY_CHECK_MODEL=gemini-3.1-flash-lite`
   - `VERTEX_LOCATION=global`
   - `SIMILARITY_FLOOR=0.50`, `SIMILARITY_CEIL=0.92`, `CALIBRATION_VERSION=mme001-2026-11-30`
