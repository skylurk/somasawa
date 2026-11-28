import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // The browser version of the phone app is a static build copied into
  // public/app by `npm run sync-app`. This serves it at /app.
  async rewrites() {
    return [{ source: "/app", destination: "/app/index.html" }];
  },
  // firebase-admin is used as-is on the server rather than bundled.
  serverExternalPackages: ["firebase-admin"],
};

export default nextConfig;
