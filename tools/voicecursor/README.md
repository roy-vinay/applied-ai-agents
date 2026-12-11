# VoiceCursor

**Say what you mean. It writes what you meant.**

Put your cursor anywhere you can type: Mail, Slack, a doc, a browser. Click the floating **VoiceCursor logo** and
talk it through, messy and out of order: *"reply to Priya, thanks for the deck, slide 4 numbers look off, can we talk
Thursday at 3, keep it short."* Click the logo again, and VoiceCursor writes the message you meant, in your own style and in the
right tone for the app. You see it first. Click **Insert** and it's typed right at your cursor.

Everything runs on your Mac. No account, no subscription, and nothing you say or write leaves the computer.
Free and MIT-licensed.

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/roy-vinay/applied-ai-agents/main/tools/voicecursor/install.sh | bash
```

Or [download the zip](https://github.com/roy-vinay/applied-ai-agents/releases/download/voicecursor-latest/VoiceCursor-macOS.zip),
open it, and move VoiceCursor.app to Applications. It isn't notarized yet: the first time, right-click it and choose Open.

On first launch, allow **Accessibility** (to read the text field and insert text), the **microphone** and **speech
recognition**. If speech recognition says there's no on-device model, turn on Dictation in System Settings >
Keyboard once so macOS downloads it.

**Needs:** macOS 14 or later. Intent mode needs macOS 26 with Apple Intelligence on; without it, VoiceCursor still
works in Literal mode.

## Using it

The logo floats above every window. **Drag it** wherever you like; it stays there. It never takes focus, so your
cursor stays exactly where you left it.

1. Click in the field where you want the text.
2. Click the logo. It glows red while it listens.
3. Say what you want to write. Click the logo again (or **Done**).
4. Read the draft, then click a button:

| Button | What it does |
| --- | --- |
| Insert | Types the draft at your cursor |
| Change it | Listens again for a change: "warmer", "drop the last line", "make it 4 instead" |
| My exact words | Switches to Literal mode: what you said, cleaned up |
| Discard | Throws it away |

Right-click the logo for Settings, or to move it back to the side of the screen. An orange dot on the logo means
Accessibility isn't on yet: without it macOS won't let VoiceCursor type into other apps, so it copies the text and
asks you to press ⌘V instead.

VoiceCursor never sends anything. It types the text; you press send.

## How it keeps your facts

Wording is free to change. Facts are not. Before a draft can be inserted, a check in code (no model) makes sure:

- every name, number, time, day, month and dictionary term you said is still there, and AM didn't become PM;
- a "no" you said is still a no;
- the draft didn't add a number, day or name that isn't in what you said or the text around your cursor.

Self-corrections count: "at 2, actually 3" means 3. If the check fails, the panel says what changed
("3 is missing; Added a number: 4") and Insert is turned off. Click Change it to try again, or My exact words.

If you have [Ollama](https://ollama.com) with `qwen3:8b`, VoiceCursor also asks it whether the draft added a claim,
reason or promise you didn't make. That's optional, and it runs on your Mac too.

## Your writing style

Open **Settings** from the menu bar and add writing of your own: a folder of .txt, .md or exported .eml files, or
pasted text. VoiceCursor learns your greetings, sign-offs, sentence length and habits from it, and shows the model a
few of your own passages each time. It never watches what you type. The profile is one file in
`~/Library/Application Support/VoiceCursor`, and **Forget my style** deletes it.

## Dictionary

One entry per line in Settings: a name or term (`Burq`), or a fix for something the recognizer mishears
(`burke => Burq`). Terms help recognition, get spelled right, and are locked in every draft.

## Where it starts in Literal mode

Code editors and terminals start in Literal mode, because there your exact words matter more than a rewrite.
Click Write what I meant to get a draft anyway.

## Not in 0.1 yet

Rewriting selected text, Select and Summarize, a scratchpad, snippets, languages beyond the one your Mac's
dictation uses, and learning from edits you make after inserting. See the
[PRD](https://github.com/roy-vinay/github-product-specs/blob/main/voicedraft-prd.md) for the order.

## Build from source

```bash
cd tools/voicecursor
swift test
./scripts/build-app.sh     # build/VoiceCursor.app
./build/VoiceCursor.app/Contents/MacOS/VoiceCursor --check "offer Tuesday at 3" "Does Tuesday at 4 work?"
```
