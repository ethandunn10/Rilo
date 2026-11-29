#!/bin/bash
# Keeps Claude working while QUEUE.md has unchecked tasks. Only active during /run-queue.
cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0
FLAG=.claude/queue-running
COUNT=.claude/queue-count
[ -f "$FLAG" ] || exit 0
n=$(cat "$COUNT" 2>/dev/null || echo 0)
if [ "$n" -ge 40 ]; then
  : > "$FLAG.done"; mv -f "$FLAG" "$FLAG.done" 2>/dev/null; echo 0 > "$COUNT"; exit 0
fi
if grep -q '^- \[ \]' QUEUE.md 2>/dev/null; then
  echo $((n+1)) > "$COUNT"
  echo '{"decision":"block","reason":"QUEUE.md still has tasks marked - [ ]. Do the next one, following the /run-queue rules (build, screenshot, check against done when, mark, commit)."}'
  exit 0
fi
mv -f "$FLAG" "$FLAG.done" 2>/dev/null; echo 0 > "$COUNT"
exit 0
