import { notFound } from "next/navigation";
import { isLocale, text } from "@/lib/i18n";
import { query } from "@/lib/supabase";
import { SearchForm } from "./search-form";

export const dynamic = "force-dynamic";

type Field = { id: string; name: Record<string, string> };
type Article = { id: string; is_featured: boolean; version: { title: string; summary: string; published_at: string } };

export default async function Home({ params }: { params: Promise<{ locale: string }> }) {
  const { locale } = await params;
  if (!isLocale(locale)) notFound();
  const t = text[locale];

  const select = "select=id,is_featured,version:article_versions!published_version_id(title,summary,published_at)";
  const [fields, articles] = await Promise.all([
    query<Field>("fields?select=id,name&order=sort_order"),
    query<Article>(`articles?${select}&language=eq.${locale}&published_version_id=not.is.null&order=created_at.desc&limit=50`),
  ]);

  const latest = [...(articles ?? [])]
    .sort((a, b) => b.version.published_at.localeCompare(a.version.published_at));
  const sections = [
    { title: t.featured, items: latest.filter((a) => a.is_featured).slice(0, 4) },
    { title: t.latest, items: latest.slice(0, 6) },
  ];

  return (
    <div className="space-y-8">
      <section className="space-y-4">
        <h1 className="text-3xl font-bold text-ink">Knowledge Without Boundaries.</h1>
        <SearchForm locale={locale} />
      </section>
      {(!fields || !articles) && <p role="alert" className="rounded-xl bg-amber-100 p-4">{t.error}</p>}
      {fields && (
        <section className="space-y-3">
          <h2 className="text-xl font-semibold">{t.categories}</h2>
          {fields.length === 0 && <p className="text-slate-500">{t.noCategories}</p>}
          <ul className="grid grid-cols-2 gap-3">
            {fields.map((f) => (
              <li key={f.id} className="rounded-xl border border-slate-200 bg-white p-4 font-semibold">
                {f.name[locale] ?? Object.values(f.name)[0]}
              </li>
            ))}
          </ul>
        </section>
      )}
      {articles && sections.map((s) => (
        <section key={s.title} className="space-y-3">
          <h2 className="text-xl font-semibold">{s.title}</h2>
          {s.items.length === 0 && <p className="text-slate-500">{t.noArticles}</p>}
          <ul className="space-y-3">
            {s.items.map((a) => (
              <li key={a.id} className="rounded-xl border border-slate-200 bg-white p-4">
                <h3 className="font-semibold">{a.version.title}</h3>
                <p className="text-slate-600">{a.version.summary}</p>
              </li>
            ))}
          </ul>
        </section>
      ))}
    </div>
  );
}
