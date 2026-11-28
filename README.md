# DustRev

DustRev is a browser first-person shooter. The match runs in a Babylon.js canvas on the website. A separate Node.js process handles accounts, the server directory, and authoritative multiplayer.

The Godot project in this repository is the earlier desktop version. It is the reference for weapons, modes, and the DustRev identity. The browser game does not embed it.

## Play locally

Requirements: Node.js 22 or newer.

```bash
npm install
npm test
npm run dev
```

- Website: http://127.0.0.1:5173
- Backend: http://127.0.0.1:8787

On localhost the site uses that backend automatically. Anywhere else, set the backend URL in Settings. If it is empty, multiplayer says the backend is not configured.

`npm start` runs the built backend:

```bash
npm run build
npm start
```

## What you can do

- Create an account or play against REVENANT as a guest.
- Equip one of five weapons and an operator skin in the locker. Drag the view to rotate the weapon.
- Fight in Dust Arena or Neon Facility. First to 10. The clock is five minutes, then sudden death on a tie.
- Difficulties: Easy, Normal, Hard, Insane.
- Create a public or private server. Modes are 1v1, 2v2, 2v1, and free-for-all. Private servers get a six-character room code and are not listed.
- The host readies the lobby, starts the match, removes players, or deletes the server.

Controls: WASD, mouse, Space jump, Shift sprint, Ctrl crouch, left click shoot, right click aim, R reload, 1 and 2 swap weapons, V inspect, Esc pause, Tab scoreboard.

## Production build

`build.bat` installs dependencies, builds the frontend and the backend, and checks that `web/dist/index.html` and `server/dist/index.js` exist.

The frontend publishes from `web/dist`. Netlify can use the included `netlify.toml`.

The backend is a second deployment. Publishing the website does not start it. A Node host should run:

```bash
npm install
npm run build -w server
node --experimental-sqlite server/dist/index.js
```

Environment variables are listed in `.env.example`:

- `PORT` — backend port, default 8787
- `CLIENT_ORIGIN` — the website origin allowed by CORS
- `JWT_SECRET` — account token secret
- `DATABASE_PATH` — SQLite file for accounts and the live server directory
- `VITE_API_URL` — optional baked-in backend URL for the frontend

The directory only lists rooms whose host process is connected. Restarting the backend clears server listings. A row in the database is not treated as online after the heartbeat expires.

## Art and audio

Arenas use Kenney's CC0 factory kit and animated survivor, plus Poly Haven CC0 models, PBR textures, and the abandoned workshop HDRI. The MK-II, Ripple, and Breach viewmodels are Kenney blasters. Longbow and Viper are Poly Haven firearms. Weapon sounds, music, and the interface fonts ship with DustRev. Licenses are in `web/public/assets/licenses`.

Graphics presets change resolution scale, shadows, ambient occlusion, bloom, anti-aliasing, and texture filtering the next time a scene loads. The target is a smooth match on a desktop GPU such as an RTX 3050 at High. Software WebGL will be slower.
