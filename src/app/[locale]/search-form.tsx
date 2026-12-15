import type { Locale } from "@/lib/i18n";
import { text } from "@/lib/i18n";

export function SearchForm({ locale, q = "" }: { locale: Locale; q?: string }) {
  return (
    <form action={`/${locale}/search`} className="flex gap-2">
      <input name="q" type="search" defaultValue={q} required placeholder={text[locale].search}
        aria-label={text[locale].search}
        className="min-w-0 flex-1 rounded-xl border border-slate-300 bg-white px-4 py-3" />
      <button className="rounded-xl bg-brand px-5 py-3 font-semibold text-white">{text[locale].button}</button>
    </form>
  );
}
