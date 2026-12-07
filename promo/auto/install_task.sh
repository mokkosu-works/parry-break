#!/bin/bash
# Windows のタスクスケジューラに「毎週日曜 12:00 に auto/weekly.sh を動かす」タスクを登録する (自分のユーザーのタスク。管理者の権限は要らない)。
#   promo/auto/install_task.sh            # 登録 (同じ名前があれば置き換える)
#   promo/auto/install_task.sh --remove   # 登録を消す
# PC が切れていて時刻を過ぎたら、次に Windows にサインインしたときに動く (StartWhenAvailable)。
# 止めたいだけなら、タスクを消さずに promo/auto/STOP というファイルを置けばよい。
set -e
NAME="ParryBreakAutoShorts"
PS=/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe
SCRIPT="$(cd "$(dirname "$0")" && pwd)/weekly.sh"
DISTRO="${WSL_DISTRO_NAME:-Ubuntu}"
USER_NAME="$(id -un)"

if [ "$1" = "--remove" ]; then
  "$PS" -NoProfile -Command "Unregister-ScheduledTask -TaskName '$NAME' -Confirm:\$false"
  echo "消した: $NAME"
  exit 0
fi

"$PS" -NoProfile -Command "
\$a = New-ScheduledTaskAction -Execute 'wsl.exe' -Argument '-d $DISTRO -u $USER_NAME -- $SCRIPT';
\$t = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 12:00;
\$s = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 3) -DontStopIfGoingOnBatteries -AllowStartIfOnBatteries;
Register-ScheduledTask -TaskName '$NAME' -Action \$a -Trigger \$t -Settings \$s -Description 'PARRY BREAK のショートを自動で作って予約公開する (promo/auto/weekly.sh)' -Force | Out-Null;
Get-ScheduledTask -TaskName '$NAME' | Get-ScheduledTaskInfo | Select-Object TaskName, NextRunTime | Format-List"
