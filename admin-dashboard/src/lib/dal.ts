import "server-only";

import { cache } from "react";
import { redirect } from "next/navigation";

import { getSession } from "./session";

export const requireAdminSession = cache(async () => {
  const session = await getSession();
  if (!session.accessToken || !session.refreshToken || !session.user) {
    redirect("/login");
  }
  return {
    accessToken: session.accessToken,
    refreshToken: session.refreshToken,
    user: session.user,
  };
});