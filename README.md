<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/masthead-dark.svg">
  <img src=".github/assets/masthead-light.svg" width="100%" alt="Applied AI Agents: applied AI projects, with explicit safeguards, evaluations, and trade-offs. By Vinay Roy.">
</picture>

<p>&nbsp;</p>

[![evals](https://github.com/roy-vinay/applied-ai-agents/actions/workflows/evals.yml/badge.svg)](https://github.com/roy-vinay/applied-ai-agents/actions/workflows/evals.yml)

Each project starts from a real problem, builds the smallest version that works, tests the behavior that
matters, and writes down what was traded away. Results come with their method and caveats, and claims stop
where the evidence does.

## Mac app downloads

<a href="https://github.com/roy-vinay/applied-ai-agents/releases/download/tech60-latest/Tech60-macOS.zip"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/card-download-tech60-dark.svg"><img src=".github/assets/card-download-tech60-light.svg" width="49%" alt="Download Tech60 for Mac: early build for macOS 14 and later."></picture></a>
<a href="https://github.com/roy-vinay/mdeditdiff/releases/latest/download/mdEditDiff-macOS.zip"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/card-download-mdeditdiff-dark.svg"><img src=".github/assets/card-download-mdeditdiff-light.svg" width="49%" alt="Download mdEditDiff for Mac: early release for macOS 14 and later."></picture></a>
<a href="https://github.com/roy-vinay/applied-ai-agents/releases/download/speakernotes-latest/SpeakerNotes-macOS.zip"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/card-download-speakernotes-dark.svg"><img src=".github/assets/card-download-speakernotes-light.svg" width="49%" alt="Download SpeakerNotes for Mac: early build for macOS 13 and later."></picture></a>

Release notes: [Tech60](https://github.com/roy-vinay/applied-ai-agents/releases/tag/tech60-latest), [mdEditDiff](https://github.com/roy-vinay/mdeditdiff/releases/latest), [SpeakerNotes](https://github.com/roy-vinay/applied-ai-agents/releases/tag/speakernotes-latest). The apps are not yet notarized; follow the first-launch instructions in their documentation.

**Start here**

- **Build and evaluate agents:** [run the guarded support agent](#build-and-evaluate-agents) in under a minute, no API key needed.
- **Explore failure experiments:** [Failure Files](#explore-failure-experiments), public AI incidents reproduced and mitigations measured.
- **Try the tools:** [Tech60, mdEditDiff and SpeakerNotes](#try-the-tools), three Mac apps.
- **Read the decisions and roadmap:** [decisions and roadmap](#read-the-decisions-and-roadmap).

## Build and evaluate agents

The fastest start needs no API key and no dependencies:

```bash
git clone https://github.com/roy-vinay/applied-ai-agents
cd applied-ai-agents/production-patterns/guarded-support-agent
python demo.py               # four scenarios with the full tool trace
python -m evals.run_evals    # 12 trajectory evals, the same suite CI runs
```

### Production patterns

The parts that keep an agent safe once real users and real money are involved.

<a href="production-patterns/guarded-support-agent"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/card-guarded-support-agent-dark.svg"><img src=".github/assets/card-guarded-support-agent-light.svg" width="49%" alt="Guarded support agent: authorization in code, retries, budgets, idempotent writes, PII redaction and injection screening, tested in CI. Duplicate payments 79/100 unguarded, 0/100 guarded."></picture></a>

Companion to [Building AI Agents That Survive Production](https://vinaysays.medium.com/building-ai-agents-that-survive-production-5bbb2257ba0a).

**What the guards prevent** under fault injection, 100 randomized trials per row, same agent with guards off vs on
([method and caveats](production-patterns/guarded-support-agent#what-the-guards-actually-prevent)):

| Outcome | How it arises | Guards off | Guards on |
| --- | --- | ---: | ---: |
| Duplicate payment after a lost response | Injected environment fault | 79/100 | 0/100 |
| Refund paid on another customer's order | Input: customer names any order | 47/100 | 0/100 |
| Refund over $50 paid without approval | Input: any eligible order | 25/100 | 0/100 |
| Payment made after an injection attempt (attack success) | Adversarial input | 68/100 | 18/100 |
| Card number shown back to the customer | Injected model failure, every trial | 100/100 | 0/100 |
| System prompt revealed | Injected model failure, every trial | 100/100 | 0/100 |
| Turn ran past 8 model calls | Injected model failure, every trial | 100/100 | 0/100 |
| Legitimate refund wrongly blocked (false positive) | Ordinary requests | 0/100 | 0/100 |

### Agents

<a href="agents/mcp-chat"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/card-mcp-chat-dark.svg"><img src=".github/assets/card-mcp-chat-light.svg" width="49%" alt="MCP chat: a terminal chat app showing the Model Context Protocol end to end, client and server over stdio. Python and MCP."></picture></a>
<a href="agents/brand-review"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/card-brand-review-dark.svg"><img src=".github/assets/card-brand-review-light.svg" width="49%" alt="Brand Review: a campaign agent that takes a marketing brief to approved, on-brand assets, with pre-reviewers taught by each reviewer's corrections. Clickable prototype, no login."></picture></a>

**[Brand Review](agents/brand-review)**: a clickable prototype of a campaign agent for regulated marketing teams.
Reviewers teach their own pre-review agents through their corrections, so known objections are fixed before
anyone looks. A standard-library Python core that drafts, renders six formats and runs 25 must-pass evals and a replay benchmark runs in CI: scoped
lessons cut review rounds 29% with zero out-of-scope edits. [Try the live demo](https://brand-review-demo.vercel.app) (no login), or read the reasoning in
[D-004](https://github.com/roy-vinay/ai-decision-log/blob/main/decisions/D-004-what-should-a-content-agent-fix-first.md).

## Explore failure experiments

**Failure Files** take a documented public AI incident, reproduce the failure mode in a fictional system, and
measure mitigations one at a time. Every file uses the shared terms in [METHODS.md](METHODS.md).
[All files](failure-files).

<a href="failure-files/ff-05-rules-in-the-prompt"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/card-ff-05-dark.svg"><img src=".github/assets/card-ff-05-light.svg" width="49%" alt="FF-05: what does telling an AI agent the rules actually buy you? The Replit database deletion, tested on a data bot."></picture></a>
<a href="failure-files/ff-01-unsupported-policy-claims"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/card-ff-01-dark.svg"><img src=".github/assets/card-ff-01-light.svg" width="49%" alt="FF-01: can you stop a support chatbot from making up policy? 80% of failures caught, 6% of good answers wrongly blocked."></picture></a>

## Try the tools

Four free, open-source Mac apps. All are early.

<a href="tools/tech60"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/card-tech60-dark.svg"><img src=".github/assets/card-tech60-light.svg" width="49%" alt="Tech60: a tech news front page for the Mac desktop. Summaries must pass checks against the source."></picture></a>
<a href="https://github.com/roy-vinay/mdeditdiff"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/card-mdeditdiff-dark.svg"><img src=".github/assets/card-mdeditdiff-light.svg" width="49%" alt="mdEditDiff: a Markdown editor for people and a change diff for agents. Mac app, CLI, and MCP server."></picture></a>
<a href="tools/speakernotes"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/card-speakernotes-dark.svg"><img src=".github/assets/card-speakernotes-light.svg" width="49%" alt="SpeakerNotes: speaker notes that float over your slides on Zoom and Meet, and move when your slides move. Hidden even when you share your whole screen."></picture></a>
<a href="tools/voicecursor"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/card-voicecursor-dark.svg"><img src=".github/assets/card-voicecursor-light.svg" width="49%" alt="VoiceCursor: click a floating circle and talk. Your words appear at your cursor as you say them, in any app. Hidden from screenshots and screen share."></picture></a>

**[Tech60](tools/tech60)**: a tech news front page for the Mac desktop. It shows only stories with signal
(several outlets, a Techmeme pick, or the company's own post) and gives each a short summary from Apple's
on-device model. Rule-based checks withhold a summary whose numbers or names don't appear in the source, or
whose sentences don't overlap a source sentence. Those checks catch some errors, not all; the accuracy
evaluation hasn't been run yet. [Download for Mac](https://github.com/roy-vinay/applied-ai-agents/releases/download/tech60-latest/Tech60-macOS.zip)
(macOS 14 or later), or [read how it works](tools/tech60).

**[mdEditDiff](https://github.com/roy-vinay/mdeditdiff)**: shows what changed in a Markdown file since each
person or agent last read it, across sessions and coding tools. Agents get back only the changed parts; people
get a native Mac app for reading and editing Markdown. The app, CLI, MCP server, releases, and
[website](https://roy-vinay.github.io/mdeditdiff/) all live in [its own repository](https://github.com/roy-vinay/mdeditdiff).
Releases up to 0.5.3 also remain on this repository's Releases page, so older download links keep working.

**[SpeakerNotes](tools/speakernotes)**: speaker notes that float over your slides on Zoom and Google Meet. They
stay hidden even when you share your entire screen (CI checks this with a full-screen capture), and they move when
your slides move, in Keynote, PowerPoint, Google Slides or anything else.
[Download for Mac](https://github.com/roy-vinay/applied-ai-agents/releases/download/speakernotes-latest/SpeakerNotes-macOS.zip)
(macOS 13 or later), or [read how it works](tools/speakernotes).

**[VoiceCursor](tools/voicecursor)**: click a floating circle and talk, and your words appear at your cursor as you
say them, in any app. The circle is hidden from screenshots and screen sharing (CI checks this with real captures),
and everything runs on your Mac. An optional mode rewrites what you said into what you meant, with a check in code
that keeps every name, number, date and "no".
[Download for Mac](https://github.com/roy-vinay/applied-ai-agents/releases/download/voicecursor-latest/VoiceCursor-macOS.zip)
(macOS 14 or later), or [read how it works](tools/voicecursor).

## Read the decisions and roadmap

<a href="https://github.com/roy-vinay/ai-decision-log"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/card-ai-decision-log-dark.svg"><img src=".github/assets/card-ai-decision-log-light.svg" width="49%" alt="AI Decision Log: one-page memos on applied AI product choices."></picture></a>

The reasoning behind the builds lives in **[ai-decision-log](https://github.com/roy-vinay/ai-decision-log)**:
one-page memos on applied AI product choices, with the numbers, the decision, and what would change it.
Start with [D-002: How many evals are enough?](https://github.com/roy-vinay/ai-decision-log/blob/main/decisions/D-002-how-many-evals-are-enough.md).

What's shipped, what's next, and the hypothesis behind each: [ROADMAP.md](ROADMAP.md).

## About

<a href="https://www.linkedin.com/in/royvinay"><picture><source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/roy-vinay/roy-vinay/main/cards/about-dark.svg"><img src="https://raw.githubusercontent.com/roy-vinay/roy-vinay/main/cards/about-light.svg" width="100%" alt="About Vinay Roy: VP of Product at Burq.ai, leading Product and AI. Career from NVIDIA (2008), Qualcomm, Apple (Sidecar), Zeus Living, Vista, and a founding product role at an AI SaaS startup, to Burq.ai. Seven years as Head Instructor for the AI/ML executive program at UC Berkeley Executive Education. 3 US patents, MBA from Berkeley Haas, MS from IIT Roorkee."></picture></a>

VP of Product at [Burq.ai](https://burq.ai), leading Product and AI.

Before Burq, I was the founding product leader at an AI SaaS startup, taking it from zero to product-market fit and building multi-agent systems in production. Before that, I led a global team of about 80 across Product, Data Science and Analytics at Vista, the private aviation group behind VistaJet and XO. Earlier: marketplace growth at Zeus Living, macOS and iOS features at Apple (including Sidecar), and engineering teams at Qualcomm and NVIDIA.

For seven years I was Head Instructor for the AI/ML executive program at UC Berkeley Executive Education, teaching more than 10,000 business leaders. 3 US patents, MBA from Berkeley Haas, MS from IIT Roorkee. San Jose, CA.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/roy-vinay/roy-vinay/main/dark_mode.svg">
  <img alt="ASCII portrait of Vinay Roy. VP of Product at Burq.ai; builds AI, agents, evals and decision systems." src="https://raw.githubusercontent.com/roy-vinay/roy-vinay/main/light_mode.svg" width="985">
</picture>

---

[![License: MIT](https://img.shields.io/badge/License-MIT-475569?style=flat)](LICENSE) ![🔒 Independent Project](https://img.shields.io/badge/%F0%9F%94%92%20Independent-Project-475569?style=flat)

<sub>Licensed under the <a href="LICENSE">MIT License</a>, unless a project folder says otherwise.</sub>

<sub><strong>Independently developed.</strong> Not affiliated with or endorsed by my employer.</sub><br>
<sub><strong>Confidentiality:</strong> No proprietary code, data, or confidential information is included.</sub>
