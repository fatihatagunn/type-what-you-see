import createClient from "openapi-fetch";

import type { components, paths } from "./schema";

// Same origin in every environment, so cookies travel without CORS.
export const api = createClient<paths>({ baseUrl: "", credentials: "same-origin" });

export type PublicConfig = components["schemas"]["PublicConfig"];
