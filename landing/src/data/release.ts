import "server-only";
import fs from "node:fs";
import path from "node:path";
import release from "./release.json";

// release.json is written by scripts/package_release.sh from the real exported builds
// (file name, byte size, SHA-256). A download is only offered if its artifact is reachable:
// local paths must exist in public/ at build time; absolute URLs (e.g. GitHub Releases) are trusted
// to the release process and checked by scripts/check_links.mjs after deployment.

export type Platform = "windows" | "macos";

export type Download = {
  platform: Platform;
  label: string;
  file: string;
  url: string;
  bytes: number;
  sha256: string;
  arch: string;
  minOs: string;
  available: boolean;
};

type ReleaseFile = typeof release;

function isAvailable(url: string): boolean {
  if (/^https?:\/\//.test(url)) return true;
  return fs.existsSync(path.join(process.cwd(), "public", url));
}

export function getRelease(): { version: string; builtAt: string; engine: string; downloads: Download[] } {
  const r: ReleaseFile = release;
  const entry = (platform: Platform, label: string): Download => {
    const d = r[platform];
    return { platform, label, ...d, available: isAvailable(d.url) };
  };
  return {
    version: r.version,
    builtAt: r.builtAt,
    engine: r.engine,
    downloads: [entry("windows", "Windows"), entry("macos", "macOS")],
  };
}

export function formatBytes(n: number): string {
  return `${(n / (1024 * 1024)).toFixed(1)} MB`;
}
