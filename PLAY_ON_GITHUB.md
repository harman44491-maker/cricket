# GitHub par kaise khelein (aur code kaise push karein)

Project: Godot 4.8 · repo: `github.com/harman44491-maker/cricket`

---

## 1. Seedha GitHub par "Play" button nahi lagega

GitHub ek **code host** hai, game engine nahi. GitHub khud Godot ka game run nahi karta.
Khelne ke 3 asli tarike hain:

| Tarika | Kya chahiye | Khelne wala experience |
|---|---|---|
| **A. Clone + Godot 4.8** | Godot 4.8-stable + repo clone | Best — full speed, keyboard/mouse, koi download limit nahi |
| **B. GitHub Releases** (exported build) | Ek baar CI/release setup | `.x86_64` / `.exe` download karke direct khelo, Godot install nahi chahiye |
| **C. GitHub Pages** (web build) | CI + Pages enable | Link khol ke browser me khelo (mobile pe bhi), par pehli load slow (~120 MB assets) |

---

## 2. Tarika A — clone karke khelo (sabse simple, abhi kaam karega)

```bash
git clone https://github.com/harman44491-maker/cricket.git
cd cricket
# Godot 4.8-stable download karo: https://godotengine.org/download
godot --path .          # ya editor me open karke F5
```

Controls: `1-8` shots · `LMB/SPACE` shot · `A/D` aim · `R` run · no shot = leave.

---

## 3. Tarika B/C — GitHub Actions se build + Pages (automation ready hai)

Repo me ye files add ho gayi hain:

- `export_presets.cfg` — do presets: **Web** aur **Linux** (gl_compatibility renderer already set hai, isi liye web export chalega).
- `.github/workflows/build.yml` — push par:
  1. Godot 4.8 + export templates install
  2. **saare 7 test suites** chalte hain (`rules, dls, voice, fielding, batting, laws, actions`) — koi fail hua to build ruk jaata hai
  3. **Web build** → GitHub Pages par deploy (main branch)
  4. **Linux build** → artifact, aur `v*` tag par Release me attach

### Ek baar ke steps (GitHub UI par, 2 minute)

1. Repo → **Settings → Pages** → *Build and deployment* → **Source: GitHub Actions**.
2. Repo → **Actions** tab → pehla workflow khud chalega; ya **Run workflow** dabao.
3. Build pass hone ke baad game yahan live hoga:
   `https://harman44491-maker.github.io/cricket/`

### Release banane ke liye

```bash
git tag v1.1.0
git push origin v1.1.0
```

Release me `MAHADEV-CRICKET-3D.x86_64` attach ho jaayega — koi bhi download karke `chmod +x` karke khel sakta hai.

> Note: Web build me `thread_support=false` rakha hai, kyunki GitHub Pages COOP/COEP headers nahi bhejta. Isse SharedArrayBuffer ki zarurat nahi padti, game chal jaata hai (thoda kam speed).

---

## 4. Ye changes apne repo me push karna (yahan se credentials nahi the)

Sandbox me GitHub ka token nahi hai, isliye automatic push fail hua. Do options:

### Option 1 — token de do, main push kar dunga
GitHub → Settings → Developer settings → **Personal access tokens → Fine-grained** → sirf `cricket` repo, permission **Contents: Read and write**.
Token de do, main `git push` kar dunga (token chat me na rakhna chahte ho to Option 2).

### Option 2 — khud push karo (recommended)

Repo already clone hai to:

```bash
cd cricket
git pull origin main
# is workspace se do files lo: cricket-updates.bundle  (86 KB)
git fetch /path/to/cricket-updates.bundle main:updates
git merge updates        # ya: git cherry-pick 2f36c3c
git push origin main
```

Bundle ki jagah patch bhi use kar sakte ho (`cricket-patches/0001-*.patch`):

```bash
git am 0001-Playable-upgrade-realistic-gameplay-all-27-player-ac.patch
git push origin main
```

Files yahan saved hain:

- `/home/user/cricket-updates.bundle` — git bundle (base commit `f9c4f01` ke baad ka commit, 86 KB)
- `/home/user/cricket-patches/0001-*.patch` — same change ek patch file me (297 KB)
- `/home/user/REPORT_HINGLISH.md` ki copy repo me bhi hai: `cricket/REPORT_HINGLISH.md`

---

## 5. Kya-kya push hoga

- 14 modified scripts + 6 naye scripts (`batting_physics.gd`, `cricket_laws.gd`, `player_look.gd` …)
- 3 naye tests + `tests/actions_test.gd` (312 checks)
- `tools/` ke patch/sim scripts (Godot binary `.gitignore` me hai, wo push nahi hoga)
- `REPORT_HINGLISH.md`, `export_presets.cfg`, CI workflow

Total code change: **~2000 lines**, assets (156 MB) waise hi hain jo pehle se repo me the.

---

_CI note: har push par web + linux build banti hai; main branch par web build GitHub Pages par deploy hoti hai._
Fri Dec 25 11:12:01 UTC 2026
