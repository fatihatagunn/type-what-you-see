"use client";

import { useEffect } from "react";

// Unknown paths outside a locale: send the browser to the localized landing page,
// where FastAPI picks the language from the cookie or Accept-Language.
export default function NotFound() {
  useEffect(() => {
    window.location.replace("/");
  }, []);
  return (
    <html lang="tr">
      <body />
    </html>
  );
}
