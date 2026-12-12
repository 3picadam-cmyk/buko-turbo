param([switch]$Remove)
# Run elevated by the installer. The task lets the FPS / admin helper start without a UAC prompt.
# It runs one fixed script from the protected install folder and accepts no arguments from outside.
$ErrorActionPreference='Stop'
$name='BukoTurboHelper'
if($Remove){
    Unregister-ScheduledTask -TaskName $name -Confirm:$false -ErrorAction SilentlyContinue
    Remove-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'BUKO Turbo' -ErrorAction SilentlyContinue
    return
}
$user="$env:USERDOMAIN\$env:USERNAME"
$action=New-ScheduledTaskAction -Execute "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$(Join-Path $PSScriptRoot 'Sensor.ps1')`" -Task"
$principal=New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Highest
$settings=New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero)
Register-ScheduledTask -TaskName $name -Action $action -Principal $principal -Settings $settings -Force | Out-Null
