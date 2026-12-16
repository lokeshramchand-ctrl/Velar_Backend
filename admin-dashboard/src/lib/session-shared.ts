import { sealData, unsealData, type SessionOptions } from "iron-session";

export interface SessionData {
  accessToken?: string;
  refreshToken?: string;
  accessTokenExpiresAt?: number;
  user?: { id: string; email: string };
}
export const SESSION_COOKIE_NAME = "velar_admin_session";
function sessionPassword(): string {
  const password = process.env.SESSION_SECRET;
  if (!password || password.length < 32) {
    throw new Error(
      "SESSION_SECRET must be set to a random string of at least 32 characters " +
        "(generate one with: openssl rand -hex 32). See admin-dashboard/.env.example."
    );
  }
  return password;
}
export function getSessionOptions(): SessionOptions {
  return {
    cookieName: SESSION_COOKIE_NAME,
    password: sessionPassword(),
    cookieOptions: {
      httpOnly: true,
      secure: process.env.NODE_ENV === "production",
      sameSite: "lax",
      path: "/",
    },
  };
}
export async function sealSession(data: SessionData): Promise<string> {
  return sealData(data, { password: sessionPassword() });
}

export async function unsealSession(value: string): Promise<SessionData> {
  try {
    return await unsealData<SessionData>(value, { password: sessionPassword() });
  } catch {
    return {};
  }
}