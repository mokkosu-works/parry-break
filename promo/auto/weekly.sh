#!/bin/bash
# 毎週の自動投稿の入口 (Windows のタスクスケジューラが wsl.exe 経由で動かす。登録は install_task.sh)。
# 中身は weekly.py。画面の出力も auto/logs/ に残す。
cd "$(dirname "$0")/../.." || exit 1
mkdir -p promo/auto/logs
exec >> "promo/auto/logs/weekly-$(date +%Y-%m).out" 2>&1
echo "=== $(date '+%Y-%m-%d %H:%M:%S') 開始"
python3 promo/auto/weekly.py "$@"
echo "=== $(date '+%Y-%m-%d %H:%M:%S') 終了 (終了コード $?)"
