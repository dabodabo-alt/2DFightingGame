#!/usr/bin/env bash
# Claude の作業が終わるたびに呼ばれる（Stop フック）。
# 変更があれば commit し、GitHub（origin）へ push する。変更がなければ何もしない。
# もう片方のPCが先に push していたら、その変更を取り込んで（pull --rebase）から push し直す。

export GIT_TERMINAL_PROMPT=0   # 認証の入力待ちで止まらないようにする
export GCM_INTERACTIVE=never

cd "${CLAUDE_PROJECT_DIR:-$(dirname "$0")/../..}" 2>/dev/null || exit 0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

msg() { printf '{"systemMessage": "%s"}\n' "$1"; }

gitdir=$(git rev-parse --git-dir)
# マージやリベースの途中なら何もしない
if [ -e "$gitdir/MERGE_HEAD" ] || [ -d "$gitdir/rebase-merge" ] || [ -d "$gitdir/rebase-apply" ]; then
  exit 0
fi
branch=$(git symbolic-ref --short HEAD 2>/dev/null) || exit 0

if [ -n "$(git status --porcelain)" ]; then
  git add -A >/dev/null 2>&1
  files=$(git diff --cached --name-only | head -n 5 | tr '\n' ' ')
  if ! git commit -q -m "自動保存: $(date '+%Y-%m-%d %H:%M')" -m "変更: ${files}" \
      -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" >/dev/null 2>&1; then
    msg "自動コミットに失敗しました"
    exit 0
  fi
fi

# まだ push していないコミットがなければ終了
ahead=$(git rev-list --count "origin/${branch}..HEAD" 2>/dev/null || echo 1)
[ "$ahead" = "0" ] && exit 0

if git push -q origin "$branch" >/dev/null 2>&1; then
  msg "GitHub に自動で反映しました（${ahead} 件のコミット）"
  exit 0
fi

# もう片方のPCが先に push していた場合: 取り込んでから再度 push
if git pull -q --rebase origin "$branch" >/dev/null 2>&1 && git push -q origin "$branch" >/dev/null 2>&1; then
  msg "もう片方のPCの変更を取り込んでから GitHub に反映しました"
  exit 0
fi
if [ -d "$gitdir/rebase-merge" ] || [ -d "$gitdir/rebase-apply" ]; then
  git rebase --abort >/dev/null 2>&1
fi
msg "GitHub への push に失敗しました（コミットは手元に残っています）。Claude に「pull してコンフリクトを解決して」と頼んでください"
exit 0
