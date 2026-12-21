"use client";

import { useState } from "react";
import { RingMark } from "./ui";

const LINKS = [
  ["Download", "#download"],
  ["Features", "#features"],
  ["Gameplay", "#gameplay"],
  ["AI", "#ai"],
  ["Team", "#team"],
  ["Challenges", "#challenges"],
] as const;

export function Nav() {
  const [open, setOpen] = useState(false);
  return (
    <header className="fixed inset-x-0 top-0 z-50 border-b border-white/5 bg-navy-deep/80 backdrop-blur">
      <nav className="mx-auto flex h-16 max-w-6xl items-center justify-between px-5" aria-label="Main">
        <a href="#top" className="flex items-center gap-2 font-display text-lg tracking-wide">
          <RingMark className="h-7 w-7" />
          <span className="text-gold">VELOCITY</span>
          <span className="text-white">RUSH</span>
        </a>
        <ul className="hidden items-center gap-7 md:flex">
          {LINKS.map(([label, href]) => (
            <li key={href}>
              <a href={href} className="text-sm text-dim transition-colors hover:text-cyan">
                {label}
              </a>
            </li>
          ))}
        </ul>
        <a href="#download" className="hidden bg-gold px-4 py-2 font-display text-sm text-navy-deep transition hover:brightness-110 md:inline-block">
          Play now
        </a>
        <button
          type="button"
          className="md:hidden p-2 text-white"
          aria-expanded={open}
          aria-controls="mobile-menu"
          aria-label={open ? "Close menu" : "Open menu"}
          onClick={() => setOpen((o) => !o)}
        >
          <svg viewBox="0 0 24 24" className="h-6 w-6" fill="none" stroke="currentColor" strokeWidth="2" aria-hidden="true">
            {open ? <path d="M6 6l12 12M18 6L6 18" /> : <path d="M4 7h16M4 12h16M4 17h16" />}
          </svg>
        </button>
      </nav>
      {open && (
        <ul id="mobile-menu" className="border-t border-white/5 bg-navy-deep px-5 py-3 md:hidden">
          {LINKS.map(([label, href]) => (
            <li key={href}>
              <a href={href} onClick={() => setOpen(false)} className="block py-3 font-display text-white">
                {label}
              </a>
            </li>
          ))}
        </ul>
      )}
    </header>
  );
}
