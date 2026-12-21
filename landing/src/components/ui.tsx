import type { ReactNode } from "react";

/** Gold ring emblem — the game's core motif. */
export function RingMark({ className = "h-8 w-8" }: { className?: string }) {
  return (
    <svg viewBox="0 0 32 32" className={className} aria-hidden="true">
      <circle cx="16" cy="16" r="11" fill="none" stroke="#b8860b" strokeWidth="6" />
      <circle cx="16" cy="16" r="11" fill="none" stroke="#ffd700" strokeWidth="4" />
      <path d="M9 11a9 9 0 0 1 7-4" fill="none" stroke="#fff6b0" strokeWidth="2" strokeLinecap="round" />
    </svg>
  );
}

export function Section({ id, eyebrow, title, intro, children }: { id: string; eyebrow: string; title: string; intro?: ReactNode; children: ReactNode }) {
  return (
    <section id={id} className="relative mx-auto max-w-6xl px-5 py-20 sm:py-28">
      <p className="font-display text-sm tracking-[0.3em] text-cyan uppercase">{eyebrow}</p>
      <h2 className="mt-3 font-display text-3xl sm:text-5xl text-white">{title}</h2>
      {intro && <div className="mt-4 max-w-3xl text-lg text-dim">{intro}</div>}
      <div className="mt-12">{children}</div>
    </section>
  );
}

export function Badge({ children, tone = "cyan" }: { children: ReactNode; tone?: "cyan" | "gold" | "red" | "dim" }) {
  const tones = {
    cyan: "border-cyan/50 text-cyan",
    gold: "border-gold/60 text-gold",
    red: "border-umbra/60 text-umbra",
    dim: "border-dim/50 text-dim",
  } as const;
  return <span className={`inline-block border px-2 py-0.5 font-display text-[11px] tracking-widest uppercase ${tones[tone]}`}>{children}</span>;
}
