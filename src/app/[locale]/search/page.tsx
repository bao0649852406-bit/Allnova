import { notFound } from "next/navigation";
import { isLocale, text } from "@/lib/i18n";
import { query } from "@/lib/supabase";
import { SearchForm } from "../search-form";

type Result = { article_id: string; title: string; summary: string };

export default async function Search({ params, searchParams }: {
  params: Promise<{ locale: string }>; searchParams: Promise<{ q?: string | string[] }>;
}) {
  const { locale } = await params;
  if (!isLocale(locale)) notFound();
  const raw = (await searchParams).q;
  const q = (typeof raw === "string" ? raw : "").trim().slice(0, 100);
  const t = text[locale];
  const results = q ? await query<Result>("rpc/search_articles", { q, lang: locale }) : [];

  return (
    <div className="space-y-6">
      <SearchForm locale={locale} q={q} />
      <h1 className="text-xl font-semibold">{t.results}</h1>
      {results === null && <p role="alert" className="rounded-xl bg-amber-100 p-4">{t.error}</p>}
      {results?.length === 0 && <p className="text-slate-500">{t.noResults}</p>}
      <ul className="space-y-3">
        {results?.map((r) => (
          <li key={r.article_id} className="rounded-xl border border-slate-200 bg-white p-4">
            <h2 className="font-semibold">{r.title}</h2>
            <p className="text-slate-600">{r.summary}</p>
          </li>
        ))}
      </ul>
    </div>
  );
}
