# Manual installation · Leonida Exchange 1.4.2

For Darner use the full Windows installer and the root darner.exe. It selects VISE 1.2.1 under native. Recovery is limited to export on this experimental route. Keep a pre-upgrade story backup with your runner, history and cache. Back up before using targets above 95%.

For an existing compatible Windows x64 VISE installation. Close the game and launcher. Back up the runner, profile, LeonidaExchange.history and its cache together. Use the full installer if upgrading a legacy script, if another loader owns XInput, or if you need automatic migration or a Vodka adapter.

1. Locate the directory of the **runner executable** used by the launcher. Check its recent vise.log for profile 1.0.2.1 and working GameUI v1. The plugin needs host ABI 1.11 or compatible later minor. VISE 1.2.1 is the reference. A newer compatible core uses public UI calls only.
2. Check for scripts/leonida_exchange.luau or a second copy of the plugin. Resolve duplicates with the full installer first. Never overwrite an unrelated file.
3. For the manual ZIP, copy the plugins, LeonidaExchange and scripts directories directly into the runner folder. For the full package, extract the Windows ZIP and copy only the files below from its Leonida-Exchange folder into the runner folder. Keep documentation and license notices with the distribution.

| Destination | Source inside the Windows ZIP |
| --- | --- |
| plugins/ | runtime/plugins/LeonidaExchange.asi |
| LeonidaExchange/ | scripts/leonida_exchange.luau, tools/Leonida-Recover.exe and the complete scripts/lib/ folder |
| scripts/leonida_exchange/ | scripts/leonida_exchange/icon.png |

4. Compare files with payload.sha256. Start Story Mode and check the latest bootstrap in vise.log, then look for the 1.4.2 load entry, tile registration and the Market icon. Verify the portfolio before trading.

This manual procedure does not install the VISE runtime, adapter, setup journal, conflict checks, installer-time save repair or diagnostic executable. The Windows background recovery worker remains available for eligible slots. To opt out, create an empty LeonidaExchange/disable-auto-recovery.txt. Use the Windows installer for Diagnose.cmd, Recover.cmd and managed removal. To undo a manual installation, remove only files matching the supplied inventory and restore your own backups. Never delete the shared plugins or scripts directories.

## Launcher integration

Match the stable tag vX.Y.Z and **only** Leonida-Exchange-X.Y.Z-win64.zip for automated Windows installation. Check the release asset SHA-256, extract into a fresh directory and run Windows PowerShell 5.1 x64 with Install.ps1 -Runner "path\to\runner.exe" -CheckOnly, then repeat without -CheckOnly after reviewing the result. Leave -ConfirmReplacement off by default. The GUI offers repair separately. Pass -AutoRepair only with the player's consent and the launcher closed. Track the actual changes, including the recovery helper and any build-specific adapter. Preserve shared VISE, backups, user settings and history.

Credit [Leonida Exchange by Geovannisz](https://github.com/Geovannisz/leonida-exchange). Keep the official content, LICENSE, [the legacy MIT notice](../LICENSE-MIT) and third-party notices intact. Free redistribution, bundling, installation and updates need no individual approval.
