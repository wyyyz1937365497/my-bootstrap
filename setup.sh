#!/usr/bin/env bash
# Personal lightweight replacement for TMOE:
#   1. Switch Linux package mirrors (Arch / Ubuntu / Debian) to USTC or TUNA
#   2. Install & configure a clean, fast Zsh + Powerlevel10k + fzf-tab + zoxide environment
#      (Arch: 100% pacman/yay managed; Ubuntu/Debian: apt + official upstream plugins)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_SUFFIX="bak-$(date +%Y%m%d-%H%M%S)"

log()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[OK]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[WARN]\033[0m %s\n' "$*"; }
err()  { printf '\033[1;31m[ERR]\033[0m %s\n' "$*" >&2; exit 1; }

detect_distro() {
    [[ -r /etc/os-release ]] || err "Cannot read /etc/os-release"
    # shellcheck disable=SC1091
    . /etc/os-release
    case "${ID:-}" in
        arch|archarm|cachyos|endeavouros) echo "arch" ;;
        ubuntu) echo "ubuntu" ;;
        debian) echo "debian" ;;
        *)
            case "${ID_LIKE:-}" in
                *arch*) echo "arch" ;;
                *ubuntu*) echo "ubuntu" ;;
                *debian*) echo "debian" ;;
                *) err "Unsupported distro: ${ID:-unknown}" ;;
            esac
            ;;
    esac
}

switch_mirrors() {
    local distro="$1"
    local provider="${2:-ustc}"
    local host=""
    case "$provider" in
        ustc) host="mirrors.ustc.edu.cn" ;;
        tuna) host="mirrors.tuna.tsinghua.edu.cn" ;;
        *)    err "Unknown mirror provider: $provider (use ustc or tuna)" ;;
    esac

    log "Switching mirrors for ${distro} -> ${host}"
    case "$distro" in
        arch)
            sudo cp -a /etc/pacman.d/mirrorlist "/etc/pacman.d/mirrorlist.${BACKUP_SUFFIX}"
            sudo tee /etc/pacman.d/mirrorlist >/dev/null <<EOF
# Managed by my-bootstrap (${provider})
Server = https://${host}/archlinux/\$repo/os/\$arch
Server = https://mirrors.tuna.tsinghua.edu.cn/archlinux/\$repo/os/\$arch
Server = https://mirrors.ustc.edu.cn/archlinux/\$repo/os/\$arch
EOF
            sudo pacman -Syy
            ;;
        ubuntu)
            if [[ -f /etc/apt/sources.list.d/ubuntu.sources ]]; then
                sudo cp -a /etc/apt/sources.list.d/ubuntu.sources "/etc/apt/sources.list.d/ubuntu.sources.${BACKUP_SUFFIX}"
                sudo sed -i -E "s|https?://[^/]+/ubuntu|https://${host}/ubuntu|g" /etc/apt/sources.list.d/ubuntu.sources
            elif [[ -f /etc/apt/sources.list ]]; then
                sudo cp -a /etc/apt/sources.list "/etc/apt/sources.list.${BACKUP_SUFFIX}"
                sudo sed -i -E "s|https?://[^/]+/ubuntu|https://${host}/ubuntu|g" /etc/apt/sources.list
            fi
            sudo apt-get update
            ;;
        debian)
            if [[ -f /etc/apt/sources.list.d/debian.sources ]]; then
                sudo cp -a /etc/apt/sources.list.d/debian.sources "/etc/apt/sources.list.d/debian.sources.${BACKUP_SUFFIX}"
                sudo sed -i -E "s|https?://[^/]+/debian|https://${host}/debian|g" /etc/apt/sources.list.d/debian.sources
            elif [[ -f /etc/apt/sources.list ]]; then
                sudo cp -a /etc/apt/sources.list "/etc/apt/sources.list.${BACKUP_SUFFIX}"
                sudo sed -i -E "s|https?://[^/]+/debian|https://${host}/debian|g" /etc/apt/sources.list
            fi
            sudo apt-get update
            ;;
    esac
    ok "Mirrors switched to ${host} (backup suffix: .${BACKUP_SUFFIX})"
}

