// Site content and configuration. Everything a maintainer should edit lives here.
// Values that are not known yet are explicit placeholders (isPlaceholder / empty strings) and are
// rendered as clearly labelled "to be added" states — never as fake data or dead links.

/** Public GitHub repository, e.g. https://github.com/<org>/velocity-rush. Empty = not published yet. */
export const GITHUB_URL = process.env.NEXT_PUBLIC_GITHUB_URL ?? "https://github.com/omarbaker35/velocity-rush-multiplayer";

export const COURSE = {
  name: process.env.NEXT_PUBLIC_COURSE_NAME ?? "Ai and Games",
  term: process.env.NEXT_PUBLIC_COURSE_TERM ?? "Fall 2K26/2K27",
  university: process.env.NEXT_PUBLIC_UNIVERSITY ?? "An-Najah National University",
  instructor: process.env.NEXT_PUBLIC_INSTRUCTOR ?? "Zaina SaadEddin",
};

export type TeamMember = {
  name: string;
  role: string;
  contribution: string;
  photo?: string; // path under /public, e.g. /team/jane.jpg
  contact?: string; // mailto: or profile URL
  isPlaceholder?: boolean;
};

// Team from the repository README / docs/TEAM_RESPONSIBILITIES.md (omarbaker35/velocity-rush-multiplayer).
// Team cards show initials. To use photos instead, add them under public/team/ and set `photo`.
export const TEAM: TeamMember[] = [
  { name: "Rua’a Saleh", role: "UI / UX", contribution: "Visual identity, theme, menus, lobby presentation, HUD and the coach chat interface.", contact: "mailto:rua.saleh2004@gmail.com" },
  { name: "Dalia Moqadi", role: "Game services & GDScript · Integration lead", contribution: "Player movement and game state, saved players and room records, and integration of every module into main.", contact: "mailto:daliamoqadi2026@gmail.com" },
  { name: "Mu’min Awwad", role: "Multiplayer", contribution: "ENet lobby, player spawning, movement replication, disconnect handling and matchmaking.", contact: "mailto:mo2mn.3wwad@gmail.com" },
  { name: "Omar Baker", role: "AI coach", contribution: "The in-game AI coach: interface, prompts and tools, with the API key kept on the server side.", contact: "mailto:omarrayyan35@gmail.com" },
];

export const FEATURES = [
  {
    title: "High-Speed Platforming",
    body: "Momentum physics: slopes add and steal speed, rolls keep it, springs and boost pads launch you through loops of rings.",
    image: "/media/race-shores.jpg",
    alt: "Bolt racing through Solar Shores in a recorded race",
  },
  {
    title: "Independent Window Multiplayer",
    body: "Every player runs their own game window with its own camera, HUD and controls. One window hosts a room, the others join over LAN or localhost.",
    image: "/media/lan-room.jpg",
    alt: "LAN room screen in the joining player's window",
  },
  {
    title: "Two Rival Racers",
    body: "Bolt, the electric-blue speedster with Overdrive Boost and Charge Roll, versus Umbra, the dark rival who Rift Dashes in 8 directions.",
    image: "/media/characters.jpg",
    alt: "Character select screen showing Bolt and Umbra",
  },
  {
    title: "Competitive Racing",
    body: "Server-authoritative races: the room server decides rings, hits, finishes and placements, then scores everyone with grades from S to D.",
    image: "/media/results.jpg",
    alt: "Results screen after a LAN race",
  },
  {
    title: "Interactive Levels",
    body: "Two zones, four acts: springs, boost pads, checkpoints, lasers, moving platforms, secret walls and enemies you can smash.",
    image: "/media/race-abyss-checkpoint.jpg",
    alt: "Checkpoint reached in Neon Abyss",
  },
  {
    title: "AI-Powered Game Assistant",
    body: "ORBIT answers questions about moves, routes and scoring from inside the game. The demo build needs no account or email.",
    image: "/media/ai-assistant.jpg",
    alt: "ORBIT AI assistant screen in the game",
  },
] as const;

// Problems we actually hit while building and testing this version (see docs/TESTING_REPORT.md).
export const CHALLENGES = [
  {
    title: "Two independent windows, one session",
    problem: "Each player needed a fully separate game instance with its own camera, HUD and input, yet both had to share one race.",
    challenge: "Godot's high-level multiplayer needs one authority. Making one player's window the authority would give that player a different code path, and closing it would kill the race for everyone without warning.",
    solution: "HOST GAME starts a headless authoritative room server as a child process of the host's window; every window, including the host's, joins it as an ordinary ENet client. Input is sent by each window for its own racer only; the server binds every connection to one player slot.",
  },
  {
    title: "Detecting a vanished host",
    problem: "Our first end-to-end LAN test failed: the room server shut down a second after starting.",
    challenge: "The server checked the host window with OS.is_process_running(), which on macOS/Linux only works for a process's own children — and the host window is the server's parent.",
    solution: "The server now probes its parent with a signal-0 check and also ends the session if the host's network link stays down for 8 s, so other players always get \"The host's game window closed.\" instead of a hang. Verified by killing the host window mid-race.",
  },
  {
    title: "Smooth movement over the network",
    problem: "Racers move at very high speed, so 20 Hz server snapshots alone look jerky and delay your own controls.",
    challenge: "Your own racer must react instantly while the server stays the referee; other racers must look smooth despite packet timing.",
    solution: "Client-side prediction with rewind-and-replay reconciliation for your racer, 100 ms interpolation for others, and redundant unreliable input packets. In automated LAN races each window needed about 11–12 corrections per race.",
  },
  {
    title: "Recording real networked gameplay",
    problem: "Godot's Movie Maker mode, used to record this page's video, ran the game faster than real time (30 s of game in under 26 s of wall time).",
    challenge: "A sped-up window sends inputs faster than the server simulates them, which desynchronises a networked race.",
    solution: "A --realtime-pace flag holds each recorded frame to wall-clock time, so both windows stayed in step with the room server for the whole 2.5-minute recording.",
  },
] as const;
