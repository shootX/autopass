/**
 * The customer and manager web panels were removed on 2026-11-01. Customers and managers use the
 * mobile app. This build keeps only the pages the app and the stores still link to.
 */
export type ShellRoute = "privacy" | "home" | "invite" | "leave";

export function shellRoute(pathname: string): ShellRoute {
  const path = pathname.replace(/\/+$/, "") || "/";
  if (path === "/privacy") return "privacy";
  if (path === "/") return "home";
  if (inviteToken(path) !== null) return "invite";
  return "leave";
}

export type PrivacyLang = "ka" | "en" | "ru";

/** ?lang= wins, then the language the old web panel saved, then Georgian. */
export function privacyLang(search: string, stored: string | null): PrivacyLang {
  const asked = new URLSearchParams(search).get("lang");
  for (const value of [asked, stored]) {
    if (value === "ka" || value === "en" || value === "ru") return value;
    if (value === "ge") return "ka";
  }
  return "ka";
}

/** The token of a company invite link /i/<token>, or null. The page never spends it; only the app does. */
export function inviteToken(pathname: string): string | null {
  const match = /^\/i\/([A-Za-z0-9_-]{16,64})\/?$/.exec(pathname);
  return match ? match[1] : null;
}