clone_or_pull() {
    local repo="$1" dest="$2"
    if [[ -d "$dest/.git" ]]; then
        git -C "$dest" pull --ff-only
    else
        git clone --depth=1 "$repo" "$dest"
    fi
}

install_zsh_env() {
    local distro="$1"
    log "Installing modern Zsh stack on ${distro}..."

    case "$distro" in
        arch)
            sudo pacman -S --noconfirm --needed \
                zsh git curl fzf eza bat fd zoxide atuin direnv \
                zsh-autosuggestions zsh-completions zsh-history-substring-search
            if command -v yay >/dev/null 2>&1; then
                yay -S --noconfirm --needed --answerclean None --answerdiff None \
                    zsh-theme-powerlevel10k-git fzf-tab-git zsh-fast-syntax-highlighting zsh-autopair-git carapace-bin
            else
                warn "yay not found; falling back to ~/.local/share/zsh/plugins for AUR plugins"
                mkdir -p "$HOME/.local/share/zsh/plugins"
                clone_or_pull https://github.com/romkatv/powerlevel10k.git "$HOME/.local/share/zsh/plugins/powerlevel10k"
                clone_or_pull https://github.com/Aloxaf/fzf-tab.git "$HOME/.local/share/zsh/plugins/fzf-tab"
                clone_or_pull https://github.com/zdharma-continuum/fast-syntax-highlighting.git "$HOME/.local/share/zsh/plugins/fast-syntax-highlighting"
                clone_or_pull https://github.com/hlissner/zsh-autopair.git "$HOME/.local/share/zsh/plugins/zsh-autopair"
            fi
            ;;
        ubuntu|debian)
            sudo apt-get update
            sudo apt-get install -y zsh git curl fzf bat zoxide fd-find direnv || \
                sudo apt-get install -y zsh git curl fzf bat
            sudo apt-get install -y eza 2>/dev/null || warn "eza not in this apt repo; ls will gracefully fall back"

            mkdir -p "$HOME/.local/bin"
            if ! command -v direnv >/dev/null 2>&1; then
                local dtag
                dtag=$(curl -fsSL https://api.github.com/repos/direnv/direnv/releases/latest | grep -m1 '"tag_name"' | cut -d'"' -f4)
                curl -fsSL "https://github.com/direnv/direnv/releases/download/${dtag}/direnv.linux-amd64" -o "$HOME/.local/bin/direnv"
                chmod +x "$HOME/.local/bin/direnv"
            fi
            if ! command -v atuin >/dev/null 2>&1; then
                local atag tmpd
                atag=$(curl -fsSL https://api.github.com/repos/atuinsh/atuin/releases/latest | grep -m1 '"tag_name"' | cut -d'"' -f4)
                tmpd=$(mktemp -d)
                curl -fsSL "https://github.com/atuinsh/atuin/releases/download/${atag}/atuin-x86_64-unknown-linux-musl.tar.gz" | tar -xz -C "$tmpd"
                install -m 755 "$tmpd"/atuin-*/atuin "$HOME/.local/bin/atuin"
                rm -rf "$tmpd"
            fi
            if ! command -v carapace >/dev/null 2>&1; then
                local ctag cver tmpd
                ctag=$(curl -fsSL https://api.github.com/repos/carapace-sh/carapace-bin/releases/latest | grep -m1 '"tag_name"' | cut -d'"' -f4)
                cver="${ctag#v}"
                tmpd=$(mktemp -d)
                curl -fsSL "https://github.com/carapace-sh/carapace-bin/releases/download/${ctag}/carapace-bin_${cver}_linux_amd64.tar.gz" | tar -xz -C "$tmpd"
                install -m 755 "$tmpd/carapace" "$HOME/.local/bin/carapace"
                rm -rf "$tmpd"
            fi

            local pdir="$HOME/.local/share/zsh/plugins"
            mkdir -p "$pdir"
            clone_or_pull https://github.com/romkatv/powerlevel10k.git "$pdir/powerlevel10k"
            clone_or_pull https://github.com/Aloxaf/fzf-tab.git "$pdir/fzf-tab"
            clone_or_pull https://github.com/zsh-users/zsh-autosuggestions.git "$pdir/zsh-autosuggestions"
            clone_or_pull https://github.com/zsh-users/zsh-completions.git "$pdir/zsh-completions"
            clone_or_pull https://github.com/zdharma-continuum/fast-syntax-highlighting.git "$pdir/fast-syntax-highlighting"
            clone_or_pull https://github.com/zsh-users/zsh-history-substring-search.git "$pdir/zsh-history-substring-search"
            clone_or_pull https://github.com/hlissner/zsh-autopair.git "$pdir/zsh-autopair"
            ;;
    esac

    # Deploy .zshrc and .p10k.zsh
    if [[ -f "$HOME/.zshrc" ]]; then
        cp -a "$HOME/.zshrc" "$HOME/.zshrc.${BACKUP_SUFFIX}"
    fi
    cp -f "$SCRIPT_DIR/zshrc" "$HOME/.zshrc"

    if [[ -f "$SCRIPT_DIR/p10k.zsh" && ! -f "$HOME/.p10k.zsh" ]]; then
        cp -f "$SCRIPT_DIR/p10k.zsh" "$HOME/.p10k.zsh"
    fi

    mkdir -p "$HOME/.local/share/zsh/completions"
    zsh -ic 'refresh-completions' >/dev/null 2>&1 || true

    # Set zsh as default shell if not already
    local zsh_bin
    zsh_bin="$(command -v zsh)"
    if [[ "${SHELL:-}" != "$zsh_bin" ]]; then
        log "Changing default shell to ${zsh_bin}..."
        chsh -s "$zsh_bin" || warn "chsh failed; run 'chsh -s ${zsh_bin}' manually"
    fi

    ok "Zsh environment ready! Open a new terminal or run 'exec zsh'."
}

usage() {
    cat <<'EOF'
my-bootstrap — Personal lightweight replacement for TMOE

Usage:
  ./setup.sh                  Interactive menu
  ./setup.sh --mirrors [ustc|tuna]   Switch pacman/apt mirrors
  ./setup.sh --zsh                   Install & configure Zsh + P10k + plugins
  ./setup.sh --all [ustc|tuna]       Do both
EOF
}

main() {
    local distro
    distro="$(detect_distro)"

    if [[ $# -eq 0 ]]; then
        echo "Detected distro: ${distro}"
        echo "1) 切换国内镜像源 (USTC 中科大)"
        echo "2) 切换国内镜像源 (TUNA 清华)"
        echo "3) 安装并配置现代 Zsh 环境 (P10k + fzf-tab + zoxide + eza + bat)"
        echo "4) 全部执行 (USTC 换源 + 装 Zsh)"
        read -rp "请选择 [1-4]: " choice
        case "$choice" in
            1) switch_mirrors "$distro" ustc ;;
            2) switch_mirrors "$distro" tuna ;;
            3) install_zsh_env "$distro" ;;
            4) switch_mirrors "$distro" ustc; install_zsh_env "$distro" ;;
            *) err "Invalid choice" ;;
        esac
        return
    fi

    case "$1" in
        --mirrors) switch_mirrors "$distro" "${2:-ustc}" ;;
        --zsh)     install_zsh_env "$distro" ;;
        --all)     switch_mirrors "$distro" "${2:-ustc}"; install_zsh_env "$distro" ;;
        -h|--help) usage ;;
        *)         usage; exit 1 ;;
    esac
}

main "$@"
