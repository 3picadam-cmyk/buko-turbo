# Draws the installer and README artwork (run once; results are committed).
Add-Type -AssemblyName System.Drawing
$root=Split-Path $PSScriptRoot
function Color($hex){[Drawing.ColorTranslator]::FromHtml($hex)}
function Canvas($w,$h){
    $b=New-Object Drawing.Bitmap($w,$h);$g=[Drawing.Graphics]::FromImage($b)
    $g.SmoothingMode='AntiAlias';$g.TextRenderingHint='AntiAliasGridFit'
    $g.FillRectangle((New-Object Drawing.Drawing2D.LinearGradientBrush((New-Object Drawing.Point(0,0)),(New-Object Drawing.Point($w,$h)),(Color '#1A0B2E'),(Color '#08090F'))),0,0,$w,$h)
    return $b,$g
}
# neon lightning bolt centred at x,y with the given height
function Bolt($g,$x,$y,$size){
    $p=@(@(0.12,-0.5),@(-0.28,0.08),@(-0.02,0.08),@(-0.14,0.5),@(0.28,-0.1),@(0.02,-0.1)) | ForEach-Object {New-Object Drawing.PointF(($x+$_[0]*$size),($y+$_[1]*$size))}
    $brush=New-Object Drawing.Drawing2D.LinearGradientBrush((New-Object Drawing.PointF($x,($y-$size/2))),(New-Object Drawing.PointF($x,($y+$size/2))),(Color '#FF2D6F'),(Color '#FFC23D'))
    $g.FillPolygon($brush,[Drawing.PointF[]]$p)
}
function Ring($g,$x,$y,$r,$width){
    $pen=New-Object Drawing.Pen((Color '#FF2D6F'),$width);$pen.DashPattern=[single[]](9,3,1,3)
    $g.DrawEllipse($pen,($x-$r),($y-$r),2*$r,2*$r)
}
function Text($g,$string,$size,$color,$x,$y,$center=$true,$style='Bold'){
    $font=New-Object Drawing.Font('Bahnschrift',$size,[Drawing.FontStyle]$style,[Drawing.GraphicsUnit]::Pixel)
    $format=New-Object Drawing.StringFormat
    if($center){$format.Alignment='Center'}
    $g.DrawString($string,$font,(New-Object Drawing.SolidBrush((Color $color))),[single]$x,[single]$y,$format)
}
# wizard side image (2x)
$b,$g=Canvas 328 628
Ring $g 164 220 118 7;Bolt $g 164 220 150
Text $g 'BUKO' 62 '#FF5A36' 164 390
Text $g 'TURBO' 46 '#F2F3FF' 164 455 -style Regular
Text $g 'Boost. Play. Restore.' 19 '#8E92B2' 164 560 -style Regular
$b.Save("$PSScriptRoot\wizard.bmp",[Drawing.Imaging.ImageFormat]::Bmp)
# wizard corner image (2x)
$b,$g=Canvas 110 116
Bolt $g 55 58 92
$b.Save("$PSScriptRoot\small.bmp",[Drawing.Imaging.ImageFormat]::Bmp)
# README banner
$b,$g=Canvas 1280 360
Ring $g 1040 180 130 9;Bolt $g 1040 180 170
Text $g 'BUKO' 118 '#FF2D6F' 76 66 $false
Text $g 'TURBO' 118 '#F2F3FF' 402 66 $false 'Regular'
Text $g 'Reversible game boost for Windows 10 and 11' 33 '#8E92B2' 84 210 $false 'Regular'
Text $g 'FPS overlay  |  CPU boost plan  |  6 languages  |  no injection' 25 '#2BF5C6' 84 265 $false 'Regular'
$b.Save("$root\assets\banner.png",[Drawing.Imaging.ImageFormat]::Png)
