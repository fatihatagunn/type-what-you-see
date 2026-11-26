import { useTranslations } from "next-intl";
import { setRequestLocale } from "next-intl/server";
import { use } from "react";

import { Logo } from "@/components/Logo";

export default function LandingPage({ params }: { params: Promise<{ locale: string }> }) {
  const { locale } = use(params);
  setRequestLocale(locale);
  const t = useTranslations("landing");

  return (
    <section className="mx-auto flex max-w-3xl flex-col items-center gap-8 px-6 py-20 text-center">
      <Logo className="h-28 w-28" />
      <h1 className="font-display text-4xl leading-tight sm:text-6xl">
        {t("title")}
        <span className="cursor-blink" aria-hidden="true">
          _
        </span>
      </h1>
      <p className="max-w-xl text-lg text-muted">{t("tagline")}</p>
      <p className="rounded-full bg-surface px-4 py-2 text-sm text-muted">{t("comingSoon")}</p>
    </section>
  );
}
