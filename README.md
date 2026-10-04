# Valorant Res Changer

A small Windows tool that switches your screen resolution for Valorant automatically, with true stretch (no black bars).

- **In a match:** switches to your match resolution (default `1440x1080`)
- **In the lobby, or game closed:** switches back to your normal resolution (`1920x1080` or `1920x1200`)
- **Closing the app:** restores everything first, so you never get stuck

---

## How to use

1. Download `ValorantRes.bat` and `ValorantRes.ps1` and put them in the **same folder**.
2. Double-click `ValorantRes.bat` and click **Yes** on the admin prompt (admin is needed to disable monitors).
3. Pick your **Lobby/default res** and type your **Match res** (example: `1440x1080`).
4. Click **Start auto mode**.
5. Open Valorant and play. In a match, press **W** once and the match resolution is applied.
6. When you are done, click **RESTORE DEFAULT**, or just close the app. It restores before it closes.

**Colours:** click **Open NVIDIA Control Panel (colours)**, then go to Display > Adjust desktop color settings. Windows resets colours on every resolution change, so set them again after each change.

### Requirements

- Windows 10 or 11
- Valorant and the Riot Client
- Administrator rights
- A normal laptop or PC with a graphics driver that supports stretched resolutions (tested on a laptop with an NVIDIA RTX 4050 and Intel graphics; other setups are untested)

---

## How it works

1. **Disables your monitor devices.** This is the same as Device Manager > Monitors > right click > Disable device. Valorant can then no longer read your real screen size, so it stretches any resolution to fill the screen instead of drawing black bars. This is a known community trick for "true stretch".
2. **Checks if you are in a match.** It reads the state from the local Riot Client (the same data the Riot Client uses for your friends' status). It does not touch the game itself. It only checks whether the W key is down, and never reads or sends keys.
3. **Changes the resolution.** In a match (after you press W) it sets the match resolution. In the lobby or with the game closed it sets the default one. It asks the graphics driver for stretch mode first.
4. **Restores on exit.** Closing the window, or shutting down Windows, turns the monitors back on and sets your default resolution first.

Everything is written to `debug.log` (a fresh file each launch), which helps when something does not work.

---

## Why it is limited (blame Windows)

**No automatic colours.** I wanted the app to also switch your Valorant colours (brightness, contrast, gamma, vibrance). It cannot, because of how Windows works:

- Brightness, contrast and gamma are applied through a Windows call (the gamma ramp). In my tests, Windows **rejected that call every time while the monitors were disabled**, on every method I tried, including the per-display one. The same call worked as soon as the monitors were enabled again.
- The disabled monitors are the whole point of true stretch, so the two things cannot be combined from outside the NVIDIA Control Panel.
- Windows also resets colours when the resolution changes, so any colour setting has to be applied again after each change.
- NVIDIA Control Panel does manage to set colours with the monitors disabled, but it does this in a way that is not available to other programs. Because of that, the app only gives you a button to open it.

**Other limits:**

- **Disabled monitors look scary but are harmless.** Windows shows the monitor as disabled, but the screen keeps working. A leftover "Generic Monitor" ghost entry can never be re-enabled, so the app skips it.
- **Needs admin.** Windows only allows disabling devices as administrator.
- **Relies on the Riot Client's local API.** It is not an official API, so Riot can change it and break match detection.
- **Valorant only.** Match detection looks for the Valorant process.
- **Crash or power cut.** If the app is killed, it cannot restore. Open it and press **RESTORE DEFAULT**, or re-enable the monitors in Device Manager.

---

## Troubleshooting

| Problem | Fix |
|---|---|
| Screen stays at the wrong resolution | Press **RESTORE DEFAULT**, then **Start auto mode** again |
| Monitors still disabled after a crash | Open the app and press **RESTORE DEFAULT**, or Device Manager > Monitors > Enable device |
| Colours look wrong | NVIDIA Control Panel > Adjust desktop color settings > **Restore Defaults**, then set yours again |
| Match is not detected | Make sure the Riot Client is open, then check `debug.log` for `api error` lines |

---

## Disclaimer

This tool changes system display settings and device state. It does not read or modify Valorant's memory or files, but I cannot promise how Riot Vanguard treats any third-party tool. Use it at your own risk.
