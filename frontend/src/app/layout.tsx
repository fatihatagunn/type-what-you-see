import type { ReactNode } from "react";

// The real root layout (with <html>) is app/[locale]/layout.tsx. This pass-through
// exists so app/not-found.tsx can render the exported 404 page.
export default function RootLayout({ children }: { children: ReactNode }) {
  return children;
}
