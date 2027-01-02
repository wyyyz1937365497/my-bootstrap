# Disable Ctrl+S/Ctrl+Q flow control in Kitty before instant prompt redirects stdin.
if [[ -n ${KITTY_WINDOW_ID-} && -t 0 ]]; then
    stty -ixon
fi

# Enable Powerlevel10k instant prompt (must stay near the top).
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
    source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# ---- Environment & PATH (deduplicated) ----
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
typeset -U path fpath
path=("$HOME/.local/bin" $path)
[[ -d "$XDG_DATA_HOME/zsh/plugins/zsh-completions/src" ]] && fpath=("$XDG_DATA_HOME/zsh/plugins/zsh-completions/src" $fpath)
fpath=("$XDG_DATA_HOME/zsh/completions" /usr/share/zsh/site-functions $fpath)

# ---- Shell options & History ----
setopt INTERACTIVE_COMMENTS
setopt HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS SHARE_HISTORY EXTENDED_HISTORY
setopt AUTO_PUSHD PUSHD_IGNORE_DUPS PUSHD_SILENT
setopt CORRECT
HISTFILE="${HOME}/.zsh_history"
HISTSIZE=50000
SAVEHIST=50000

# ---- Key bindings (Emacs mode + history prefix search + double-ESC sudo) ----
bindkey -e
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A'   up-line-or-beginning-search
bindkey '^[OA'   up-line-or-beginning-search
bindkey '^[[B'   down-line-or-beginning-search
bindkey '^[OB'   down-line-or-beginning-search
bindkey '^[[H'   beginning-of-line
bindkey '^[OH'   beginning-of-line
bindkey '^[[F'   end-of-line
bindkey '^[OF'   end-of-line
bindkey '^[[3~'  delete-char
bindkey '^[[1;5C' forward-word
bindkey '^[[1;5D' backward-word

_sudo_command_line() {
    [[ -z $BUFFER ]] && LBUFFER="$(fc -ln -1)"
    if [[ $BUFFER == sudo\ * ]]; then
        LBUFFER="${LBUFFER#sudo }"
    else
        LBUFFER="sudo $LBUFFER"
    fi
}
zle -N _sudo_command_line
bindkey '\e\e' _sudo_command_line

# ---- Completion (cached, rebuilds once per 24h) ----
autoload -Uz compinit
_zcompdump="${XDG_CACHE_HOME}/zcompdump-${ZSH_VERSION}"
if [[ -f "$_zcompdump" && $(date +'%j') == $(date -r "$_zcompdump" +'%j' 2>/dev/null) ]]; then
    compinit -C -d "$_zcompdump"
else
    compinit -d "$_zcompdump"
fi
unset _zcompdump

zstyle ':completion:*' menu no
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*:descriptions' format '[%d]'
(( $+commands[dircolors] )) && eval "$(dircolors -b)"
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

# ---- Carapace universal multi-shell completion (1000+ CLIs + bash/fish/zsh/inshellisense bridges) ----
if (( $+commands[carapace] )); then
    export CARAPACE_BRIDGES='zsh,fish,bash,inshellisense'
    _carapace_cache="${XDG_CACHE_HOME}/carapace-init.zsh"
    if [[ ! -s "$_carapace_cache" || "${commands[carapace]}" -nt "$_carapace_cache" ]]; then
        carapace _carapace zsh > "$_carapace_cache" 2>/dev/null
    fi
    [[ -r "$_carapace_cache" ]] && source "$_carapace_cache"
    unset _carapace_cache
fi
# Keep native _kitty completion for kitty/kitten (carapace bridge breaks kitten __complete__)
if (( $+commands[kitten] )) && [[ -r /usr/share/zsh/site-functions/_kitty ]]; then
    autoload -Uz _kitty
    compdef _kitty kitty kitten clone-in-kitty
fi

# ---- Helper to source plugin from Arch system paths first, then local fallback ----
_source_first() {
    local f
    for f in "$@"; do
        if [[ -r "$f" ]]; then
            source "$f"
            return 0
        fi
    done
    return 1
}

# ---- Theme: Powerlevel10k ----
_source_first \
    /usr/share/zsh-theme-powerlevel10k/powerlevel10k.zsh-theme \
    "$XDG_DATA_HOME/zsh/plugins/powerlevel10k/powerlevel10k.zsh-theme"
[[ -r ~/.p10k.zsh ]] && source ~/.p10k.zsh

