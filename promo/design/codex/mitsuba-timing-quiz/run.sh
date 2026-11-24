#!/bin/bash
# 実験 1 本目(タイミング問題、ミツバ)の、ゲーム画面に重ねる文字。並行しない。out/ と ref/*.png は git 外。
# モデルは gpt-6.1-terra。参考画像は必ず生成に渡す。参考はミツバの見出し(shorts-play/mitsuba_headline_3.png)。
cd "$(dirname "$0")"
# 文字は茶色に黒の縁で、暗いゲーム画面では読みにくかったので、白い外縁 (22px) を足してから assets/text/shorts-quiz/quiz_timing_*.png に置いた。
for key in ${KEYS:-q1 koko q2 slow ask free}; do
  [ -f out/$key.png ] && continue
  echo "== $key $(date +%T)"
  timeout 1500 codex exec -m gpt-6.1-terra -c model_reasoning_effort="low" -s workspace-write --skip-git-repo-check "$(cat ref/prompt-$key.txt)
画像生成の道具には、添付した参考画像を必ず入力として渡す(文章だけで生成しない)。指示文は英語に言い換えず、そのまま使う。
保存先: out/$key.png (この場所の下の out/ に保存する)" -i ref/style_headline.png < /dev/null 2>&1 | tail -2
done
ls -la out
