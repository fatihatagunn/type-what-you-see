"use client";

import { useTranslations } from "next-intl";

import { useRuntimeConfig } from "@/lib/runtime-config";

/** "Test environment · PR #12 · abc1234" outside production; nothing in production. */
export function EnvironmentBadge() {
  const t = useTranslations("environment");
  const state = useRuntimeConfig();
  if (state.status !== "ready" || !state.config.environmentLabel) return null;
  return (
    <span
      data-testid="environment-badge"
      className="rounded-full bg-warning-container px-3 py-1 text-xs font-medium text-on-warning-container"
    >
      {t("badge", { label: state.config.environmentLabel })}
    </span>
  );
}
