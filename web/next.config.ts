import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // The browser version of the phone app is a static build copied into
  // public/app by `npm run sync-app`. This serves it at /app.
  async rewrites() {
    return [{ source: "/app", destination: "/app/index.html" }];
  },
  // The browser app's files keep the same names from one build to the next,
  // so they cannot be cached forever. Instead a browser reuses its copy at
  // once and checks for a newer one in the background; a new release shows
  // on the visit after it is published.
  async headers() {
    const reuse = (seconds: number) => [
      {
        key: "Cache-Control",
        value: `public, max-age=${seconds}, stale-while-revalidate=2592000`,
      },
    ];
    return [
      { source: "/app/canvaskit/:path*", headers: reuse(604800) },
      { source: "/app/assets/:path*", headers: reuse(86400) },
      { source: "/app/icons/:path*", headers: reuse(86400) },
      { source: "/app/main.dart.js", headers: reuse(300) },
      { source: "/app/flutter_bootstrap.js", headers: reuse(300) },
      { source: "/logo.png", headers: reuse(86400) },
    ];
  },
  // firebase-admin is used as-is on the server rather than bundled.
  serverExternalPackages: ["firebase-admin"],
};

export default nextConfig;
