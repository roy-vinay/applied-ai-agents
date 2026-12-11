<picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/voicecursor-masthead-dark.svg"><img src="../../.github/assets/voicecursor-masthead-light.svg" width="100%" alt="VoiceCursor: talk, and it types at your cursor, live. Hidden from screenshots and screen sharing. Speech and writing stay on your Mac. Free for macOS 14 and later, MIT. By Vinay Roy."></picture>

<p align="center"><b>Click a floating circle and talk. Your words appear at your cursor as you say them, in any app.<br>Only you see the circle, and nothing you say leaves your Mac.</b></p>

<p>
<a href="https://github.com/roy-vinay/applied-ai-agents/releases/download/voicecursor-latest/VoiceCursor-macOS.zip"><picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/btn-voicecursor-download-dark.svg"><img src="../../.github/assets/btn-voicecursor-download-light.svg" width="49%" alt="Download for Mac: free for macOS 14 and later. Get VoiceCursor-macOS.zip"></picture></a>
<a href="#install"><picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/btn-voicecursor-install-dark.svg"><img src="../../.github/assets/btn-voicecursor-install-light.svg" width="49%" alt="One-line install: paste one command; updates keep your permissions"></picture></a>
</p>

<p align="center"><a href="#how">How it works</a> · <a href="#private">Private</a> · <a href="#facts">Intent mode</a> · <a href="#language">Languages</a> · <a href="#settings">Settings</a> · <a href="#install">Install</a> · <a href="#status">Status</a></p>

<a name="glance"></a>
<picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/voicecursor-sec-glance-dark.svg"><img src="../../.github/assets/voicecursor-sec-glance-light.svg" width="100%" alt="At a glance: what it does"></picture>

<p>
<a href="#how"><picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/voicecursor-glance-live-dark.svg"><img src="../../.github/assets/voicecursor-glance-live-light.svg" width="49%" alt="Types live: your words appear at the cursor as you say them, in any app. No window, no buttons."></picture></a>
<a href="#private"><picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/voicecursor-glance-private-dark.svg"><img src="../../.github/assets/voicecursor-glance-private-light.svg" width="49%" alt="Hidden from capture: the circle stays out of screenshots, recordings and screen sharing. Checked in CI on every change."></picture></a>
<a href="#private"><picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/voicecursor-glance-local-dark.svg"><img src="../../.github/assets/voicecursor-glance-local-light.svg" width="49%" alt="On your Mac only: Apple's on-device speech and Apple Intelligence. No account, no subscription."></picture></a>
<a href="#facts"><picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/voicecursor-glance-facts-dark.svg"><img src="../../.github/assets/voicecursor-glance-facts-light.svg" width="49%" alt="Keeps your facts: optional rewrite into what you meant; a check in code keeps every name, number, date and no."></picture></a>
<a href="#language"><picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/voicecursor-glance-language-dark.svg"><img src="../../.github/assets/voicecursor-glance-language-light.svg" width="49%" alt="English and Hindi: English (India) keeps Hindi words mixed into English, or write Hindi in Devanagari."></picture></a>
<a href="#install"><picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/voicecursor-glance-permissions-dark.svg"><img src="../../.github/assets/voicecursor-glance-permissions-light.svg" width="49%" alt="Permissions stay: the installer signs the app on your Mac, so updates keep Accessibility and the microphone."></picture></a>
</p>

<a name="how"></a>
<picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/voicecursor-sec-how-dark.svg"><img src="../../.github/assets/voicecursor-sec-how-light.svg" width="100%" alt="How it works: click, talk, click"></picture>

<picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/voicecursor-how-dark.svg"><img src="../../.github/assets/voicecursor-how-light.svg" width="100%" alt="Step 1: click where you want to write, then click the grey circle; it turns red when listening. Step 2: talk; your words appear at your cursor as you say them. Step 3: click again; it goes grey at once."></picture>

The circle floats above every window. Drag it wherever you like; it stays there. It never takes focus, so your cursor
stays exactly where you left it, and the words are typed as real keystrokes, so your clipboard is left alone. In chat
apps, new lines are typed as Shift+Return, so nothing is sent early. VoiceCursor never sends anything: it types, you
press send.

The speech model loads when the app opens, so a click turns the circle red right away, and audio from the moment you
click is kept. A click to stop turns it grey at once; if the transcriber catches one more word, it's added at the end.
Text already in the field is never retyped.

<a name="private"></a>
<picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/voicecursor-sec-private-dark.svg"><img src="../../.github/assets/voicecursor-sec-private-light.svg" width="100%" alt="Private by design: only you see the circle"></picture>

macOS lets an app mark a window as private to screen capture. VoiceCursor does that for the circle and its notes, so
they're left out of screenshots, screen recordings, and Zoom, Meet or Teams when you share your whole screen. CI
checks it on every change with real captures: the circle shows up when it's allowed to, and is missing otherwise.

