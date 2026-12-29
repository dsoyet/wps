# Run inside the dedicated desktop after approving the vendor dialog.
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB') {throw 'Wrong guest'}
$dir=$PSScriptRoot
foreach ($file in 'filled.docx','writer.pdf','sheet.pdf','slides.pdf','filled.pdf') {
    if (Test-Path "$dir\$file") {throw "Existing output $file"}
}
$steps=@(
    'key ^{END}','paste 验收 Sample 23196','key ^z','key ^y','shot w02-edit','key {F12}','wait 1600',
    "paste $dir\filled.docx",'key {ENTER}','wait 2000','key ^p','wait 1500',
    'click 416,365','paste 1-2','shot r01-w','click 754,644','wait 4800',
    'expect 将打印输出另存为',"paste $dir\writer.pdf",'key {ENTER}','wait 4000','expect filled.docx',
    'click 178,55','wait 1200','shot wpreview',
    'key {ESC}','wait 800','key ^w','wait 1600','open filled.docx','wait 3000','shot prompt'
)
@{id='writer';steps=$steps} | ConvertTo-Json | Set-Content "$dir\steps.json" -Encoding UTF8