# ---- fzf-tab (must load after compinit, before autosuggestions & syntax highlighting) ----
if (( $+commands[fzf] )); then
    _source_first \
        /usr/share/zsh/plugins/fzf-tab-git/fzf-tab.plugin.zsh \
        /usr/share/zsh/plugins/fzf-tab/fzf-tab.plugin.zsh \
        "$XDG_DATA_HOME/zsh/plugins/fzf-tab/fzf-tab.plugin.zsh"

    zstyle ':fzf-tab:*' switch-group '<' '>'
    zstyle ':fzf-tab:complete:kill:argument-rest' fzf-preview \
        'ps --pid=$word -o cmd --no-headers -w -w'
    zstyle ':fzf-tab:complete:kill:argument-rest' fzf-flags '--preview-window=down:3:wrap'
    if (( $+commands[eza] )); then
        zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --icons=auto --color=always $realpath'
        zstyle ':fzf-tab:complete:(ls|eza|exa|bat|batcat|cat|nvim|vim|nano):*' fzf-preview \
            '[[ -d $realpath ]] && eza -1 --icons=auto --color=always $realpath || (command -v bat >/dev/null && bat --color=always --style=numbers --line-range=:120 $realpath || (command -v batcat >/dev/null && batcat --color=always --style=numbers --line-range=:120 $realpath || head -n 120 $realpath))'
    elif (( $+commands[exa] )); then
        zstyle ':fzf-tab:complete:cd:*' fzf-preview 'exa -1 --color=always $realpath'
        zstyle ':fzf-tab:complete:(ls|exa|bat|batcat|cat|nvim|vim|nano):*' fzf-preview \
            '[[ -d $realpath ]] && exa -1 --color=always $realpath || (command -v batcat >/dev/null && batcat --color=always --style=numbers --line-range=:120 $realpath || head -n 120 $realpath)'
    else
        zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls -1A --color=always $realpath'
    fi
fi

# ---- zoxide (modern replacement for z; provides `z` and interactive `zi`) ----
if (( $+commands[zoxide] )); then
    eval "$(zoxide init zsh --cmd z)"
fi

# ---- fzf key bindings (Ctrl+T files, Alt+C cd) ----
if (( $+commands[fzf] )); then
    _source_first \
        /usr/share/fzf/key-bindings.zsh \
        /usr/share/doc/fzf/examples/key-bindings.zsh
fi

# ---- direnv (per-directory .envrc auto-activation) ----
if (( $+commands[direnv] )); then
    eval "$(direnv hook zsh)"
fi

# ---- Colored man pages ----
export LESS_TERMCAP_mb=$'\e[1;32m'
export LESS_TERMCAP_md=$'\e[1;36m'
export LESS_TERMCAP_me=$'\e[0m'
export LESS_TERMCAP_se=$'\e[0m'
export LESS_TERMCAP_so=$'\e[01;33m'
export LESS_TERMCAP_ue=$'\e[0m'
export LESS_TERMCAP_us=$'\e[1;4;35m'
export GROFF_NO_SGR=1

# ---- Universal archive extractor (`x <archive>`) ----
x() {
    [[ -f "$1" ]] || { echo "x: '$1' is not a valid file"; return 1; }
    case "$1" in
        *.tar.bz2|*.tbz2) tar xjf "$1" ;;
        *.tar.gz|*.tgz)   tar xzf "$1" ;;
        *.tar.xz|*.txz)   tar xJf "$1" ;;
        *.tar.zst)        tar --zstd -xf "$1" ;;
        *.tar)            tar xf "$1" ;;
        *.bz2)            bunzip2 "$1" ;;
        *.gz)             gunzip "$1" ;;
        *.xz)             unxz "$1" ;;
        *.zst)            unzstd "$1" ;;
        *.zip)            unzip "$1" ;;
        *.7z)             7z x "$1" ;;
        *.rar)            unrar x "$1" ;;
        *)                echo "x: unsupported archive format '$1'"; return 1 ;;
    esac
}

# ---- Aliases ----
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias .....='cd ../../../..'
alias 1='cd -'
alias 2='cd -2'
alias 3='cd -3'
alias 4='cd -4'
alias 5='cd -5'
alias _='sudo '
alias md='mkdir -p'
alias rd='rmdir'
alias grep='grep --color=auto'
alias egrep='grep -E --color=auto'
alias fgrep='grep -F --color=auto'

# Git shortcuts
alias g='git'
alias gst='git status -sb'
alias ga='git add'
alias gaa='git add --all'
alias gc='git commit'
alias gcm='git commit -m'
alias gp='git push'
alias gl='git pull'
alias gd='git diff'
alias gco='git checkout'
alias gsw='git switch'
alias glog='git log --oneline --decorate --graph -n 20'
alias gc1='git clone --recursive --depth=1'

# Modern ls (eza / exa) & cat (bat / batcat)
if (( $+commands[eza] )); then
    alias lls='/usr/bin/ls'
    alias ls='eza --icons=auto --color=auto'
    alias l='eza -lbah --icons=auto'
    alias la='eza -labgh --icons=auto'
    alias ll='eza -lbg --icons=auto'
    alias lsa='eza -lbagR --icons=auto'
    alias lst='eza -lTabgh --icons=auto'
elif (( $+commands[exa] )); then
    alias lls='/usr/bin/ls'
    alias ls='exa --color=auto'
    alias l='exa -lbah'
    alias la='exa -labgh'
    alias ll='exa -lbg'
    alias lsa='exa -lbagR'
    alias lst='exa -lTabgh'
