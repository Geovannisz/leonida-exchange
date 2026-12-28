# Contributing to Leonida Exchange

You can help by narrowing down a bug, improving a translation, fixing a guide or submitting a change. A good reproduction can be as useful as a patch.

[Report an issue](docs/Issues.md) · [Open a pull request](https://github.com/Geovannisz/leonida-exchange/compare) · [Read the CLA](CLA.md)

## Choose where to start

| What you have | Where to go |
| --- | --- |
| A crash, missing icon, unexpected balance or compatibility problem | Follow the [issue guide](docs/Issues.md). Include the last action that worked. |
| A question or feature idea | [Open an issue](https://github.com/Geovannisz/leonida-exchange/issues/new/choose). Describe the problem you want to solve. |
| A small, self-contained fix | Open a focused pull request. You can skip the preliminary issue. |
| A new integration, save format, trading rule or major UI change | Discuss the player experience and compatibility tradeoffs in an issue first. |
| A security concern | Follow the [private reporting guidance](docs/Issues.md#sensitive-reports). |

## Before submitting work

**By submitting a contribution for inclusion, you acknowledge that you have read and agree to the [Individual Contributor License Agreement v1.1](CLA.md).** No signature, checkbox or separate comment is required. The agreement applies prospectively. Pull requests already open when v1.1 was published retain their previous procedure.

You keep ownership of your original work and authorize Geovannisz to adapt, distribute and relicense it for the project. Contributions are voluntary and unpaid. They carry no entitlement to donations, revenue or project decisions. Incorporated work receives credit under the agreement. Ordinary bug reports, questions and suggestions are outside the CLA.

The [Community License](LICENSE) covers distribution of the mod. Keep existing notices intact. Identify third-party material, its author, source, version, license and restrictions. For generated glyphs, identify each font by name and version and link to its license. List any exclusions when submitting. If you lack permission to share an asset, describe the idea without uploading it.

## Prepare a focused change

This repository hosts public documentation and distribution files. Development and packaging happen separately. You can contribute without building the entire mod.

1. Start from the current public branch for documentation or from the [exact release](https://github.com/Geovannisz/leonida-exchange/releases) you tested for packaged files. Include the tag and platform.
2. Keep one purpose per PR. Separate unrelated translations, banking changes and rendering fixes so each can be evaluated independently.
3. For release-only files, include a focused diff against the original file. Avoid importing the full ZIP, generated binaries, game assets, saves or machine-specific configuration. For a single text file, `git diff --no-index -- original.luau modified.luau` produces a reviewable diff. State the intended path in the PR.
4. Follow nearby naming and formatting. Keep edits to generated files reproducible by identifying the source or generator. Explain any required dependency or change in compatibility.
5. Describe the behavior before and after your change, link related issues and record the tests you actually ran. Flag anything still untested.

## Test what changed

Pick only the rows that apply. Use a backed-up test profile for anything that writes game data.

| Area | Checks that help review |
| --- | --- |
| Phone and controls | Open LX first and after another app. Close, reopen and repeat. Include the exact input device, button and runner. |
| Trading and banking | Check successful and rejected orders, cancellation and reload. Account for balances, holdings and pending amounts. Simulate interrupted requests off-game where possible. |
| Saves and migration | Try a fresh profile and a copy from the previous version. State whether going back to the older version is supported. |
| Installers and runners | Check discovery, clean install, repeat install and removal in an isolated folder. Verify unrelated mods and user data survive. |
| Languages and UI | Include the locale, screen and original text. Preserve placeholders, ticker symbols and internal IDs. Check clipping, special characters and fallback text. |
| Documentation | Preview Markdown, follow links and verify commands against the release you describe. |

Separate automated tests, simulations and in-game observations. Screenshots are useful for visual changes. A short written example works too.

## Review and credit

The maintainer may request a smaller change, ask for a specific test, adapt selected parts in the development tree or decline a proposal. A closed PR may have supplied work that ships separately. Check the review discussion and [changelog](CHANGELOG.md) for the outcome.

Please keep feedback specific and respectful. Use the existing thread for follow-ups, and mention the public name you prefer if it differs from your GitHub handle.
