import { useLocale, useTranslations } from "next-intl";
import Link from "next/link";

import { EnvironmentBadge } from "./EnvironmentBadge";
import { LanguageSwitcher } from "./LanguageSwitcher";
import { Logo } from "./Logo";

export function AppHeader() {
  const t = useTranslations("meta");
  const locale = useLocale();
  return (
    <header className="flex items-center justify-between gap-4 px-4 py-3 sm:px-6">
      <Link
        href={`/${locale}/`}
        className="flex items-center gap-2 font-display text-sm sm:text-base"
      >
        <Logo className="h-8 w-8" />
        <span>{t("title")}</span>
      </Link>
      <div className="flex items-center gap-3">
        <EnvironmentBadge />
        <LanguageSwitcher />
      </div>
    </header>
  );
}
