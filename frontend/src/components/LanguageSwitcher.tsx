"use client";

import { useLocale, useTranslations } from "next-intl";
import { usePathname, useRouter } from "next/navigation";

import { LOCALES, rememberLocale, stripLocalePrefix, type Locale } from "@/i18n/locales";

/** The cookie decides the language, never the URL (spec §8.4). */
export function LanguageSwitcher() {
  const t = useTranslations("language");
  const current = useLocale();
  const pathname = usePathname();
  const router = useRouter();

  function choose(locale: Locale) {
    if (locale === current) return;
    rememberLocale(locale);
    router.push(`/${locale}${stripLocalePrefix(pathname)}${window.location.search}`);
  }

  return (
    <div role="group" aria-label={t("label")} className="flex rounded-full bg-surface p-1 text-sm">
      {LOCALES.map((locale) => (
        <button
          key={locale}
          type="button"
          lang={locale}
          aria-pressed={locale === current}
          onClick={() => choose(locale)}
          className={
            locale === current
              ? "rounded-full bg-primary px-3 py-1 font-medium text-on-primary"
              : "rounded-full px-3 py-1 text-muted hover:text-on-surface"
          }
        >
          {t(locale)}
        </button>
      ))}
    </div>
  );
}
