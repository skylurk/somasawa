import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "SomaSawa",
  description: "Lesson planning, attendance and student progress for Sawa Africa educators.",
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
