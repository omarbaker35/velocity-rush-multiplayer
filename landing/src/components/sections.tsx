import Image from "next/image";
import { formatBytes, type Download } from "@/data/release";
import { CHALLENGES, COURSE, FEATURES, GITHUB_URL, TEAM } from "@/data/site";
import { Reveal } from "./reveal";
import { Badge, RingMark, Section } from "./ui";

// ------------------------------------------------------------------ download

const INSTALL: Record<Download["platform"], string[]> = {
  windows: [
    "Unzip the download and run VelocityRush.exe.",
    "The build is not code-signed: if SmartScreen appears, choose More info → Run anyway.",
    "For LAN play, allow Velocity Rush through Windows Firewall when asked (private networks).",
  ],
  macos: [
    "Unzip and drag Velocity Rush.app to Applications.",
    "The app is ad-hoc signed, not notarized: the first time, right-click the app → Open → Open (or System Settings → Privacy & Security → Open Anyway).",
    "For LAN play, click Allow when macOS asks about incoming network connections.",
  ],
};

function PlatformIcon({ platform }: { platform: Download["platform"] }) {
  return platform === "windows" ? (
    <svg viewBox="0 0 24 24" className="h-8 w-8" fill="currentColor" aria-hidden="true">
      <path d="M3 5.5l7.5-1v7H3zm0 13l7.5 1v-7H3zm8.5 1.2L21 21v-8.5h-9.5zm0-15.4v7.2H21V3z" />
    </svg>
  ) : (
    <svg viewBox="0 0 24 24" className="h-8 w-8" fill="currentColor" aria-hidden="true">
      <path d="M16.4 12.6c0-2.6 2.1-3.8 2.2-3.9-1.2-1.8-3.1-2-3.7-2-1.6-.2-3.1.9-3.9.9-.8 0-2-.9-3.4-.9-1.7 0-3.3 1-4.2 2.6-1.8 3.1-.5 7.7 1.3 10.2.9 1.2 1.9 2.6 3.2 2.6 1.3-.1 1.8-.8 3.3-.8 1.6 0 2 .8 3.4.8 1.4 0 2.3-1.3 3.1-2.5 1-1.4 1.4-2.8 1.4-2.9-.1 0-2.7-1-2.7-4.1zM13.9 5c.7-.9 1.2-2 1-3.2-1 0-2.2.7-2.9 1.5-.6.7-1.2 1.9-1.1 3.1 1.1.1 2.3-.6 3-1.4z" />
    </svg>
  );
}

