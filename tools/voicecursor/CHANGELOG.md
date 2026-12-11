# Changelog

## 0.9.1 (December 2026)

- After the circle goes grey, text already in the field is never retyped. Only a last word or two caught after your click is added at the end, within a second.
- Fixed words running together where the transcriber's pieces met.

## 0.9.0 (December 2026)

- Only you see it: the circle and its notes are left out of screenshots, screen recordings and screen sharing. CI checks this with real screen captures.
- Instant start: the speech model loads when the app opens, so a click turns the circle red right away. Audio from the moment you click is kept, so no first word is lost.
- Instant stop: the circle goes grey the moment you click. The last words are firmed up in the background.
- Speech language in Settings: English (India) for English with Hindi words mixed in, Hindi in Devanagari, or US and UK English.
- Permissions survive updates: the installer signs VoiceCursor with a certificate it creates once on your Mac, so Accessibility and the microphone stay allowed. You turn them on once.

## 0.8.0 (December 2026)

- What you see while talking is what you keep. Stopping no longer deletes and retypes the text; only the last words change if the transcriber firms them up.
- Rewriting into "what I meant" after you stop is now a setting (off by default).

## 0.7.0 (December 2026)

- Less lag while you talk. The transcriber now favors speed, so each word comes as you say it.
- Typing never falls behind: when the transcript changes faster than it can be typed, it skips to the newest version instead of replaying every one, and keystrokes go out about twice as fast.
- The microphone hands audio to the transcriber four times as often.

## 0.6.0 (December 2026)

- Types while you talk. Your words appear at the cursor as you say them, and fix themselves as the transcriber firms them up.
- When you click to stop, those words turn into the message you meant right there in the field, rewritten in place as the draft is written. Nothing appears somewhere else first.
- Cancel removes the live words.

## 0.5.0 (December 2026)

- Types in place, as it writes. The draft streams into your text field a few words at a time, like a chat reply, instead of appearing all at once after a pause.
- Real keystrokes instead of the clipboard, so your clipboard is left alone. In chat apps, new lines are typed as Shift+Return so nothing is sent early.
- If the finished draft changed one of your facts, it's taken back and your own words are typed instead, with a note by the logo.

## 0.4.0 (December 2026)

- Hears you much better: on macOS 26 it uses Apple's newer on-device transcriber (SpeechAnalyzer), built for long, natural speech. It downloads its model the first time, if needed. Older macOS keeps the dictation recognizer.
- The last words are no longer cut off when you click to stop: it waits for the transcriber to finish.
- The logo is a simple circle with a microphone: grey when it isn't listening, red when it is. It turns red only once the microphone is really live, so you know when to start talking.

## 0.3.0 (December 2026)

- Types straight at your cursor. Click the logo, talk, click it again: the text appears where you were typing. No window, no buttons.
- The logo glows red while listening and spins while writing.
- If a draft changed one of your facts, your own words are typed instead, with a short note by the logo saying what changed.
- Want to see the draft first? Turn on "Show the draft before typing it" in Settings.

## 0.2.0 (December 2026)

- No more key combination. A floating VoiceCursor logo sits above every window: click it to talk, click again when you're done. Drag it anywhere; it remembers where. Right-click it for settings.
- The preview has buttons: Insert, Change it, My exact words, Discard. Nothing takes focus from your app, so the text is typed at your cursor.
- If Accessibility is off, macOS silently blocks typing into other apps. VoiceCursor now asks for it at launch, shows an orange dot on the logo until it's on, and if you insert without it, copies the text and tells you to press ⌘V.

## 0.1.0 (December 2026)

First build of the v0.1 scope in the PRD (v1.2):

- Hold Control+Option+Space anywhere you can type, talk, and let go.
- Intent mode: Apple Intelligence on this Mac writes what you meant, using the app you're in, the text around the cursor, and your writing style.
- Locked-fact check in code: names, numbers, times, days, months and "no"s must survive; added numbers, days and names are caught. A draft that fails is never inserted.
- Optional claim check with qwen3:8b through Ollama, when installed.
- Preview panel at the cursor: Return inserts, Tab switches to Literal mode (your words, cleaned up), Control+Option+Space asks for a change, Esc discards.
- Writing style from a folder or pasted text you choose. Personal dictionary.