Speech is turned into text by Apple's on-device transcriber, and drafts are written by Apple Intelligence on your Mac.
Nothing you say or write is uploaded, and there's no account.

<a name="facts"></a>
<picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/voicecursor-sec-facts-dark.svg"><img src="../../.github/assets/voicecursor-sec-facts-light.svg" width="100%" alt="Intent mode: write what you meant, keep your facts"></picture>

Turn on **When I stop, rewrite my words in place into what I meant** in Settings, and VoiceCursor turns what you
said, messy and out of order, into the message you meant: *"reply to Priya, thanks for the deck, slide 4 numbers look
off, can we talk Thursday at 3, keep it short"* becomes a short, polite reply in your style, in the right tone for
the app.

Wording is free to change. Facts are not. Before a draft is typed, a check in code (no model) makes sure:

- every name, number, time, day, month and dictionary term you said is still there, and AM didn't become PM;
- a "no" you said is still a no;
- the draft didn't add a number, day or name that isn't in what you said or the text around your cursor.

Self-corrections count: "at 2, actually 3" means 3. If a draft changes a fact, it isn't typed; your own words are,
with a short note by the circle saying what changed. With [Ollama](https://ollama.com) and `qwen3:8b` installed,
VoiceCursor also asks it whether the draft added a claim or promise you didn't make. That runs on your Mac too.

<a name="language"></a>
<picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/voicecursor-sec-language-dark.svg"><img src="../../.github/assets/voicecursor-sec-language-light.svg" width="100%" alt="Languages: English, Hindi, and both"></picture>

Pick a language in **Settings › Speech language**:

| Choice | What you get |
| --- | --- |
| English (India) | English, keeping Hindi words you mix into English sentences |
| Hindi | Everything written in Devanagari |
| English (US) or (UK) | Standard English |
| Automatic | Your Mac's language |

Apple's on-device speech models listen in one language at a time, so English (India) is the closest to Hinglish. If
macOS says it has no model for a language, add it under System Settings › Keyboard › Dictation.

<a name="settings"></a>
### Settings

Right-click the circle for **Settings**.

- **Your writing style:** add a folder of your own writing (.txt, .md or exported .eml) or pasted text. Drafts use
  your greetings, sign-offs and sentence length. VoiceCursor never watches what you type; the profile is one file in
  `~/Library/Application Support/VoiceCursor`, and **Forget my style** deletes it.
- **Dictionary:** one entry per line, a name or term (`Burq`) or a fix for a mishearing (`burke => Burq`). Terms are
  spelled right and locked in every draft.
- **Show the draft before typing it:** a preview with Insert, Change it, My exact words and Discard.

An orange dot on the circle means Accessibility isn't on yet. Without it macOS won't let VoiceCursor type into other
apps, so it copies the text and asks you to press ⌘V.

<a name="install"></a>
<picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/voicecursor-sec-install-dark.svg"><img src="../../.github/assets/voicecursor-sec-install-light.svg" width="100%" alt="Install and update"></picture>

```bash
curl -fsSL https://raw.githubusercontent.com/roy-vinay/applied-ai-agents/main/tools/voicecursor/install.sh | bash
```

Run it again any time to update. The first time, it creates a signing certificate on your Mac and asks for your
password once to trust it, then opens the Accessibility switch for you to turn on. After that, updates keep your
permissions. Or download **[VoiceCursor-macOS.zip](https://github.com/roy-vinay/applied-ai-agents/releases/download/voicecursor-latest/VoiceCursor-macOS.zip)**, double-click it, and move **VoiceCursor.app** to
Applications.

> [!IMPORTANT]
> The app isn't notarized yet. If you download the zip yourself, the first time, right-click it and choose **Open**.

**Needs:** macOS 14 or later. Live typing at its best and Intent mode need macOS 26 with Apple Intelligence.

<details>
<summary><b>Build it yourself</b></summary>

```bash
cd tools/voicecursor
swift test                        # locked-fact check, cleanup, style, prompts
./scripts/build-app.sh            # build/VoiceCursor.app
./build/VoiceCursor.app/Contents/MacOS/VoiceCursor --check "offer Tuesday at 3" "Does Tuesday at 4 work?"
```

Swift and AppKit, Swift Package Manager, no dependencies. To redraw the page art, run
`python3 tools/voicecursor/scripts/make_page_art.py .github/assets` from the repository root.
</details>

<a name="status"></a>
<picture><source media="(prefers-color-scheme: dark)" srcset="../../.github/assets/voicecursor-sec-status-dark.svg"><img src="../../.github/assets/voicecursor-sec-status-light.svg" width="100%" alt="Status: what works, and what's next"></picture>

Early and changing fast; see the [changelog](CHANGELOG.md). Next on the list: start and stop chimes, stopping on
silence, voice commands like "new line" and "scratch that", editing selected text by voice, and notarization. The plan
and the reasoning are in the [PRD](https://github.com/roy-vinay/github-product-specs/blob/main/voicedraft-prd.md).

MIT License · [Changelog](CHANGELOG.md)
