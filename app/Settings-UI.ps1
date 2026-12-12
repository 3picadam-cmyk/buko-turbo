# Program settings tab, log view and footer highlighting.
$appFile=Join-Path $stateDir 'app.json'
$script:appSet=@{CheckUpdates=$true;Summary=$true;CloseToTray=$true}
try{if(Test-Path -LiteralPath $appFile){
    $j=Get-Content -LiteralPath $appFile -Raw | ConvertFrom-Json
    foreach($k in @($script:appSet.Keys)){if($null -ne $j.$k){$script:appSet[$k]=[bool]$j.$k}}
}}catch{}
function SaveAppSettings { $script:appSet | ConvertTo-Json | Set-Content -LiteralPath $appFile -Encoding UTF8 }

# ---- Footer: the open view is highlighted ----
$script:view=''
function MarkFooter {
    foreach($n in 'Details','Preview','Report','Heavy','Check'){$ui[$n].Background=Brush $(if($script:view -eq $n){'#C4245A'}else{'#171927'})}
    $ui.Overlay.Background=Brush $(if($script:settings.ShowOverlay){'#C4245A'}else{'#171927'})
}
$viewTitles=@{Details='bLog';Preview='bPreview';Report='bReport';Heavy='bHeavy';Check='bCheck'}
function ShowView([string]$view,[switch]$Clear) {
    if($Clear -and -not $script:job){$ui.LogBox.Clear()}
    $script:view=$view
    $ui.LogTitle.Text=T $viewTitles[$view]
    $ui.LogCard.Visibility='Visible';MarkFooter
}
function OpenLog { ShowView 'Details' }
function CloseLog { $script:view='';$ui.LogCard.Visibility='Collapsed';MarkFooter }
$ui.LogBack.Add_Click({CloseLog})
$ui.LogCopy.Add_Click({if($ui.LogBox.Text){[Windows.Clipboard]::SetText($ui.LogBox.Text)}})
$ui.Details.Add_Click({if($script:view -eq 'Details'){CloseLog}else{OpenLog}})
$window.Add_PreviewKeyDown({param($s,$e)
    if($e.Key -ne 'Escape' -or $script:capture){return}
    if($speedView.Visibility -eq 'Visible'){CloseSpeed;$e.Handled=$true}
    elseif($specView.Visibility -eq 'Visible'){$specView.Visibility='Collapsed';$e.Handled=$true}
    elseif($scanView.Visibility -eq 'Visible'){if(-not $script:job){CloseScan};$e.Handled=$true}
    elseif($ui.LogCard.Visibility -eq 'Visible'){CloseLog;$e.Handled=$true}
})

# ---- Settings tab ----
function ShowAppPanel {
    $script:filling=$true
    $ui.AsStart.IsChecked=AutoStartOn;$ui.AsStart.IsEnabled=Test-Path -LiteralPath (Join-Path $appRoot 'BUKO Turbo.exe')
    $ui.AsUpdate.IsChecked=$script:appSet.CheckUpdates
    $ui.AsSummary.IsChecked=$script:appSet.Summary
    $ui.AsTray.IsChecked=$script:appSet.CloseToTray
    $ui.AsVersion.Text="BUKO Turbo v$appVersion"
    $script:filling=$false
}
$ui.AsStart.Add_Click({ToggleAutoStart;ShowAppPanel})
foreach($pair in @(@('AsUpdate','CheckUpdates'),@('AsSummary','Summary'),@('AsTray','CloseToTray'))){
    $ui[$pair[0]].Tag=$pair[1]
    $ui[$pair[0]].Add_Click({param($s,$e) $script:appSet[$s.Tag]=[bool]$s.IsChecked;SaveAppSettings})
}
$ui.AsCheck.Add_Click({CheckForUpdate -Manual})
$ui.AsShortcut.Add_Click({
    $shell=New-Object -ComObject WScript.Shell
    $link=$shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'BUKO Turbo.lnk'))
    $link.TargetPath=Join-Path $appRoot 'BUKO Turbo.exe';$link.WorkingDirectory=$appRoot
    $link.Save();Notify 'BUKO Turbo' (T 'asShortcutDone')
})
$ui.AsTemp.Add_Click({
    if($script:job){return}
    $answer=[Windows.MessageBox]::Show($window,(T 'tempAsk'),'BUKO Turbo','YesNo','Warning')
    if($answer -eq 'Yes'){ShowView 'Details' -Clear;StartJob 'CleanTemp'}
})
$ui.AsReport.Add_Click({CopyReport})
$ui.AsFolder.Add_Click({Start-Process explorer.exe -ArgumentList "`"$stateDir`""})
$ui.AsWeb.Add_Click({Start-Process 'https://github.com/3picadam-cmyk/buko-turbo'})
