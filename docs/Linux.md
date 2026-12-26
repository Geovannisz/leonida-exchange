# 🐧 Linux · Experimental

Both paths need more gameplay testing. Back up your files and close the game and launcher. Use Python 3.11+. Run **one** of these commands.

- Online, run `sh Leonida-Setup.sh` to check the latest published release and verify its download.
- Offline, extract the complete Linux ZIP and run `python3 -IB setup.py` inside the extracted folder.

Choose a port by name or number. Add `--list` to show options or `--language pt_BR` to override automatic detection. Supported codes are en, pt_BR, pt_PT, es_ES, es_MX, de, fr, it, pl, ru, ja, ko, zh_CN and zh_TW. Technical errors and some help text remain in English.

## PengVIn · native x86-64, read only

Select your configured mods directory, then enable Market Viewer in Mods. Open the phone and press F8. Press F8 again before closing the phone. While open, it can cover other 512 × 1024 surfaces. Use arrows to browse, Enter for charts, Tab for periods, I for dividends and N for news. No trading, live quotes, BuckMe access or save writes. The viewer starts with demo data. To remove, disable the module and move its folder out of mods.

To import a portfolio from an intact VISE slot copy, run `python3 tools/export.py /copy/v3073 .` inside the installed leonida-exchange folder. Keep portfolio.lx private. Move an existing export elsewhere before refreshing. The installer stores your locale in language.txt.

[Report results on Fluxer](https://fluxer.com/channels/1574511353316511744/1582249230783741953). Include distribution, runner version and steps. Keep personal data private.

## Wine, SteamOS and Proton

This package installs Windows x64 components beside a Windows runner. Use Python 3.11 or later and a POSIX shell. The installer runs offline without PowerShell, sudo or third-party Python modules. Wine or Proton is required for play. Installation tests on a temporary filesystem do not establish graphics, controller or save support in a running game.

## Find the executable

Extract the ZIP into a separate folder. Close all runners and launchers. Back up the prefix, saves, chart history and runner together. Use the terminal in the extracted Wine-Proton directory.

```sh
sh Install.sh --list
sh Install.sh --root "/mnt/Library/My ports" --list
sh Install.sh "/mnt/Library/My ports/bin/jaxe.exe" --dry-run
sh Install.sh "/mnt/Library/My ports/bin/jaxe.exe"
sh Install.sh "/mnt/Library/My ports/bin/jaxe.exe" --verify
sh Diagnose.sh "/mnt/Library/My ports/bin/jaxe.exe"
```

Without a path, choose a number or enter the actual executable. Detection checks Wine prefixes, Steam libraries, compatdata, Flatpak and selected launcher paths. Set WINEPREFIX to the active prefix or STEAM_COMPAT_DATA_PATH to the directory containing pfx. The executable may be outside the prefix. Use --root for other libraries. Make sure Flatpak has access to the selected location. The launcher, the game data folder and the runner may be three different directories.

Use a writable local directory. A filesystem must support locking, temporary files, atomic replacement and syncing. On NTFS mounts, check permissions, case aliases and mount options. If executable bits are lost, use sh Install.sh. Avoid links and duplicate names differing only in case. Existing configurations and unknown loaders are protected. For older or incomplete VISE installations, repair the runtime separately before retrying. Use --language pt_BR or another supported locale. Exit 0 indicates completion, 2 can indicate pending changes, cancellation or preserved files, and 1 indicates failure.

## Launch and verify

For Steam launch options with no existing DLL overrides, use the following line.

```sh
env WINEDLLOVERRIDES="xinput1_4=n,b" %command%
```

For Wine, replace %command% with the normal Wine command. If other overrides exist, merge the XInput entry into the existing list using a semicolon. Keep a single rule for XInput. The installer prints suggestions and leaves Steam settings, the registry, PengVIn run.sh and global overrides untouched. For a custom launch script set the variable for that invocation only. Start Story Mode, check the latest vise.log and open Market. To export just the filtered report, run python3 -IB linux/report.py "/path/to/runner-folder" en > Leonida-report.txt. Normal terminal output includes paths.

## Recovery and removal

The Wine installation disables the Windows background importer. Find save roots with ./Recover.sh --list. Export from a **copy** using ./Recover.sh "/copies/v3073" "/copies/verified.zip" --luau "/path/to/luau". This requires the Luau CLI and a new output filename. Use --salvage only for the supported short final page of an unused LX5 portfolio. The tool never imports a ZIP into a live prefix. Keep the original and check the account before resuming play.

Run sh Uninstall.sh "/path/to/runner.exe" to keep chart history. Add --remove-history only to discard shared history. Backups and the interrupted transaction journal are under Leonida-backups. Rerun the same operation after an interruption. Preserve that directory until recovery completes.

## Native ELF runners

The native Linux preload host lacks the required GameUI entry point. This applies to native PengVIn, Vesper and XMem configurations that use that host. An ELF executable cannot load the Windows plugin through LD_PRELOAD. Use a Windows PE runner under Wine or Proton for this experiment.
