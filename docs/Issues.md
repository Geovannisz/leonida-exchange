# Reporting issues

[Search existing reports](https://github.com/Geovannisz/leonida-exchange/issues?q=is%3Aissue) · [Start a new issue](https://github.com/Geovannisz/leonida-exchange/issues/new/choose) · [Troubleshooting](../README.md#troubleshooting)

You can report a problem in your own words, in the language you are most comfortable using. No coding knowledge or CLA acceptance is needed. If you do not know a version or cannot reproduce a problem safely, say so.

## Before opening a report

1. Search open and closed issues for the symptom and runner. If you found the same problem, add what is different about your setup or the steps that trigger it.
2. For a new problem, choose one form and give it a short, searchable title. **Phone shows the keypad after visiting an ATM on LMB** is more useful than **App broken**.
3. Keep unrelated problems in separate issues. If a fix stopped working in a later release, open a new report and link the earlier issue.

Check the [installation manual](Manual.md), [Linux notes](Linux.md) or [Trading Desk guide](Trading-Desk.md) if relevant. You can report an issue even if you have not tried a workaround.

## What helps most

Start with the last thing that worked. List the actions in order, what you expected and what happened. Mention whether it happens every time, occasionally or only once. Include the LX version, runner and version, VISE version, platform and any relevant mods. The launcher and the runner can have different names.

| Symptom | Useful details |
| --- | --- |
| Install, update or missing icon | Download source, installation method, selected executable filename, exact error and whether other VISE mods load. |
| Keypad, blank screen or repeating intro | First app opened after loading a save, order of apps or native screens, whether the phone closed, and what happens on reopening. |
| Controller or keyboard | Device model, connection, affected button and screen, whether other controls still work, and any remapping software. |
| Trade, balance or dividend | Ticker, buy/sell direction, quantity, leverage, order status and before/after amounts. Note reserved funds and any other banking mod. |
| Save or migration | Previous and current versions, last successful load, any downgrade, and whether the underlying game save still loads. |
| Crash or performance | Last visible action, approximate time, whether only LX or the game stopped, and how often it occurs. |
| Translation or layout | Game language, screen, exact wording, suggested correction and a cropped image if helpful. |

**Protect your progress.** If money or progress appears to be missing, stop repeating the action. Preserve your save and matching LeonidaExchange history and cache before changing versions. Avoid testing a downgrade on your only copy.

## Example report

> **Phone shows the keypad after using an ATM**
>
> LX 1.4.1, LMB 0.9.1, VISE 1.2.0, Windows. LX is my only custom phone app.
>
> 1. Load a save and open LX. The market appears normally.
> 2. Close LX, use an ATM and return to the phone.
> 3. Open LX again. I expected the market but got the passcode keypad.
>
> Using the ATM before opening LX for the first time worked. I do not know whether a transaction is required. I no longer have the log.

That last comparison helps isolate the trigger. An explanation of the underlying code is optional.

## Diagnostics and privacy

On Windows, run **Diagnose.cmd** from the extracted package and select the runner you actually use. Save the report, review it and share only relevant excerpts. If the issue just happened, preserve the relevant lines from `vise.log` before restarting. Look for `[LX]` and nearby warnings. On builds with the F6 phone diagnostic, press F6 once while the problem is visible and look for `[LX] F6 phone state`. Older builds may not have this shortcut.

GitHub issues are public. Remove personal paths, account identifiers, private messages, tokens and other secrets. Crop images and check attachments before posting. Keep raw logs, full saves, dumps, executables and game files private. Never run scripts from an issue comment just to collect evidence.

## Sensitive reports

For a suspected security vulnerability, ask the maintainer for a private channel without posting sensitive details. Revoke any exposed credentials promptly.

## After filing

Keep follow-ups in the same thread. If asked to test, use a backup and report the exact build, steps and result. If a release resolves the problem, mention which version worked. A proposed fix may still need in-game confirmation.

For feature ideas, explain the player problem, give one example and describe the outcome you would like. For patches or original assets, see [Contributing](../CONTRIBUTING.md).
