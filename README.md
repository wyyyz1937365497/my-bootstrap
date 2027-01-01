# my-bootstrap（个人精简版 TMOE）

跨 **Arch Linux** 与 **Ubuntu / Debian** 的一键装机脚本，只保留新机最常用的两件事，零旧版框架依赖：

1. **一键切换国内镜像源**（中科大 USTC / 清华 TUNA，自动带时间戳备份原配置）
2. **一键部署现代 Zsh 环境**：
   * 主题：`Powerlevel10k`（内置 `p10k.zsh` 模板 + Instant Prompt）
   * 插件：`fzf-tab`（新版 `fzf-preview`：`eza`/`exa` 目录预览 + `bat` 文件预览）、`carapace-bin`（1000+ CLI 通用补全 + `zsh/fish/bash/inshellisense` 桥接）、`zsh-completions`、`zsh-autosuggestions`、`fast-syntax-highlighting`、`zsh-history-substring-search`（上下键任意子串搜历史）、`zsh-autopair`（引号括号自动配对）
   * 工具：`atuin`（`Ctrl+R` SQLite 历史命令库，支持跨机加密同步）、`direnv`（目录 `.envrc` 自动环境切换）、`zoxide`（替代 `z`，支持 `zi` 交互跳转）、`eza`、`bat`、`fzf`（含 `Ctrl+T` / `Alt+C` 键位）、`fd`；内置 `refresh-completions`（一键自动收集 `zmx`/`uv`/`docker`/`gh`/`atuin` 等工具自带补全）与 `helpcomp <cmd>`（基于 `--help` 兜底补全）
   * **Arch Linux 优先全走 `pacman` + `yay`（AUR）托管**，后续 `yay -Syu` 自动更新所有插件；Ubuntu/Debian 下拉取官方上游仓库并内置 `zsh-update-plugins` 命令一键更新。
   * **本机私有配置隔离**：自动加载 `~/.zshrc.local`（各机器专属的 `conda` / `CUDA` / `ROS` / 代理等放这里，升级 `zshrc` 永不覆盖）。

## 新机一键用法

```bash
git clone https://github.com/wyyyz1937365497/my-bootstrap.git
cd my-bootstrap

# 交互式菜单
./setup.sh

# 或直接命令行执行：
./setup.sh --mirrors ustc   # 仅换源（ustc / tuna）
./setup.sh --zsh            # 仅装 Zsh 环境
./setup.sh --all ustc       # 换源 + 装 Zsh 一步到位
```
