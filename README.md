# eddie_bootstrap
Series of scripts to bootstrap new machines

## Mac apps & CLI tools

```bash
git clone https://github.com/ingeduardoromero/eddie_bootstrap.git
cd eddie_bootstrap
chmod +x setup.sh && ./setup.sh
```

- `Brewfile` lists every app and CLI tool (Homebrew formulae and casks). Dependencies are left out because Homebrew installs them on its own.
- `setup.sh` installs the Xcode Command Line Tools and Homebrew if they're missing, then checks every CLI tool and app in the Brewfile first. It installs only what's missing (taking over apps already in /Applications with `--adopt`), updates outdated apps, and never upgrades CLI tools. Re-running it skips everything already in place. At the end it lists any manual installs this Mac still lacks.

To refresh the Brewfile from the current machine later: `brew bundle dump --file=Brewfile --force`
