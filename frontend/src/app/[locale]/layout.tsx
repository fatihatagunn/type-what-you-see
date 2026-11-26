import { NextIntlClientProvider } from "next-intl";
import { getMessages, getTranslations, setRequestLocale } from "next-intl/server";
import { Google_Sans_Code, Google_Sans_Flex, Unbounded } from "next/font/google";
import { notFound } from "next/navigation";
import type { ReactNode } from "react";

import { AppHeader } from "@/components/AppHeader";
import { AppFooter } from "@/components/AppFooter";
import { RuntimeConfigProvider } from "@/lib/runtime-config";
import { LOCALES, isLocale } from "@/i18n/locales";
import "../globals.css";

const sans = Google_Sans_Flex({
  subsets: ["latin", "latin-ext"],
  variable: "--font-sans",
  display: "swap",
});
const code = Google_Sans_Code({
  subsets: ["latin", "latin-ext"],
  variable: "--font-code",
  display: "swap",
});
const display = Unbounded({
  subsets: ["latin", "latin-ext"],
  variable: "--font-display",
  display: "swap",
});

export const dynamicParams = false;

export function generateStaticParams() {
  return LOCALES.map((locale) => ({ locale }));
}

export async function generateMetadata({ params }: { params: Promise<{ locale: string }> }) {
  const { locale } = await params;
  const t = await getTranslations({ locale, namespace: "meta" });
  return { title: t("title"), description: t("description") };
}

export default async function LocaleLayout({
  children,
  params,
}: {
  children: ReactNode;
  params: Promise<{ locale: string }>;
}) {
  const { locale } = await params;
  if (!isLocale(locale)) notFound();
  setRequestLocale(locale);
  const messages = await getMessages();

  return (
    <html lang={locale} className={`${sans.variable} ${code.variable} ${display.variable}`}>
      <body className="min-h-dvh bg-stage text-on-surface font-sans antialiased flex flex-col">
        <NextIntlClientProvider locale={locale} messages={messages}>
          <RuntimeConfigProvider>
            <AppHeader />
            <main className="flex-1">{children}</main>
            <AppFooter />
          </RuntimeConfigProvider>
        </NextIntlClientProvider>
      </body>
    </html>
  );
}
