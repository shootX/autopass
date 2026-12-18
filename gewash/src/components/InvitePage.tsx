import { useEffect, useState } from "react";

type Links = { ios: string | null; android: string | null };

function platform(): "ios" | "android" | "other" {
  const ua = navigator.userAgent;
  if (/iphone|ipad|ipod/i.test(ua)) return "ios";
  if (/android/i.test(ua)) return "android";
  return "other";
}

/**
 * autopass.ge/i/<token>: the one-time sign-in link from a company invite SMS. With the app installed the phone
 * opens the app straight away and this page is never seen. Here the driver opens the app by its own address,
 * or installs it. The page never sends the token to the server: only the app spends it.
 */
export default function InvitePage({ token }: { token: string }) {
  const [links, setLinks] = useState<Links>({ ios: null, android: "/autopass.apk" });
  const os = platform();
  const appUrl = `autopass://login?t=${encodeURIComponent(token)}`;

  useEffect(() => {
    const robots = document.createElement("meta");
    robots.name = "robots";
    robots.content = "noindex, nofollow";
    const referrer = document.createElement("meta");
    referrer.name = "referrer";
    referrer.content = "no-referrer";
    document.head.append(robots, referrer);
    fetch("/api/app-links")
      .then((r) => (r.ok ? r.json() : null))
      .then((data: Links | null) => data && setLinks(data))
      .catch(() => undefined);
    return () => {
      robots.remove();
      referrer.remove();
    };
  }, []);

  const button: React.CSSProperties = {
    display: "block", padding: "16px 20px", borderRadius: 14, textAlign: "center", fontWeight: 600,
    textDecoration: "none", fontSize: 17, marginTop: 12,
  };

  return (
    <main style={{ maxWidth: 420, margin: "0 auto", padding: "48px 24px", fontFamily: "FiraGO, system-ui, sans-serif", color: "#0E1B2C" }}>
      <h1 style={{ fontSize: 28, margin: "0 0 12px" }}>Autopass</h1>
      <p style={{ fontSize: 17, lineHeight: 1.5, margin: "0 0 24px" }}>
        კომპანიამ დაგამატათ თავის ავტოპარკში. გახსენით Autopass აპი, რომ შეხვიდეთ.
      </p>
      <a href={appUrl} style={{ ...button, background: "#14482F", color: "#fff" }}>აპში გახსნა</a>
      {os !== "android" && links.ios && (
        <a href={links.ios} style={{ ...button, background: "#EEF2F0", color: "#14482F" }}>App Store-დან ჩამოტვირთვა</a>
      )}
      {os !== "ios" && links.android && (
        <a href={links.android} style={{ ...button, background: "#EEF2F0", color: "#14482F" }}>Android აპის ჩამოტვირთვა</a>
      )}
      <p style={{ fontSize: 14, lineHeight: 1.5, color: "#5B6573", marginTop: 28 }}>
        აპის დაყენების შემდეგ შედით ამ ნომრით: აპი SMS-ით გამოგიგზავნით ერთჯერად კოდს. ლინკი ერთჯერადია და 72 საათი მოქმედებს.
      </p>
    </main>
  );
}
