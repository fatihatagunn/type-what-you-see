import { useTranslations } from "next-intl";

export function AppFooter() {
  const t = useTranslations("footer");
  return (
    <footer className="px-6 py-6 text-center text-xs text-muted">
      {/* GDG Trabzon logo goes here once Fatih provides the file (spec §15 #15). */}
      <p>{t("tagline")}</p>
    </footer>
  );
}