export function DownloadSection({ version, builtAt, engine, downloads }: { version: string; builtAt: string; engine: string; downloads: Download[] }) {
  return (
    <Section
      id="download"
      eyebrow="Download"
      title="Get Velocity Rush"
      intro={
        <>
          Version {version} · built {builtAt.slice(0, 10)} with {engine}. Free, about 80–135 MB, no account needed for solo and LAN play.
        </>
      }
    >
      <div className="grid gap-6 md:grid-cols-2">
        {downloads.map((d, i) => (
          <Reveal key={d.platform} delay={i * 0.08}>
            <div className="pixel-frame flex h-full flex-col bg-navy p-7">
              <div className="flex items-center gap-4 text-white">
                <PlatformIcon platform={d.platform} />
                <div>
                  <h3 className="font-display text-2xl">{d.label}</h3>
                  <p className="text-sm text-dim">
                    {d.arch} · {d.minOs}
                  </p>
                </div>
              </div>
              {d.available ? (
                <a
                  href={d.url}
                  download
                  className="mt-6 block bg-gold px-6 py-4 text-center font-display text-navy-deep transition hover:brightness-110"
                >
                  Download for {d.label} · {formatBytes(d.bytes)}
                </a>
              ) : (
                <p className="mt-6 border border-umbra/60 px-6 py-4 text-center font-display text-umbra" role="status">
                  {d.label} build not published yet
                </p>
              )}
              <dl className="mt-4 grid grid-cols-[auto_1fr] gap-x-3 gap-y-1 text-xs text-dim">
                <dt>File</dt>
                <dd className="break-all text-white/80">{d.file}</dd>
                <dt>SHA-256</dt>
                <dd className="break-all font-mono text-[11px] text-white/60">{d.sha256}</dd>
              </dl>
              <ol className="mt-5 list-decimal space-y-1.5 pl-5 text-sm text-dim">
                {INSTALL[d.platform].map((step) => (
                  <li key={step}>{step}</li>
                ))}
              </ol>
            </div>
          </Reveal>
        ))}
      </div>
      <Reveal>
        <div className="mt-8 border border-cyan/30 bg-cyan/5 p-5 text-sm text-dim">
          <p className="font-display text-cyan">Two-window multiplayer in 30 seconds</p>
          <p className="mt-2">
            Start the game → <b className="text-white">Multiplayer</b> → <b className="text-white">Host Game</b>. Press{" "}
            <b className="text-white">Open 2nd game window</b> for a local match, or on another computer on the same network
            choose <b className="text-white">Join Game</b> and enter the address and 4-letter room code shown on the host&apos;s screen.
            On macOS you can also start a second copy with <code className="text-white">open -n &quot;/Applications/Velocity Rush.app&quot;</code>.
          </p>
        </div>
      </Reveal>
      <Reveal>
        <div className="mt-6 border border-gold/30 bg-gold/5 p-5 text-sm text-dim">
          <p className="font-display text-gold">Talking NPC model (optional, 1.1 GB)</p>
          <p className="mt-2">
            Kai and Vex answer with a local AI model through NobodyWho. Download{" "}
            <a
              href="https://github.com/omarbaker35/velocity-rush-multiplayer/releases/download/v1.1.0/qwen2.5-1.5b-instruct-q4_k_m.gguf"
              className="text-white underline"
            >
              qwen2.5-1.5b-instruct-q4_k_m.gguf
            </a>{" "}
            (Qwen2.5-1.5B-Instruct, Apache-2.0) and put it in a <code className="text-white">models</code> folder next to the game
            (next to <code className="text-white">VelocityRush.exe</code>, or next to <code className="text-white">Velocity Rush.app</code> on macOS).
            Without it the NPCs still talk, using scripted answers. SHA-256:{" "}
            <span className="break-all font-mono text-[11px] text-white/60">6a1a2eb6d15622bf3c96857206351ba97e1af16c30d7a74ee38970e434e9407e</span>
          </p>
        </div>
      </Reveal>
    </Section>
  );
}

// ------------------------------------------------------------------ features

export function FeaturesSection() {
  return (
    <Section id="features" eyebrow="Features" title="Built for speed" intro="Every image below is a real capture from the game.">
      <div className="grid gap-6 sm:grid-cols-2 lg:grid-cols-3">
        {FEATURES.map((f, i) => (
          <Reveal key={f.title} delay={(i % 3) * 0.08}>
            <article className="pixel-frame group h-full overflow-hidden bg-navy transition hover:-translate-y-1">
              <div className="overflow-hidden">
                <Image src={f.image} alt={f.alt} width={1280} height={720} className="h-auto w-full transition duration-500 group-hover:scale-105" sizes="(min-width: 1024px) 33vw, (min-width: 640px) 50vw, 100vw" />
              </div>
              <div className="p-5">
                <h3 className="font-display text-lg text-gold">{f.title}</h3>
                <p className="mt-2 text-sm leading-relaxed text-dim">{f.body}</p>
              </div>
            </article>
          </Reveal>
        ))}
      </div>
    </Section>
  );
}

// ------------------------------------------------------------------ gameplay video

