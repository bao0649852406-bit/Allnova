const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
const key = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;

/** อ่านข้อมูลสาธารณะผ่าน REST API (สิทธิ์ถูกบังคับด้วย RLS) คืน null เมื่อโหลดไม่ได้ */
export async function query<T>(path: string, body?: unknown): Promise<T[] | null> {
  if (!url || !key) return null;
  try {
    const res = await fetch(`${url}/rest/v1/${path}`, {
      method: body ? "POST" : "GET",
      headers: { apikey: key, "Content-Type": "application/json" },
      body: body ? JSON.stringify(body) : undefined,
      cache: "no-store",
    });
    return res.ok ? ((await res.json()) as T[]) : null;
  } catch {
    return null;
  }
}
