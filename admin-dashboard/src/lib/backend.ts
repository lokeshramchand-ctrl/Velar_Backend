import "server-only";

function requiredEnv(name: string): string {
  const value = process.env[name];
  if (!value) throw new Error(`Missing required environment variable: ${name}. See admin-dashboard/.env.example.`);
  return value;
}
export class BackendError extends Error {
  constructor(
    public status: number,
    public body: unknown
  ) {
    super(`Backend request failed with status ${status}`);
    this.name = "BackendError";
  }
  get detail(): string | undefined {
    if (this.body && typeof this.body === "object" && "detail" in this.body) {
      const detail = (this.body as { detail: unknown }).detail;
      return typeof detail === "string" ? detail : undefined;
    }
    return undefined;
  }
}
async function rawFetch(path: string, init: RequestInit = {}): Promise<Response> {
  const backendUrl = requiredEnv("BACKEND_URL");
  const headers = new Headers(init.headers);
  headers.set("X-Velar-API-Key", requiredEnv("VELAR_API_KEY"));
  if (init.body && typeof init.body === "string" && !headers.has("Content-Type")) {
    headers.set("Content-Type", "application/json");
  }
  return fetch(`${backendUrl}${path}`, { ...init, headers, cache: "no-store" });
}
export async function publicBackendFetch(path: string, init?: RequestInit): Promise<Response> {
  return rawFetch(path, init);
}
export async function adminBackendFetch(accessToken: string, path: string, init: RequestInit = {}): Promise<Response> {
  const headers = new Headers(init.headers);
  headers.set("Authorization", `Bearer ${accessToken}`);
  headers.set("X-Velar-Admin-Key", requiredEnv("VELAR_ADMIN_KEY"));
  const res = await rawFetch(path, { ...init, headers });
  if (!res.ok) {
    let body: unknown = null;
    try {
      body = await res.json();
    } catch {

    }
    throw new BackendError(res.status, body);
  }
  return res;
}
export async function adminBackendJson<T>(accessToken: string, path: string, init?: RequestInit): Promise<T> {
  const res = await adminBackendFetch(accessToken, path, init);
  if (res.status === 204) return undefined as T;
  return (await res.json()) as T;
}
