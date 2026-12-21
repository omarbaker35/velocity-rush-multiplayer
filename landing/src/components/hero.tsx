"use client";

import Image from "next/image";
import { motion, useReducedMotion } from "motion/react";
import { RingMark } from "./ui";

export function Hero({ version }: { version: string }) {
  const reduce = useReducedMotion();
  const rise = (delay: number) => ({
    initial: reduce ? false : { opacity: 0, y: 24 },
    animate: { opacity: 1, y: 0 },
    transition: { duration: 0.6, delay, ease: "easeOut" as const },
  });
  return (
    <section id="top" className="pixel-grid relative overflow-hidden pt-28 pb-20 sm:pt-36">
      <div className="pointer-events-none absolute -top-40 left-1/2 h-[520px] w-[900px] -translate-x-1/2 rounded-full bg-bolt/20 blur-[120px]" />
      <div className="pointer-events-none absolute top-40 -right-40 h-[400px] w-[500px] rounded-full bg-umbra/15 blur-[120px]" />
      <div className="relative mx-auto grid max-w-6xl items-center gap-12 px-5 lg:grid-cols-[1fr_1.1fr]">
        <div>
          <motion.div {...rise(0)} className="flex items-center gap-3">
            <motion.span animate={reduce ? undefined : { rotate: 360 }} transition={{ repeat: Infinity, duration: 6, ease: "linear" }}>
              <RingMark className="h-12 w-12" />
            </motion.span>
            <span className="font-display text-xs tracking-[0.35em] text-cyan uppercase">v{version} · Windows · macOS</span>
          </motion.div>
          <motion.h1 {...rise(0.1)} className="mt-6 font-display text-5xl leading-none sm:text-7xl">
            <span className="gold-text block">VELOCITY</span>
            <span className="block text-white" style={{ textShadow: "3px 3px 0 #000" }}>
              RUSH
            </span>
          </motion.h1>
          <motion.p {...rise(0.2)} className="neon-text mt-6 font-display text-xl text-cyan sm:text-2xl">
            Race Beyond Limits. Play Beyond Boundaries.
          </motion.p>
          <motion.p {...rise(0.3)} className="mt-5 max-w-xl text-lg text-dim">
            A high-speed 2D platform racer. Pick Bolt or Umbra, build momentum through loops of rings, and race your
            friends — each of you in your own game window, on one computer or across your local network.
          </motion.p>
          <motion.div {...rise(0.4)} className="mt-9 flex flex-wrap gap-4">
            <a href="#download" className="pixel-frame bg-gold px-7 py-4 font-display text-navy-deep transition hover:-translate-y-0.5 hover:brightness-110">
              Download the game
            </a>
            <a href="#gameplay" className="pixel-frame border border-cyan/60 px-7 py-4 font-display text-cyan transition hover:-translate-y-0.5 hover:bg-cyan/10">
              Watch gameplay
            </a>
          </motion.div>
        </div>
        <motion.div
          initial={reduce ? false : { opacity: 0, scale: 0.94, rotate: -1 }}
          animate={{ opacity: 1, scale: 1, rotate: 0 }}
          transition={{ duration: 0.8, delay: 0.2, ease: "easeOut" }}
          className="relative"
        >
          <div className="pixel-frame scanlines relative overflow-hidden">
            <Image src="/media/menu.jpg" alt="Velocity Rush main menu with racers Bolt and Umbra" width={1280} height={720} priority className="h-auto w-full" />
          </div>
          <div className="pixel-frame absolute -bottom-8 -left-6 hidden w-1/2 overflow-hidden sm:block">
            <Image src="/media/race-shores.jpg" alt="Racing through Solar Shores" width={1280} height={720} className="h-auto w-full" />
          </div>
          <p className="mt-12 text-right text-xs text-dim sm:mt-4">Real in-game captures — no mock-ups.</p>
        </motion.div>
      </div>
    </section>
  );
}