export function GameplaySection() {
  return (
    <Section
      id="gameplay"
      eyebrow="Gameplay"
      title="Two windows. One race."
      intro={
        <>
          Two separate copies of the exported macOS build running at once, recorded with Godot&apos;s Movie Maker: the left
          window hosts the room (Bolt), the right window joined it (Umbra). Each has its own camera and HUD. Both racers were
          steered by the game&apos;s built-in bot driver (<code className="font-mono text-white/80">--demo-bot</code>) so the run could be recorded hands-free. The
          physics, networking, levels and UI are the shipped game. 2 min 30 s, four races over Solar Shores and Neon Abyss.
        </>
      }
    >
      <Reveal>
        <div className="pixel-frame overflow-hidden bg-black">
          <video controls preload="metadata" playsInline poster="/media/poster.jpg" className="h-auto w-full" aria-label="Velocity Rush two-window LAN gameplay recording">
            <source src="/media/gameplay.mp4" type="video/mp4" />
            Your browser can&apos;t play this video. <a href="/media/gameplay.mp4">Download the MP4</a>.
          </video>
          <div className="grid grid-cols-2 border-t border-white/10 font-display text-xs tracking-widest uppercase">
            <p className="border-r border-white/10 px-4 py-2 text-gold">Window 1 · Host · Bolt</p>
            <p className="px-4 py-2 text-cyan">Window 2 · Joined · Umbra</p>
          </div>
        </div>
      </Reveal>
      <div className="mt-8 grid gap-6 sm:grid-cols-2">
        {[
          ["/media/window1.png", "Window 1 (host) at the same moment: its own camera follows Bolt"],
          ["/media/window2.png", "Window 2 (joined) at the same moment: its own camera follows Umbra"],
        ].map(([src, caption]) => (
          <Reveal key={src}>
            <figure className="pixel-frame overflow-hidden bg-navy">
              <Image src={src} alt={caption} width={960} height={540} className="h-auto w-full" sizes="(min-width: 640px) 50vw, 100vw" />
              <figcaption className="p-3 text-sm text-dim">{caption}</figcaption>
            </figure>
          </Reveal>
        ))}
      </div>
    </Section>
  );
}

// ------------------------------------------------------------------ AI

export function AiSection() {
  const steps = [
    ["In the game", "Main Menu → AI Assistant opens ORBIT. Type a question or tap a suggestion. The demo build answers immediately with no account and no email."],
    ["Game knowledge", "ORBIT uses the real Velocity Rush data: Charge Roll, Bolt vs Umbra, Solar Shores secrets, Neon Abyss lasers and scoring."],
    ["Optional live coach", "When the game backend is online with Claude credentials, the same chat can stream a live model answer. The API key stays on the server."],
    ["Back to you", "The reply appears in the chat. If the live coach is unavailable, the in-game demo coach still answers so the feature works for a class demo."],
  ];
  return (
    <Section
      id="ai"
      eyebrow="AI Integration"
      title="ORBIT, your racing assistant"
      intro="ORBIT explains mechanics, suggests routes for the stage you're on and answers questions about scoring, characters and multiplayer, inside the game."
    >
      <div className="grid items-start gap-10 lg:grid-cols-2">
        <Reveal>
          <ol className="space-y-5">
            {steps.map(([title, body], i) => (
              <li key={title} className="flex gap-4">
                <span className="pixel-frame flex h-10 w-10 shrink-0 items-center justify-center bg-navy font-display text-gold">{i + 1}</span>
                <div>
                  <h3 className="font-display text-white">{title}</h3>
                  <p className="mt-1 text-sm leading-relaxed text-dim">{body}</p>
                </div>
              </li>
            ))}
          </ol>
          <p className="mt-6 text-sm text-dim">
            <b className="text-white">Why AI?</b> A fast racer has many hidden techniques (Charge Roll, Rift Dash angles, secret
            walls). ORBIT teaches them in context, so new players learn without leaving the game.
          </p>
        </Reveal>
        <Reveal delay={0.1}>
          <figure className="pixel-frame overflow-hidden bg-navy">
            <video controls preload="metadata" playsInline poster="/media/ai-assistant.jpg" className="h-auto w-full" aria-label="ORBIT AI answering questions inside Velocity Rush">
              <source src="/media/ai-demo.mp4" type="video/mp4" />
              Your browser can&apos;t play this video. <a href="/media/ai-demo.mp4">Download the MP4</a>.
            </video>
            <figcaption className="p-4 text-sm text-dim">
              <Badge tone="gold">AI Demo</Badge> <span className="ml-2">Real in-game recording: ORBIT answers Charge Roll, character choice, Solar Shores secrets, and an Arabic scoring question. No account or email required.</span>
            </figcaption>
          </figure>
        </Reveal>
      </div>
      <Reveal>
        <div className="mt-14">
          <h3 className="font-display text-xl text-white">Talking NPCs, powered by NobodyWho</h3>
          <p className="mt-2 max-w-3xl text-sm leading-relaxed text-dim">
            Each level has a robot NPC: <b className="text-white">Kai</b> on Solar Shores and <b className="text-white">Vex</b> in Neon Abyss. Walk up and press
            E to chat. Replies are generated on your own computer by a small local language model (Qwen2.5-1.5B) running through the
            NobodyWho Godot extension. No cloud, no account. If the model file is not installed, the NPC falls back to scripted answers
            and says so. The NPC is local scenery, so it never touches the authoritative multiplayer simulation. The recording
            below is silent: it shows both levels, the NPC chats, the two-window LAN race and the UI screens. Multiplayer racers there are bot-driven.
          </p>
          <figure className="pixel-frame mt-6 overflow-hidden bg-black">
            <video controls preload="metadata" playsInline poster="/media/npc-poster.jpg" className="h-auto w-full" aria-label="Velocity Rush talking NPC with NobodyWho and LAN multiplayer demo">
              <source src="/media/npc-demo.mp4" type="video/mp4" />
              Your browser can&apos;t play this video. <a href="/media/npc-demo.mp4">Download the MP4</a>.
            </video>
            <figcaption className="p-4 text-sm text-dim">
              <Badge tone="gold">Demo</Badge> <span className="ml-2">2 min 43 s: Solar Shores + Neon Abyss NPC conversations, LAN multiplayer, UI tour.</span>
            </figcaption>
          </figure>
        </div>
      </Reveal>
    </Section>
  );
}

