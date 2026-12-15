import type { Metadata, Viewport } from "next";
import { IBM_Plex_Sans_Thai } from "next/font/google";
import Link from "next/link";
import { notFound } from "next/navigation";
import type { ReactNode } from "react";
import { isLocale, text } from "@/lib/i18n";
import "../globals.css";

const plex = IBM_Plex_Sans_Thai({
  subsets: ["thai", "latin"], weight: ["400", "600", "700"], variable: "--font-plex",
});

export const metadata: Metadata = {
  title: "ALLNOVA",
  description: "Knowledge Without Boundaries.",
};
export const viewport: Viewport = { themeColor: "#0b1b3a" };

export default async function Layout({ children, params }: {
  children: ReactNode; params: Promise<{ locale: string }>;
}) {
  const { locale } = await params;
  if (!isLocale(locale)) notFound();
  return (
    <html lang={locale} className={plex.variable}>
      <body className="bg-slate-50 font-sans text-base text-slate-900">
        <header className="bg-ink text-white">
          <div className="mx-auto flex max-w-3xl items-center justify-between px-4 py-4">
            <Link href={`/${locale}`} className="text-xl font-bold">ALL<span className="text-nova">NOVA</span></Link>
            <Link href={locale === "th" ? "/en" : "/th"} className="text-sm underline">{text[locale].other}</Link>
          </div>
        </header>
        <main className="mx-auto max-w-3xl px-4 py-8">{children}</main>
      </body>
    </html>
  );
}
