<p align="center"><img src="docs/icon.png" width="128" alt="Bonmot icon"></p>

<h1 align="center">Bonmot</h1>

<p align="center"><b>Rephrase or translate any text on your Mac with the ChatGPT and Claude apps you already use.<br>No API keys. No extra subscription. One shortcut.</b></p>

---

Select some text in any app, press **⌃⌥⌘R**, and it's rewritten in place: clearer, more natural, mistakes fixed, in your own voice and the same language. Press **⌃⌥⌘T** to translate it.

Bonmot is French for *a well-chosen word*.

## Why Bonmot?

Most AI writing tools for the Mac ask you to paste an **API key** and pay for every request on top of the ChatGPT or Claude plan you already have. **Bonmot doesn't.** It works through the **apps you're already signed in to**:

|  | Bonmot | Typical AI rewriter apps |
|---|---|---|
| Account | Your existing ChatGPT / Claude app | An API key you create and top up |
| Cost | Uses the plan you already have | Pay-per-use API billing, or another subscription |
| Where the answer appears | In place, or in a real ChatGPT / Claude chat you can continue | In place only |
| Price | Free and open source (MIT) | Often paid |

> macOS also has **Apple Writing Tools** (right-click → Writing Tools) if your Mac supports Apple Intelligence. Bonmot doesn't need Apple Intelligence, uses the ChatGPT or Claude model you already rely on, and lets you write your own prompt.

## What it does

| Shortcut | Action |
|---|---|
| **⌃⌥⌘R** | **Rephrase in Place**: rewrites the selected text where it is (about 5 s) |
| **⌃⌥⌘T** | **Translate in Place**: French ⇄ English by default, or any language you pick |
| **⌃⌥⌘C** | **Rephrase in Claude**: opens a new Claude chat with your text and the prompt ready to send |
| **⌃⌥⌘G** | **Rephrase in ChatGPT**: the same in the ChatGPT app |

With ⌃⌥⌘C and ⌃⌥⌘G, once the answer is finished Bonmot **copies it to your clipboard** for you. Press ⌘V to paste. You can turn this off in the menu.

They work in every app: right-click → **Services**, the shortcuts, or the pen nib in your menu bar, which also reminds you of the shortcuts.

**Tune the prompt** in the menu bar → **Prompt…**: pick a style (Natural, Professional, Friendly, Shorter, Fix mistakes only), edit it, or describe what you want ("more formal, for client emails") and click **Write it for me**. **Try it** on a sample before saving.

<p align="center"><img src="docs/prompt-window.png" width="520" alt="Prompt window"></p>

## Requirements

- macOS 13 Ventura or later (Apple silicon or Intel)
- The **[ChatGPT app](https://chatgpt.com/download)**, signed in, for Rephrase / Translate in Place and ⌃⌥⌘G
- The **[Claude app](https://claude.ai/download)** for ⌃⌥⌘C (optional)

## Install

**Download:** get the latest `Bonmot-<version>.zip` from [Releases](../../releases), unzip it, move **Bonmot** to Applications and open it.

**Or build from source** (needs Xcode or the Command Line Tools):

```bash
git clone https://github.com/Ashernor/bonmot.git
cd bonmot
./install.sh
```

On first launch Bonmot adds its shortcuts, starts at login, and shows a short guide. Bonmot asks for **Accessibility** permission. It needs it to copy the answer from the ChatGPT / Claude app and to run actions from the menu bar. The keyboard shortcuts work without it.

If a shortcut does nothing, check **System Settings → Keyboard → Keyboard Shortcuts → Services → Text**. You can change the keys there too.

**Uninstall:** `./install.sh --uninstall`, or quit Bonmot, delete the app and the `Bonmot - …` items in `~/Library/Services`.

## How it works

- **In place**: Bonmot sends your text to the **ChatGPT app's built-in command-line tool** (Codex, included in the ChatGPT app), which uses your ChatGPT sign-in. The answer replaces your selection. If anything fails, your text is left untouched.
- **In Claude / ChatGPT**: Bonmot opens the app with a link (`claude://…`, `codex://…`) that fills in a new chat. You read the answer there and can keep chatting. When the answer is done, Bonmot presses that answer's own **Copy** button through macOS Accessibility, but only in the chat holding its prompt.
- Everything else is plain macOS: Services (Automator Quick Actions) for the shortcuts, and a small Swift menu bar app.

Settings live in `~/.config/bonmot/` (`prompt.txt`, `translate-to.txt`, and `config` for advanced options such as the model, or using your Claude subscription through [Claude Code](https://claude.com/claude-code) for in-place rewrites).

## Privacy

Your text goes only to the ChatGPT or Claude app you choose, under that app's own terms. Bonmot has no server, no analytics, and stores nothing but your settings.

## Caveats

The links and the ChatGPT command-line tool Bonmot relies on are not official, documented integrations. A ChatGPT or Claude app update may break them. Please [open an issue](../../issues) if something stops working.

Bonmot is an independent project. It is not affiliated with, endorsed by or sponsored by OpenAI or Anthropic. ChatGPT and Claude are trademarks of their owners.

## Development

```bash
./build.sh     # → build/Bonmot.app (universal)
./install.sh   # build + install to ~/Applications + launch
./release.sh   # Developer ID signing + notarization → dist/Bonmot-<version>.zip (see the script header)
```

Code: `app/main.swift` (menu bar app, Prompt window, Services installer, answer copier), `app/bonmot.sh` (talks to the apps), `app/Drawing.swift` + `tools/make-icon.swift` (icons).

## License

[MIT](LICENSE)
