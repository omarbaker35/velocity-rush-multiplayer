import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";
import "./globals.css";

// The game's own typefaces (SIL Open Font License, texts in ./fonts).
const russo = localFont({ src: "./fonts/RussoOne-Regular.ttf", variable: "--font-russo", display: "swap" });
const exo = localFont({ src: "./fonts/Exo2.ttf", variable: "--font-exo", display: "swap" });

export const metadata: Metadata = {
  metadataBase: new URL(process.env.NEXT_PUBLIC_SITE_URL ?? "http://localhost:3000"),
  title: "Velocity Rush — Race Beyond Limits",
  description:
    "Velocity Rush is a high-speed 2D platform racer for Windows and macOS with independent-window LAN multiplayer and an AI racing assistant.",
  openGraph: {
    title: "Velocity Rush",
    description: "Race Beyond Limits. Play Beyond Boundaries.",
    images: ["/media/poster.jpg"],
  },
};

export const viewport: Viewport = {
  themeColor: "#070a12",
};

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="en" className={`${russo.variable} ${exo.variable} antialiased`}>
      <body className="min-h-screen font-sans">{children}</body>
    </html>
  );
}
