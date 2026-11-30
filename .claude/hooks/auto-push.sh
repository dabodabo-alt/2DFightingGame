#!/usr/bin/env bash
# Claude の作業が終わるたびに呼ばれる（Stop フック）。
# 変更があれば commit し、GitHub（origin）へ push する。変更がなければ何もしない。

cd "${CLAUDE_PROJECT_DIR:-$(dirname "$0")/../..}" || exit 0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

msg() { printf '{"systemMessage": "%s"}\n' "$1"; }

if [ -n "$(git status --porcelain)" ]; then
  git add -A
  files=$(git diff --cached --name-only | head -n 5 | tr '\n' ' ')
  if ! git commit -q -m "自動保存: $(date '+%Y-%m-%d %H:%M')" -m "変更: ${files}"; then
    msg "自動コミットに失敗しました"
    exit 0
  fi
fi

# まだ push していないコミットがなければ終了
branch=$(git rev-parse --abbrev-ref HEAD)
ahead=$(git rev-list --count "origin/${branch}..HEAD" 2>/dev/null || echo 1)
[ "$ahead" = "0" ] && exit 0

if git push -q origin "$branch" 2>/dev/null; then
  msg "GitHub に自動で反映しました（${ahead} 件のコミット）"
else
  msg "GitHub への push に失敗しました。git pull で最新を取り込んでから再度お試しください"
fi
exit 0
