import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "SomaSawa admin",
  description: "Manage SomaSawa schools, educators and access.",
};

export default function RootLayout({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
