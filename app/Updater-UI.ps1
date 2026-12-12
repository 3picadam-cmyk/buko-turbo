# Window side of the updater and the tray extras. Dot-sourced after the tray icon exists.
$script:update=$null;$script:upTask=$null;$script:upWeb=$null;$script:upManual=$false
$script:upNext=(Get-Date).AddSeconds(5);$script:upTold='';$script:upBalloon=$false

function CheckForUpdate([switch]$Manual) {
    $script:upManual=[bool]$Manual
    if($script:upTask){return}
    $script:upNext=(Get-Date).AddHours(6)
    try{
        [Net.ServicePointManager]::SecurityProtocol=[Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $script:upWeb=New-Object Net.WebClient
        $script:upWeb.Encoding=[Text.Encoding]::UTF8
        $script:upWeb.Headers['User-Agent']='BukoTurbo'
        $script:upTask=$script:upWeb.DownloadStringTaskAsync($releaseApi)
    }catch{$script:upTask=$null}
}
function ShowUpdateButton {
    if(-not $script:update){$ui.Update.Visibility='Collapsed';return}
    $ui.Update.Content=T 'upButton' $script:update.Version
    $ui.Update.Visibility='Visible'
}
function Notify([string]$title,[string]$text,[switch]$Update) {
    $script:upBalloon=[bool]$Update
    $tray.ShowBalloonTip(10000,$title,$text,'Info')
}
# called once a second
function TickUpdate {
    if((Get-Date) -ge $script:upNext -and $script:appSet.CheckUpdates){CheckForUpdate}
    if($script:upTask -and $script:upTask.IsCompleted){
        $task=$script:upTask;$script:upTask=$null;$script:upWeb.Dispose()
        if($task.IsFaulted -or $task.IsCanceled){
            if($script:upManual){Notify 'BUKO Turbo' (T 'upFailed')}
            return
        }
        $kind=InstallKind
        $script:update=Get-UpdateInfo ($task.Result | ConvertFrom-Json) $appVersion $(if($kind -eq 'none'){'setup'}else{$kind})
        ShowUpdateButton
        if(-not $script:update -and $script:upManual){Notify 'BUKO Turbo' (T 'upNone' $appVersion)}
    }
    # tell once per version, and never on top of a running game
    if($script:update -and $script:upTold -ne $script:update.Version -and -not (GameRunning)){
        $script:upTold=$script:update.Version
        Notify (T 'upTitle' $script:update.Version) (T 'upClick') -Update
        AddLog (T 'upTitle' $script:update.Version)
    }
}
function StartUpdate {
    if(-not $script:update -or $script:job){return}
    if((InstallKind) -eq 'none'){Start-Process 'https://github.com/3picadam-cmyk/buko-turbo/releases/latest';return}
    if(GameRunning){Notify 'BUKO Turbo' (T 'closeGame');return}
    ShowMain;OpenLog
    New-Item -ItemType Directory -Path $updateDir -Force | Out-Null
    Remove-Item -LiteralPath $readyFile -ErrorAction SilentlyContinue
    $script:update | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $updateDir 'wanted.json') -Encoding UTF8
    StartJob 'DownloadUpdate'
}
# called when a job ends: a verified download closes the app and hands over to Apply-Update.ps1
function FinishUpdate {
    if(-not (Test-Path -LiteralPath $readyFile)){return}
    $ready=Get-Content -LiteralPath $readyFile -Raw -Encoding UTF8 | ConvertFrom-Json
    Remove-Item -LiteralPath $readyFile
    $script=Join-Path $updateDir 'Apply-Update.ps1'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Apply-Update.ps1') -Destination $script -Force
    Set-Content -LiteralPath (Join-Path $updateDir 'notes.txt') -Value $ready.Notes -Encoding UTF8
    AddLog (T 'upInstalling')
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script`" -AppPid $PID -File `"$($ready.File)`" -Dir `"$appRoot`" -Kind $(InstallKind) -Lang $($script:Lang)"
    $script:exiting=$true
    [Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown()
}
# after a restart: say how the last update went and what changed
function ReportUpdate {
    if(-not (Test-Path -LiteralPath $resultFile)){return}
    $result=(Get-Content -LiteralPath $resultFile -Raw).Trim()
    Remove-Item -LiteralPath $resultFile
    if($result -eq 'ok'){
        Notify 'BUKO Turbo' (T 'upDone' $appVersion)
        OpenLog
        $notes=Join-Path $updateDir 'notes.txt'
        if(Test-Path -LiteralPath $notes){AddLog (Get-Content -LiteralPath $notes -Raw -Encoding UTF8)}
        AddLog (T 'upDone' $appVersion)
    }else{Notify 'BUKO Turbo' (T 'upFailed');OpenLog;AddLog "$(T 'upFailed') ($result)"}
}

# ---- Tray extras ----
$runKey='HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
function AutoStartOn { [bool](Get-ItemProperty -LiteralPath $runKey -ErrorAction SilentlyContinue).'BUKO Turbo' }
function ToggleAutoStart {
    if(AutoStartOn){Remove-ItemProperty -LiteralPath $runKey -Name 'BUKO Turbo'}
    else{New-ItemProperty -LiteralPath $runKey -Name 'BUKO Turbo' -Value "`"$(Join-Path $appRoot 'BUKO Turbo.exe')`" -Hidden" -PropertyType String -Force | Out-Null}
    $menuItems.autoStart.Checked=AutoStartOn
}
# Text for a bug report: versions and hardware only, no names or paths.
function CopyReport {
    $gpu=@(GpuList | ForEach-Object {"$($_.Name) ($($_.Driver))"}) -join '; '
    $report=@(
        "BUKO Turbo $appVersion ($(InstallKind))"
        "Windows $([Environment]::OSVersion.Version)"
        "CPU: $(@(Get-CimInstance Win32_Processor)[0].Name.Trim())"
        "GPU: $gpu"
        "RAM: $([math]::Round([BukoGauge]::Ram()[1])) GB"
        "Screens: $([Windows.Forms.Screen]::AllScreens.Count)"
        "Language: $($script:Lang)"
        "Pending restore: $(HasPendingRestore)"
        "FPS helper task: $(TaskReady)"
    ) -join "`r`n"
    [Windows.Forms.Clipboard]::SetText($report)
    Notify 'BUKO Turbo' (T 'reportCopied')
}

$menuItems=@{}
foreach($item in @(
    @('update',{CheckForUpdate -Manual}),
    @('autoStart',{ToggleAutoStart}),
    @('report',{CopyReport}))){
    $entry=New-Object Windows.Forms.ToolStripMenuItem
    $entry.Add_Click($item[1])
    $menu.Items.Insert($menu.Items.Count-1,$entry)
    $menuItems[$item[0]]=$entry
}
$menuKey=@{update='upCheck';autoStart='autoStart';report='copyReport'}
function RefreshTrayTexts { foreach($k in $menuKey.Keys){$menuItems[$k].Text=T $menuKey[$k]} }
RefreshTrayTexts
$menuItems.autoStart.Checked=AutoStartOn
$menuItems.autoStart.Enabled=Test-Path -LiteralPath (Join-Path $appRoot 'BUKO Turbo.exe')
$tray.Add_BalloonTipClicked({if($script:upBalloon){$script:upBalloon=$false;StartUpdate}else{ShowMain}})
$ui.Update.Add_Click({StartUpdate})
