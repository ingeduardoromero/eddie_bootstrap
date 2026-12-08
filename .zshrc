# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# Basic history behavior
export HISTFILE="${HOME}/.zsh_history"
export HISTSIZE=10000
export SAVEHIST=10000
setopt append_history share_history hist_ignore_all_dups inc_append_history extended_history

# Prompt and completion tuning
setopt auto_cd autopushd
autoload -Uz compinit
if [[ -n ${ZSH_COMPDUMP:-} ]]; then
  compinit -C
else
  compinit
fi

# Ensure Homebrew binaries come first when present
if [[ -d /opt/homebrew/bin ]]; then
  export PATH="/opt/homebrew/bin:${PATH}"
fi

# Load zinit if available and fall back gracefully when git is missing
export ZINIT_HOME="${HOME}/.local/share/zinit"
if [[ -r "${ZINIT_HOME}/zinit.git/zinit.zsh" ]]; then
  source "${ZINIT_HOME}/zinit.git/zinit.zsh"

  if command -v git >/dev/null 2>&1; then
    zinit light-mode for \
      zdharma-continuum/fast-syntax-highlighting \
      zsh-users/zsh-autosuggestions \
      zsh-users/zsh-history-substring-search

    zinit ice depth=1
    zinit light romkatv/powerlevel10k
  else
    if [[ -r "${HOME}/.local/share/powerlevel10k/powerlevel10k.zsh-theme" ]]; then
      source "${HOME}/.local/share/powerlevel10k/powerlevel10k.zsh-theme"
    fi
    print -P "%F{yellow}[zsh setup]%f git not detected; skipped zinit plugin installs."
  fi
else
  if [[ -r "${HOME}/.local/share/powerlevel10k/powerlevel10k.zsh-theme" ]]; then
    source "${HOME}/.local/share/powerlevel10k/powerlevel10k.zsh-theme"
  fi
  print -P "%F{yellow}[zsh setup]%f zinit not found at ${ZINIT_HOME}/zinit.git."
fi

# Use powerlevel10k config when available
[[ -r "${HOME}/.p10k.zsh" ]] && source "${HOME}/.p10k.zsh"

# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
eval "$(/opt/homebrew/bin/brew shellenv)"

# Added by Antigravity
export PATH="/Users/eddieromero/.antigravity/antigravity/bin:$PATH"
export PATH=$PATH:~/Library/Android/sdk/platform-tools/
export PATH="$HOME/.local/bin:$PATH"

# bun completions
[ -s "/Users/eddieromero/.bun/_bun" ] && source "/Users/eddieromero/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

# Added by Antigravity IDE
export PATH="/Users/eddieromero/.antigravity-ide/antigravity-ide/bin:$PATH"

# tmux: `ta` attaches/creates a session named after the current dir; `ta name` for a specific one
ta() {
  local name="${1:-$(basename "$PWD" | tr '.:' '__')}"
  if [ -n "$TMUX" ]; then
    tmux has-session -t "=$name" 2>/dev/null || tmux new-session -ds "$name" -c "$PWD"
    tmux switch-client -t "=$name"
  else
    tmux new-session -As "$name" -c "$PWD"
  fi
}

# Secrets (e.g. GITHUB_TOKEN) live outside the repo in ~/.zsh_secrets (chmod 600)
[[ -f "$HOME/.zsh_secrets" ]] && source "$HOME/.zsh_secrets"

# Okta AWS CLI
[[ -f "$HOME/.okta/bash_functions" ]] && . "$HOME/.okta/bash_functions"
if [[ -d "$HOME/.okta/bin" && ":$PATH:" != *":$HOME/.okta/bin:"* ]]; then
  PATH="$HOME/.okta/bin:$PATH"
fi

# kubectl completion
command -v kubectl >/dev/null 2>&1 && source <(kubectl completion zsh)

# Runtime versions (Java, Node, Go, Python…) per project — replaces nvm, asdf and SDKMAN
command -v mise >/dev/null 2>&1 && eval "$(mise activate zsh)"

# Per-project env vars and secrets from .envrc (run `direnv allow` once per project)
command -v direnv >/dev/null 2>&1 && eval "$(direnv hook zsh)"

# --- Navigation tools (fzf, zoxide, bat) ---
# fzf: Ctrl+R fuzzy history, Ctrl+T fuzzy file picker, Alt+C fuzzy cd
command -v fzf >/dev/null && source <(fzf --zsh)
export FZF_DEFAULT_OPTS="--height 40% --layout=reverse --border"
export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=numbers --line-range=:200 {}'"
export BAT_THEME="Dracula"
# zoxide: `z partial-name` jumps to frequent dirs, `zi` picks interactively (keep last)
command -v zoxide >/dev/null && eval "$(zoxide init zsh)"

# --- wt: git worktree helper for parallel agents ---
#   wt <name>      create (or reuse) worktree ../<repo>-<name> on branch <name>, cd in, start claude
#   wt -n <name>   same, but don't start claude
#   wt             fuzzy-pick an existing worktree and cd into it
#   wt ls          list worktrees
#   wt rm <name>   remove that worktree (branch is kept)
wt() {
  local root
  root=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || { echo "wt: not in a git repo" >&2; return 1; }
  root=${root%/.git}
  local repo=${root:t}

  case "$1" in
    ls) git worktree list; return ;;
    rm)
      [[ -z "$2" ]] && { echo "usage: wt rm <name>" >&2; return 1; }
      local target="${root:h}/${repo}-${2//\//-}"
      [[ "$PWD" == "$target"* ]] && cd "$root"
      git worktree remove "$target" && echo "removed $target (branch '$2' kept; delete with: git branch -d $2)"
      return ;;
    "")
      local pick
      pick=$(git worktree list | fzf --prompt="worktree> " | awk '{print $1}') || return
      [[ -n "$pick" ]] && cd "$pick"
      return ;;
  esac

  local launch=1
  [[ "$1" == "-n" ]] && { launch=0; shift; }
  local name="$1"
  [[ -z "$name" ]] && { echo "usage: wt [-n] <name>" >&2; return 1; }
  local dir="${root:h}/${repo}-${name//\//-}"

  if [[ ! -d "$dir" ]]; then
    if git show-ref --verify --quiet "refs/heads/$name"; then
      git worktree add "$dir" "$name" || return
    else
      git worktree add -b "$name" "$dir" || return
    fi
  fi
  cd "$dir" || return
  if (( launch )); then claude; fi
}
