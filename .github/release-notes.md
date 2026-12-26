Onset 3.0.7 is much smaller and stays away from your mouse and keyboard. It also brings the glass back to the notch, lets you call the assistant, and adds three Lock Screens for your music. For the Mac app; the Windows app has not changed.

## What's new

- **A glass notch.** The open notch runs from black into the color of your wallpaper, and you see through the bottom of it
- **A simpler notch.** It holds the shelf and a button that opens Onset. Music, timers, calendar, weather and the rest are on a new Today page in the window
- **An assistant that costs your Mac nothing.** It works with Gemini or Ollama and your own key, and they do all the work on their own computers. Claude, ChatGPT and models on this Mac are gone
- **Call your assistant.** With Gemini, press the phone button and talk. It listens, does what you ask, answers aloud and listens again until you hang up
- **Three Lock Screens for your music.** The cover with lyrics under it, a dark stage with a large cover and lyrics beside it, or the album photo across the whole screen
- **Only the essentials.** 18 tools instead of 75. Every mouse and keyboard tool is gone, and so are AI agent usage, which could keep a processor core busy, and many extras
- **Face Unlock is gone.** The first start deletes the face and the Mac password Onset kept in the keychain
- **Lighter on your Mac.** The moving wallpaper, rain and snow no longer make macOS blur the Dock and the menu bar again for every picture, and they rest while windows hide them
- **Out of the way in games.** Onset draws nothing over a game and doesn't follow the pointer
- **A new launcher shortcut**: Command, Shift and Space. Control and Command alone got in the way of games
- **A new icon**, and a way back to the mountain behind Onset's window

This version has not been run on an Apple silicon Mac yet.

Everything else is in [CHANGELOG.md](https://github.com/Appositives-code/Onset/blob/main/CHANGELOG.md).

## Install

Open Terminal, paste this and press Return. It checks the download against GitHub's checksum, and macOS shows no warning this way:

```bash
curl -fsSL https://raw.githubusercontent.com/Appositives-code/Onset/main/install.sh | bash
```

Prefer a download? `Onset-Apple-silicon.dmg` is for Macs with an M chip, `Onset-Intel.dmg` for Macs with an Intel processor, and `Onset.dmg` runs on both.

**Using 2.0 or later?** Onset offers this update in Settings and keeps your settings. Coming from 3.0.1 or later, macOS should keep your permissions. Coming from 3.0.2 or older, it may ask for your keychain password one last time.

**Windows**: the Windows app has not changed since 2.0, so there is nothing to update. New here? Get it from the [2.0 release](https://github.com/Appositives-code/Onset/releases/tag/v2.0).
