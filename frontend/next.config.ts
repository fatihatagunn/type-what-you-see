import type { NextConfig } from "next";
import createNextIntlPlugin from "next-intl/plugin";

const withNextIntl = createNextIntlPlugin("./src/i18n/request.ts");

// Static export only (spec §7.2): no middleware, route handlers, server actions or
// image optimisation. FastAPI serves `out/` in every deployed environment.
const nextConfig: NextConfig = {
  output: "export",
  trailingSlash: true,
  images: { unoptimized: true },
  poweredByHeader: false,
  reactStrictMode: true,
  // The dev server sits behind the compose proxy on localhost:8080.
  allowedDevOrigins: ["localhost"],
};

export default withNextIntl(nextConfig);
