$out = "C:\Users\minea\AppData\Local\Temp\claude\d99d6a78dd27eb25\36c5f86b-c83a-456e-9682-647d16ac95eb\scratchpad\render"
Get-ChildItem $out -Filter *.png | Remove-Item -Force
$app = New-Object -ComObject PowerPoint.Application
$p = $app.Presentations.Open("F:\FACULTATE\Projects\mlrc_mpc\MPC_SS_vs_IO_presentation.pptx", $true, $false, $false)
$i = 1
foreach ($s in $p.Slides) { $s.Export("$out\s$('{0:D2}' -f $i).png", "PNG", 1600, 900); $i++ }
$p.Close(); $app.Quit()
