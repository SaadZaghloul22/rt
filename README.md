# Apps

- `eos/` — End-of-service gratuity calculator (Saudi Arabia & UAE), Arabic & English. Package `com.endofservice.calc`.
- `fx/` — Currency converter & remittance calculator, Arabic & English. Package `com.fxrates.convert`.
- `lahja/`, `fareeqen/`, `tablon/`, `squishy/`, `stickers/`, `haircut/`, `remote/`, `kiosk/` — the December 2026 wave. Shells come from `tools/new_app.py`.
- `henna/`, `biodata/`, `beads/`, `worktalk/` — late December 2026, several languages each (`tools/kit/kit.dart` holds the shared words).
- `citizen/` — German and US citizenship questions in Arabic. Texts: BAMF catalogue of 7 May 2025 and the USCIS 2025 list; the Arabic is our own.

CI builds each app separately: branches `builds-<app>`, `screens-<app>`, `emulator-<app>`.
- `alam/` — ماتسيبش العلم / Don't Drop It. Package `com.dontdrop.flag`. The game is one page: sources in `alam/server/page`, built by `python3 page/build.py` into the web version and `alam/assets/game.html`. `alam/server` is a Cloudflare Worker deployed on every push to main.