// ------------------------------------------------------------------ team

export function TeamSection() {
  return (
    <Section id="team" eyebrow="Team" title="The crew">
      <div className="grid gap-6 sm:grid-cols-2 lg:grid-cols-4">
        {TEAM.map((m, i) => (
          <Reveal key={`${m.name}-${i}`} delay={i * 0.06}>
            <article className="pixel-frame h-full bg-navy p-6">
              <div className="flex items-center gap-4">
                {m.photo ? (
                  <Image src={m.photo} alt={`Photo of ${m.name}`} width={72} height={72} className="h-18 w-18 object-cover" />
                ) : (
                  <div
                    className="flex h-18 w-18 shrink-0 items-center justify-center border border-gold/50 bg-navy-deep font-display text-2xl text-gold"
                    aria-hidden="true"
                  >
                    {m.name
                      .split(" ")
                      .map((w) => w[0])
                      .slice(0, 2)
                      .join("")}
                  </div>
                )}
                <div>
                  <h3 className="font-display text-lg text-white">{m.name}</h3>
                  <p className="text-sm text-cyan">{m.role}</p>
                </div>
              </div>
              <p className="mt-4 text-sm text-dim">{m.contribution}</p>
              <div className="mt-4 flex items-center gap-3">
                {m.isPlaceholder && <Badge tone="red">Placeholder — add real member</Badge>}
                {m.contact && (
                  <a href={m.contact} className="text-sm text-gold hover:underline">
                    Contact
                  </a>
                )}
              </div>
            </article>
          </Reveal>
        ))}
      </div>
    </Section>
  );
}

// ------------------------------------------------------------------ challenges

