export const locales = ["th", "en"] as const;
export type Locale = (typeof locales)[number];
export const isLocale = (v: string): v is Locale => (locales as readonly string[]).includes(v);

export const text = {
  th: {
    search: "อยากรู้เรื่องอะไร", button: "ค้นหา", categories: "หมวดหมู่ความรู้",
    featured: "บทความแนะนำ", latest: "บทความล่าสุด", results: "ผลการค้นหา",
    noCategories: "ยังไม่มีหมวดหมู่", noArticles: "ยังไม่มีบทความที่เผยแพร่",
    noResults: "ไม่พบบทความ", error: "โหลดข้อมูลไม่ได้ กรุณาลองใหม่", other: "English",
  },
  en: {
    search: "What do you want to learn?", button: "Search", categories: "Categories",
    featured: "Featured", latest: "Latest articles", results: "Search results",
    noCategories: "No categories yet", noArticles: "No published articles yet",
    noResults: "No articles found", error: "Could not load data. Please try again.", other: "ไทย",
  },
} satisfies Record<Locale, Record<string, string>>;
