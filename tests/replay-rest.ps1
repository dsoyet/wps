# Resume with filled.docx active after checking the default application prompt.
param([switch]$FromSheet,[switch]$FromSlides,[switch]$OriginalWin11)
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB') {throw 'Wrong guest'}
$dir=$PSScriptRoot
$printTitle=if ((Get-UICulture).Name -eq 'en-US') {'Save Print Output As'} else {'将打印输出另存为'}
$steps=@()
if (!$FromSheet -and !$FromSlides) {$steps+=@('expect filled.docx','key ^{END}','shot w02reopen','open items.xlsx','wait 5000')}
if (!$FromSlides) {
    $steps+=@(
        'expect items.xlsx','click 138,270','key 5','key {ENTER}','shot e01','click 200,711','click 73,248','paste 复核',
        'key {ENTER}','key ^s','wait 1000','shot total','click 138,714','click 165,55','wait 1300',
        'shot epreview','click 1023,687','wait 4800',"expect $printTitle","paste $dir\sheet.pdf",'key {ENTER}','wait 4000',
        'expect items.xlsx','printed sheet.pdf','key {ESC}','wait 700','key ^s','open review.pptx','wait 5000'
    )
}
$steps+=@(
    'expect review.pptx','click 129,275','wait 900',
    'click 721,241','key {END}','paste  测试 23196','key {ESC}','key ^s','wait 1000','key {F5}','wait 2500',
    'shot p01','key {RIGHT}','wait 1000','shot p02','key {ESC}','wait 1000','click 165,55','wait 1300',
    'shot ppreview','click 1043,563','wait 4800',"expect $printTitle","paste $dir\slides.pdf",'key {ENTER}','wait 4000',
    'expect review.pptx','printed slides.pdf','key {ESC}','wait 800','key ^w','wait 900','open review.pptx','wait 2200',
    'expect review.pptx','shot p-reopen','key ^w','wait 900','expect items.xlsx','key ^w','wait 800','open items.xlsx','wait 2000',
    'expect items.xlsx','shot e-reopen','key ^w','wait 900','expect filled.docx','click 112,54','wait 1600'
)
if ($OriginalWin11) {
    # The original export window has no caption. Check the screenshot
    # and finish the export interactively instead of clicking blindly.
    $steps+='shot origexport'
} elseif (Test-Path "$dir\deep.json") {
    $steps+=@('expect Export PDF File','click 753,592','wait 3200','expect Export to PDF File','shot export')
} else {
    $steps+=@('click 835,542','click 904,508',
        'wait 2600','shot export')
    $steps=$steps -replace 'click 165,55','click 178,55' -replace 'click 112,54','click 126,54'
}
@{id='rest';steps=$steps} | ConvertTo-Json | Set-Content "$dir\steps.json" -Encoding UTF8
