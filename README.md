# REDUX (Valorant Resolution + Color Changer)

A small Windows tool that switches your screen resolution for Valorant automatically, with true stretch (no black bars), and lets you adjust saturation during a match.

## Features

- Switches to your match resolution in a match, and back to your normal resolution in the lobby
- True stretch, full screen with no black bars
- Resolution list read from your graphics driver
- Saturation slider and a small colour balance slider
- Optional "wait for W key" before switching in a match
- One-click **RESTORE DEFAULT**
- Restores your screen automatically when you close the app
- Settings saved separately on each device
- Single `.exe`, no installer

## Requirements

- Windows 10 or 11
- Valorant and the Riot Client
- Administrator rights
- A graphics driver that supports stretched resolutions (tested on a laptop with an NVIDIA RTX 4050 and Intel graphics; other setups are untested)

## How to use

1. Run `ValorantRes.exe` and accept the administrator prompt.
2. Choose your **Lobby/default res** and **Match res**.
3. Set your saturation if you want.
4. Click **Start auto mode** and open Valorant.
5. When you are done, click **RESTORE DEFAULT** or just close the app.

## Other things

- Settings and the log file are saved in `%LOCALAPPDATA%\ValorantRes`.
- If the app is ever force-closed or the PC loses power, open it and press **RESTORE DEFAULT** to get your screen back to normal.
- Windows may show an "unknown publisher" warning because the file is not code-signed. Choose More info > Run anyway.
- Match detection depends on the Riot Client, so a Riot update can break it.
- Only works for Valorant.

## Disclaimer

This tool is **not approved or endorsed by Riot Games**. Use it at your own risk.

It does not read or modify Valorant's files or memory, and we had no issues with our own accounts during development, but this is not a guarantee. We cannot promise how Riot Vanguard treats any third-party tool.
