# ⚡ Velocity Rush — Multiplayer

<p align="center">
  <img src="docs/images/velocity-rush-banner.jpg" alt="Velocity Rush Banner" width="900"/>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Engine-Godot%204.x-478CBF?style=for-the-badge&logo=godotengine&logoColor=white"/>
  <img src="https://img.shields.io/badge/Language-GDScript-00BCD4?style=for-the-badge"/>
  <img src="https://img.shields.io/badge/Mode-Multiplayer-FF9800?style=for-the-badge"/>
  <img src="https://img.shields.io/badge/AI-LLM%20Chat-4CAF50?style=for-the-badge"/>
  <img src="https://img.shields.io/badge/Group-4-E91E8C?style=for-the-badge"/>
</p>

**Sonic-style indie game** مبنية على **Godot** — سباق سرعة، منصات، حلقات، وـ **multiplayer** مع مساعد ذكي داخل اللعبة.

> Repo: [omarbaker35/velocity-rush-multiplayer](https://github.com/omarbaker35/velocity-rush-multiplayer)

---

## 🎬 شو رح نبني؟

لعبة بأسلوب Sonic فيها:

| # | الميزة | الوصف |
|---|--------|--------|
| 1 | **UI Design** | قوائم، لوبي، HUD، pause، game over |
| 2 | **GDScript** | حركة، كولكتيبلز، game loop، تكامل المشاهد |
| 3 | **Multiplayer** | Host/Join، مزامنة اللاعبين، networking |
| 4 | **AI / LLM** | شات بوت داخل اللعبة (نص أساسي، صوت = بونص) |

<p align="center">
  <img src="docs/gifs/pipeline.gif" alt="Delivery Pipeline Animation" width="900"/>
  <br/>
  <sub>مسار التسليم: Design → Code → Network → AI</sub>
</p>

---

## 🧰 التقنيات المطلوبة (Tech Stack)

### الجميع لازم يثبتوا

| الأداة | ليش؟ | رابط |
|--------|------|------|
| **Godot 4.3+** | محرك اللعبة | [godotengine.org](https://godotengine.org/download) |
| **Git + GitHub** | مشاركة الكود و الـ merge | [git-scm.com](https://git-scm.com) |
| **VS Code / Cursor** (اختياري) | كتابة GDScript براحة | — |

### حسب الرول

| الرول | تقنيات إضافية |
|-------|----------------|
| **Role 1 — UI/UX** | Aseprite / Piskel (pixel art)، Figma أو Paper للـ wireframes، ملفات صوت (SFX/Music) |
| **Role 2 — GDScript** | فهم Scene Tree، Autoloads، Signals، Input Map، Export templates |
| **Role 3 — Multiplayer** | `ENetMultiplayerPeer` أو `WebSocketMultiplayerPeer`، `@rpc`، MultiplayerSpawner / Synchronizer، اختبار نسختين محلياً |
| **Role 4 — AI** | API لموديل لغة (OpenAI / Gemini / محلي)، `HTTPRequest`، بروكسي صغير لحماية الـ API key، (بونص) STT/TTS |

```mermaid
flowchart LR
  A[🎨 UI Assets] --> B[💻 GDScript Core]
  B --> C[🌐 Multiplayer Net]
  C --> D[🤖 LLM Chat]
  D --> E[🚀 Final Build Export]
```

---

## 👥 الفريق — Group 4

<p align="center">
  <img src="docs/images/team-roles-banner.jpg" alt="Team Roles" width="900"/>
</p>

| Role | الاسم | المسؤولية الرئيسية |
|------|-------|---------------------|
| **1** | **Rua’a Saleh** | UI/UX Designer |
| **2** | **Dalia Moqadi** | GDScript Developer |
| **3** | **Mu’min Awwad** | Multiplayer Engineer |
| **4** | **Omar Baker** | AI Integration Engineer |

```mermaid
mindmap
  root((Velocity Rush))
    Role1 Ruaa
      Screen Flow
      Theme / Fonts
      TileSet Art
      Tween Animations
    Role2 Dalia
      Core Loop
      Player Movement
      Scenes / Autoloads
      Integration + Export
    Role3 Mumin
      Host Join Lobby
      RPC Sync
      Authority Design
      Two-instance Tests
    Role4 Omar
      LLM Feature Scope
      HTTPRequest Proxy
      In-game Chatbot
      Voice Bonus
```

---

## 🟣 Role 1 — Rua’a Saleh  
### UI/UX Designer (Design)

**Owns — شو تملكين:**

- Screen flow: Main Menu → Lobby → Gameplay HUD → Pause → Game Over → Settings  
- Art direction: ألوان، خطوط، tile art، أيقونات، من placeholder لـ final  
- Godot **Control** nodes، **Theme** resources، anchors/containers لكل الشاشات  
- أنيميشن وتغذية راجعة: `Tween` / `AnimationPlayer` + اختيار صوت وموسيقى  
- Tile art و إعداد **TileSet** (حجم التايل، terrain sets، custom data layers)

<p align="center">
  <img src="docs/images/ui-screen-flow.jpg" alt="UI Screen Flow" width="900"/>
  <br/>
  <img src="docs/gifs/ui-flow.gif" alt="UI Flow Animation" width="900"/>
</p>

### خطوات Rua’a

1. ارسمي **wireframe** لكل شاشة (حتى على ورقة أو Figma).  
2. حددي **palette + fonts** وثبّتيها كـ Godot Theme.  
3. ابنِي المشاهد: `MainMenu.tscn`, `Lobby.tscn`, `HUD.tscn`, `Pause.tscn`, `GameOver.tscn`.  
4. أضيفي transitions (fade / slide) بـ Tween.  
5. حضّري sprites / tiles كـ placeholders أولاً، بعدين استبدليها.  
6. اربطي الأزرار بـ signals لـ Role 2 (بدون منطق ثقيل عندك).

<details>
<summary>✅ Checklist — Role 1</summary>

- [ ] Main Menu جاهز ومتجاوب  
- [ ] Lobby UI (Host / Join / IP / Ready)  
- [ ] HUD: سرعة، حلقات، تايمر، لايفز  
- [ ] Pause + Settings  
- [ ] Game Over / Results  
- [ ] Theme موحّد + أصوات أساسية  
- [ ] TileSet أولي للمستوى  

</details>

---

## 🔵 Role 2 — Dalia Moqadi  
### GDScript Developer (Implementation & Integration)

**Owns — شو تملكين:**

- Core game loop والـ **core verb** (ركض، قفز، جمع حلقات، sprint…)  
- مساعدات المنطق: data كمصدر حقيقة، TileMapLayer  
- هيكلة المشاهد، **Autoloads**، state machines، game-over / restart  
- Save/Load (`FileAccess` / `ConfigFile`)، Input Map (`p1_`, `p2_`…)  
- **Integration lead**: دمج شغل الكل + الـ export النهائي

### خطوات Dalia

1. أنشئي مشروع Godot 4 وهيكلة مجلدات:

```text
res://
├── scenes/          # UI + levels + player
├── scripts/         # GDScript
├── assets/          # art / audio من Role 1
├── autoload/        # GameState, Network, AIService
└── export/
```

2. نفّذي حركة اللاعب بأسلوب Sonic (تسارع، قفز، spin إن لزم).  
3. اربطي UI من Role 1 مع منطق اللعبة عبر signals / Autoload `GameState`.  
4. أضيفي جمع الحلقات، checkpoints، win/lose.  
5. دمجّي multiplayer hooks من Role 3 وواجهة الشات من Role 4.  
6. اعملي **export** (Windows / macOS / Web حسب المطلوب).

```mermaid
sequenceDiagram
  participant UI as UI (Ruaa)
  participant Core as GDScript (Dalia)
  participant Net as Net (Mumin)
  participant AI as AI (Omar)
  UI->>Core: button_pressed / signal
  Core->>Net: start_host / join
  Net-->>Core: player_spawned
  Core->>AI: open_chat / ask_hint
  AI-->>UI: reply text
  Core->>UI: update_hud / game_over
```

<details>
<summary>✅ Checklist — Role 2</summary>

- [ ] Player controller سلس  
- [ ] Level أولي قابل للعب solo  
- [ ] GameState autoload (menu / lobby / playing / paused / over)  
- [ ] Input Map جاهز لـ 1–2 لاعبين محلياً  
- [ ] Restart / return to menu  
- [ ] Merge أسبوعي بدون كسر الـ main scene  
- [ ] Build قابل للتشغيل للتسليم  

</details>

---

## 🟠 Role 3 — Mu’min Awwad  
### Multiplayer Engineer (Networking & Backend)

**Owns — شو تملك:**

- اختيار مود الشبكة للفريق (محلي / real-time / turn-based…) — الأنسب لـ Sonic: **real-time**  
- Godot Multiplayer API: `@rpc`, `ENetMultiplayerPeer` أو WebSocket، `MultiplayerSpawner`, `MultiplayerSynchronizer`  
- Host / Join / Lobby، player IDs، معالجة disconnect  
- تصميم **server-authoritative**، seeds مشتركة، serialization للحالة  
- Backend خفيف إن لزم (leaderboard / ghost data / API بسيط)  
- اختبار **نسختين** من اللعبة على نفس الجهاز

<p align="center">
  <img src="docs/images/multiplayer-architecture.jpg" alt="Multiplayer Architecture" width="900"/>
</p>

### خطوات Mu’min

1. ثبّت المود: **Host = authority**، Clients يرسلون input عبر RPC.  
2. ابنِ Lobby: Host يفتح بورت، Join يدخل بـ IP.  
3. استخدم `MultiplayerSpawner` لسبون اللاعبين.  
4. زامن الموقع / الحالة بـ `MultiplayerSynchronizer` أو RPC موثوقة للحركات الحساسة.  
5. عالج disconnect وإعادة اللوبي.  
6. اختبر دائماً بـ **Debug → Run Multiple Instances** (2 instances).

```mermaid
flowchart TB
  subgraph Host["🖥 Host (Authority)"]
    S[Game State]
    Spawner[MultiplayerSpawner]
  end
  subgraph C1["🎮 Client P1"]
    I1[Input]
  end
  subgraph C2["🎮 Client P2"]
    I2[Input]
  end
  I1 -->|rpc input| S
  I2 -->|rpc input| S
  S -->|sync transform| C1
  S -->|sync transform| C2
  Spawner --> C1
  Spawner --> C2
```

<details>
<summary>✅ Checklist — Role 3</summary>

- [ ] Host / Join يشتغلان محلياً  
- [ ] لاعبان يظهران ويتزامنان  
- [ ] Disconnect لا يكسر الجلسة بالكامل  
- [ ] Lobby ready → start match  
- [ ] توثيق بورت/IP للفريق  
- [ ] اختبار نسختين ناجح قبل الدمج  

</details>

---

## 🟢 Role 4 — Omar Baker  
### AI Integration Engineer (LLM Inside the Game)

**Owns — شو تملك:**

- اختيار فيتشر الـ LLM ونطاقه (مثلاً: مدرب Sonic يعطي تلميحات، أو NPC يتكلم عن المستوى)  
- استدعاءات `HTTPRequest` من Godot، async، timeouts، fallbacks  
- تصميم الـ prompts (system prompt + persona + JSON structured output)  
- **أمان المفاتيح**: أبداً لا تضع API key داخل العميل — مرّر الطلب عبر backend/proxy صغير  
- التحكم بالتكلفة: caching، ردود قصيرة، rate limits  
- **Chatbot نصي داخل اللعبة** (مطلوب)  
- **بونص**: صوت (Speech-to-Text + Text-to-Speech)

### خطوات Omar

1. حدّد الفيتش: *“Coach Chat”* داخل الـ HUD أو Pause.  
2. ابنِ بروكسي بسيط (مثلاً Node/Python/Flask أو serverless) يخفي الـ key.  
3. من Godot: `HTTPRequest` → البروكسي → رد النص على الشات.  
4. أضف حالات: loading / error / offline fallback (“حاول لاحقاً”).  
5. اربط الواجهة مع Role 1 (شات UI) و Role 2 (فتح/إغلاق الشات).  
6. (بونص) TTS لقراءة الرد، و STT لإدخال صوتي.

```mermaid
sequenceDiagram
  participant Player
  participant Godot as Godot Client
  participant Proxy as API Proxy
  participant LLM as LLM Provider
  Player->>Godot: type chat message
  Godot->>Proxy: HTTPRequest (no API key)
  Proxy->>LLM: authorized request
  LLM-->>Proxy: JSON reply
  Proxy-->>Godot: safe text
  Godot-->>Player: show in chat UI
```

<details>
<summary>✅ Checklist — Role 4</summary>

- [ ] شات نصي ظاهر داخل اللعبة  
- [ ] Proxy يحمي الـ API key  
- [ ] Timeout + رسالة خطأ واضحة  
- [ ] Prompt يعطي ردود قصيرة ومفيدة للّعب  
- [ ] ما في مفاتيح داخل الـ repo  
- [ ] (بونص) Voice in/out  

</details>

---

## 🚀 خطوات التشغيل للفريق (من الصفر)

```bash
# 1) استنساخ المشروع
git clone https://github.com/omarbaker35/velocity-rush-multiplayer.git
cd velocity-rush-multiplayer

# 2) افتح المجلد في Godot 4.x (Import / Open)

# 3) شغّل المشهد الرئيسي (F5)
# 4) للـ multiplayer: Debug → Run Multiple Instances → 2
```

### ترتيب الشغل الأسبوعي المقترح

| الأسبوع | التركيز |
|---------|---------|
| **1** | تثبيت Godot + توزيع الرولز + wireframes + هيكل المشروع |
| **2** | UI أساسي + حركة لاعب solo + TileSet أولي |
| **3** | Lobby + Host/Join + سبون لاعبين |
| **4** | دمج الـ LLM chat + polish أنيميشن/صوت |
| **5** | Bugfix + export + فيديو ديمو للتسليم |

---

## 📁 هيكل المشروع المقترح

```text
velocity-rush-multiplayer/
├── README.md
├── project.godot
├── docs/
│   ├── images/          # بانرات ومخططات
│   └── gifs/            # أنيميشن الـ pipeline / UI flow
├── scenes/
│   ├── ui/
│   ├── player/
│   ├── levels/
│   └── network/
├── scripts/
│   ├── player/
│   ├── ui/
│   ├── network/
│   └── ai/
├── assets/
│   ├── art/
│   ├── tiles/
│   ├── audio/
│   └── fonts/
└── autoload/
    ├── GameState.gd
    ├── NetworkManager.gd
    └── AIService.gd
```

---

## 🤝 قواعد الشغل الجماعي

1. كل واحد يشتغل على **branch** باسم الرول أو الفيتش (`role1-ui`, `role3-net`…).  
2. **Pull Request** قبل الدمج على `main` — Role 2 (Dalia) تقود الـ integration.  
3. لا ترفعوا `.env` أو API keys.  
4. أي مشهد جديد يُسمّى بوضوح ويُوثَّق بسطر في الـ PR.  
5. اختبار multiplayer دائماً بنسختين قبل ما تقولوا “خلصت”.

---

## 📦 التسليم النهائي لازم يشمل

- [ ] لعبة قابلة للعب (solo على الأقل + multiplayer)  
- [ ] UI كامل للمسار الأساسي  
- [ ] Networking شغال (Host/Join)  
- [ ] LLM chatbot داخل اللعبة  
- [ ] Build / export  
- [ ] (بونص) Voice  

---

## 🔗 روابط مفيدة

- [Godot Docs](https://docs.godotengine.org/en/stable/)  
- [High-level multiplayer](https://docs.godotengine.org/en/stable/tutorials/networking/high_level_multiplayer.html)  
- [HTTPRequest](https://docs.godotengine.org/en/stable/classes/class_httprequest.html)  
- [AnimationPlayer / Tween](https://docs.godotengine.org/en/stable/tutorials/animation/introduction.html)

---

<p align="center">
  <b>Group 4</b> — Rua’a Saleh · Dalia Moqadi · Mu’min Awwad · Omar Baker
  <br/>
  <i>Design. Code. Connect. Talk to the game.</i>
</p>
