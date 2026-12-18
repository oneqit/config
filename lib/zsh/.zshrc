# ═══════════════════════════════════════════════════════
#  .zshrc
# ═══════════════════════════════════════════════════════
# ─── Common ───
export LANG=ko_KR.UTF-8

# ─── PATH ───
export PATH="$HOME/.local/bin:$PATH"

# ─── Platform-specific ───
if [[ -f /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi

# ─── Editor ───
if command -v nvim &>/dev/null; then
  export EDITOR=nvim
elif command -v vim &>/dev/null; then
  export EDITOR=vim
else
  export EDITOR=vi
fi

# ─── Config repo ───
if [[ -d ~/.config/oneqit/config ]]; then
  ONEQIT_CONFIG=~/.config/oneqit/config
elif [[ -d __ONEQIT_CONFIG__ ]]; then
  ONEQIT_CONFIG=__ONEQIT_CONFIG__
fi

# ═══════════════════════════════════════════════════════
#  Oh My Zsh
# ═══════════════════════════════════════════════════════
export ZSH="$HOME/.oh-my-zsh"

plugins=(
  git
  zsh-syntax-highlighting
)

if [[ -d "$ZSH" ]]; then
  # zsh-completions는 플러그인으로 로드하지 않고 fpath로 추가 (.zcompdump 중복 생성 방지)
  fpath+=${ZSH_CUSTOM:-${ZSH:-~/.oh-my-zsh}/custom}/plugins/zsh-completions/src
  source "$ZSH/oh-my-zsh.sh"

  # ─── zsh-syntax-highlighting 경로 밑줄 비활성화 ───
  typeset -A ZSH_HIGHLIGHT_STYLES
  ZSH_HIGHLIGHT_STYLES[path]='none'
fi

# ═══════════════════════════════════════════════════════
#  Starship
# ═══════════════════════════════════════════════════════
command -v starship &>/dev/null && eval "$(starship init zsh)"

# ═══════════════════════════════════════════════════════
#  tmux
# ═══════════════════════════════════════════════════════
[[ -n "${ONEQIT_CONFIG:-}" && -f "$ONEQIT_CONFIG/lib/tmux/.zshrc.append" ]] && source "$ONEQIT_CONFIG/lib/tmux/.zshrc.append"

# ═══════════════════════════════════════════════════════
#  mise
# ═══════════════════════════════════════════════════════
command -v mise &>/dev/null && eval "$(mise activate zsh)"

# ═══════════════════════════════════════════════════════
#  Git
# ═══════════════════════════════════════════════════════
gaagc() {
  git add -A || return 1
  git status
  echo -e "\033[0;34mGenerating commit message with Claude...\033[0m"
  git commit -e -m "$(claude -p '/oneq-create-commit-message-on-staged')"
}

# ═══════════════════════════════════════════════════════
#  Daily log
# ═══════════════════════════════════════════════════════
# quick daily log: 오늘 날짜의 일지 파일을 왼쪽 nvim으로 열고 오른쪽에 claude를 띄운다
ql() {
  local kr=(월 화 수 목 금 토 일)
  local root="$HOME/code/oneqit/daily-log"
  local file="$root/$(date +%Y/%m/%d)-${kr[$(date +%u)]}.md"
  # nvim 이 뜨기 전에 포커스를 왼쪽으로 옮긴다: nvim 이 보내는 터미널 질의의 응답은 활성 pane 으로 들어온다
  (builtin cd "$root" && qlaude "cd ${(q)root} && tmux select-pane -t \$TMUX_PANE && nvim ${(q)file}")
}

# ═══════════════════════════════════════════════════════
#  Extras — 아래에 추가한 설정은 init/setup 재실행 시에도 보존
# ═══════════════════════════════════════════════════════