export function ChallengesSection() {
  return (
    <Section id="challenges" eyebrow="Development" title="Challenges we solved" intro="Real problems from building and testing this version — each one is covered by a test or a recorded run.">
      <div className="grid gap-6 lg:grid-cols-2">
        {CHALLENGES.map((c, i) => (
          <Reveal key={c.title} delay={(i % 2) * 0.08}>
            <article className="pixel-frame h-full bg-navy p-6">
              <h3 className="font-display text-xl text-gold">{c.title}</h3>
              <dl className="mt-4 space-y-3 text-sm leading-relaxed">
                <div>
                  <dt className="font-display text-xs tracking-widest text-umbra uppercase">Problem</dt>
                  <dd className="mt-1 text-dim">{c.problem}</dd>
                </div>
                <div>
                  <dt className="font-display text-xs tracking-widest text-cyan uppercase">Technical challenge</dt>
                  <dd className="mt-1 text-dim">{c.challenge}</dd>
                </div>
                <div>
                  <dt className="font-display text-xs tracking-widest text-gold uppercase">Solution</dt>
                  <dd className="mt-1 text-white/85">{c.solution}</dd>
                </div>
              </dl>
            </article>
          </Reveal>
        ))}
      </div>
    </Section>
  );
}

// ------------------------------------------------------------------ footer

export function Footer({ downloads }: { downloads: Download[] }) {
  const contacts = TEAM.filter((m) => m.contact && !m.isPlaceholder);
  return (
    <footer className="border-t border-white/10 bg-navy">
      <div className={`mx-auto grid max-w-6xl gap-10 px-5 py-14 sm:grid-cols-2 ${contacts.length > 0 ? "lg:grid-cols-4" : "lg:grid-cols-3"}`}>
        <div>
          <p className="flex items-center gap-2 font-display text-lg">
            <RingMark className="h-6 w-6" /> <span className="text-gold">VELOCITY</span> RUSH
          </p>
          <p className="mt-3 text-sm text-dim">Race Beyond Limits. Play Beyond Boundaries.</p>
        </div>
        <div>
          <h3 className="font-display text-sm tracking-widest text-cyan uppercase">Downloads</h3>
          <ul className="mt-3 space-y-2 text-sm">
            {downloads.map((d) => (
              <li key={d.platform}>
                {d.available ? (
                  <a href={d.url} download className="text-white hover:text-gold">
                    {d.label} ({formatBytes(d.bytes)})
                  </a>
                ) : (
                  <span className="text-dim">{d.label} — not published yet</span>
                )}
              </li>
            ))}
            <li>
              {GITHUB_URL ? (
                <a href={GITHUB_URL} className="text-white hover:text-gold" rel="noopener">
                  GitHub repository
                </a>
              ) : (
                <span className="text-dim">GitHub repository — link to be added</span>
              )}
            </li>
          </ul>
        </div>
        {contacts.length > 0 && (
        <div>
          <h3 className="font-display text-sm tracking-widest text-cyan uppercase">Team contacts</h3>
          <ul className="mt-3 space-y-2 text-sm">
            {contacts.length > 0 ? (
              contacts.map((m) => (
                <li key={m.name}>
                  <a href={m.contact} className="text-white hover:text-gold">
                    {m.name}
                  </a>
                </li>
              ))
            ) : (
              <li className="text-dim">Contacts to be added</li>
            )}
          </ul>
        </div>
        )}
        <div>
          <h3 className="font-display text-sm tracking-widest text-cyan uppercase">Course</h3>
          <p className="mt-3 text-sm text-white">
            {COURSE.name || <span className="text-dim">Course name — to be added</span>}
            {COURSE.name && COURSE.term ? ` · ${COURSE.term}` : ""}
          </p>
          <p className="mt-1 text-sm text-white">{COURSE.university || <span className="text-dim">University — to be added</span>}</p>
          {COURSE.instructor && <p className="mt-1 text-sm text-dim">Instructor: {COURSE.instructor}</p>}
        </div>
      </div>
      <p className="border-t border-white/5 px-5 py-5 text-center text-xs text-dim">
        Velocity Rush is an original game: characters, levels, art and audio were made for this project. Fonts: Russo One &amp; Exo 2 (SIL OFL). Built with Godot 4.8.
      </p>
    </footer>
  );
}