else
    alias ls='ls --color=auto'
    alias l='ls -lah'
    alias la='ls -lAh'
    alias ll='ls -lh'
    alias lsa='ls -lah'
    alias lst='tree -pCsh'
fi

if (( $+commands[bat] )); then
    alias lcat='/usr/bin/cat'
    alias cat='bat -pp'
    export BAT_PAGER='less -m -RFQ'
elif (( $+commands[batcat] )); then
    alias lcat='/usr/bin/cat'
    alias cat='batcat -pp'
    export BAT_PAGER='less -m -RFQ'
fi

# Helper to update local git plugins (mainly for Ubuntu/Debian where AUR isn't available)
zsh-update-plugins() {
    local d
    for d in "$XDG_DATA_HOME"/zsh/plugins/*(/N); do
        [[ -d "$d/.git" ]] && echo "==> Updating ${d:t}" && git -C "$d" pull --ff-only
    done
}

# Auto-collect static zsh completions from installed CLIs + refresh carapace & compdump
refresh-completions() {
    local cdir="${XDG_DATA_HOME}/zsh/completions"
    mkdir -p "$cdir"

    _gen_comp() {
        local name="$1"; shift
        local tmp="${cdir}/.${name}.tmp.$$"
        if "$@" > "$tmp" 2>/dev/null && [[ -s "$tmp" ]] && grep -qE '^#compdef|^compdef|^_' "$tmp"; then
            mv -f "$tmp" "${cdir}/${name}"
            echo "  [OK] ${name}"
        else
            rm -f "$tmp"
        fi
    }

    echo "==> Refreshing Zsh completions in ${cdir} ..."
    (( $+commands[zmx] ))      && _gen_comp _zmx      zmx completions zsh
    (( $+commands[uv] ))       && _gen_comp _uv       uv generate-shell-completion zsh
    (( $+commands[uvx] ))      && _gen_comp _uvx      uvx --generate-shell-completion zsh
    (( $+commands[ruff] ))     && _gen_comp _ruff     ruff generate-shell-completion zsh
    (( $+commands[atuin] ))    && _gen_comp _atuin    atuin gen-completions --shell zsh
    (( $+commands[gh] ))       && _gen_comp _gh       gh completion -s zsh
    (( $+commands[docker] ))   && _gen_comp _docker   docker completion zsh
    (( $+commands[kubectl] ))  && _gen_comp _kubectl  kubectl completion zsh
    (( $+commands[pixi] ))     && _gen_comp _pixi     pixi completion --shell zsh
    (( $+commands[rustup] ))   && _gen_comp _rustup   rustup completions zsh
    (( $+commands[rustup] ))   && _gen_comp _cargo    rustup completions zsh cargo
    (( $+commands[just] ))     && _gen_comp _just     just --completions zsh
    unfunction _gen_comp 2>/dev/null || true

    if (( $+commands[carapace] )); then
        carapace _carapace zsh > "${XDG_CACHE_HOME}/carapace-init.zsh" 2>/dev/null
        echo "  [OK] carapace cache"
    fi

    rm -f "${XDG_CACHE_HOME}"/zcompdump-*
    autoload -Uz compinit && compinit -d "${XDG_CACHE_HOME}/zcompdump-${ZSH_VERSION}"
    [[ -r "${XDG_CACHE_HOME}/carapace-init.zsh" ]] && source "${XDG_CACHE_HOME}/carapace-init.zsh"
    echo "==> Done."
}

# Fallback: auto-generate --flag completion from --help for any obscure CLI (`helpcomp <cmd>`)
helpcomp() { compdef _gnu_generic "$@"; }

# ---- Autopair, Autosuggestions, Fast Syntax Highlighting & Substring Search ----
_source_first \
    /usr/share/zsh/plugins/zsh-autopair/autopair.zsh \
    "$XDG_DATA_HOME/zsh/plugins/zsh-autopair/autopair.zsh"

_source_first \
    /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh \
    /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
    "$XDG_DATA_HOME/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh"

_source_first \
    /usr/share/zsh/plugins/fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh \
    /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
    "$XDG_DATA_HOME/zsh/plugins/fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh"

# Must load AFTER fast-syntax-highlighting
if _source_first \
    /usr/share/zsh/plugins/zsh-history-substring-search/zsh-history-substring-search.zsh \
    "$XDG_DATA_HOME/zsh/plugins/zsh-history-substring-search/zsh-history-substring-search.zsh"; then
    bindkey '^[[A' history-substring-search-up
    bindkey '^[OA' history-substring-search-up
    bindkey '^[[B' history-substring-search-down
    bindkey '^[OB' history-substring-search-down
fi

# ---- Atuin (Ctrl+R SQLite fuzzy history; keep Up/Down for substring search) ----
if (( $+commands[atuin] )); then
    eval "$(atuin init zsh --disable-up-arrow)"
fi

# ---- Machine-specific overrides (never overwritten by bootstrap updates) ----
if [[ -r ~/.zshrc.local ]]; then
    source ~/.zshrc.local
fi
