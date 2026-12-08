# eddie_bootstrap
Series of scripts to bootstrap new machines

## Mac apps & CLI tools

```bash
git clone https://github.com/ingeduardoromero/eddie_bootstrap.git
cd eddie_bootstrap
chmod +x setup.sh && ./setup.sh
```

- `Brewfile` lists every app and CLI tool (Homebrew formulae and casks). Dependencies are left out because Homebrew installs them on its own.
- `setup.sh` installs the Xcode Command Line Tools and Homebrew if they're missing, then runs `brew bundle`. It installs only what's missing, takes over apps already in /Applications (`--adopt`) and never upgrades anything (`--no-upgrade`). At the end it prints the few apps that need a manual install.

To refresh the Brewfile from the current machine later: `brew bundle dump --file=Brewfile --force`
