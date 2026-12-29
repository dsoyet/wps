# Resume with filled.docx active after checking the default application prompt.
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB') {throw 'Wrong guest'}
$dir=$PSScriptRoot
$steps=@(
    'key ^{END}','shot w02reopen','open items.xlsx','wait 5000',
    'click 138,270','key 5','key {ENTER}','shot e01','click 200,711','click 73,248','paste 复核',
    'key {ENTER}','key ^s','wait 1000','shot total','click 138,714','click 178,55','wait 1300',
    'shot epreview','click 1023,687','wait 2000',"paste $dir\sheet.pdf",'key {ENTER}','wait 3000',
    'key {ESC}','wait 700','key ^s','open review.pptx','wait 5000',
    'click 721,241','key {END}','paste  测试 23196','key {ESC}','key ^s','wait 1000','key {F5}','wait 2500',
    'shot p01','key {RIGHT}','wait 1000','shot p02','key {ESC}','wait 1000','click 178,55','wait 1300',
    'shot ppreview','click 1043,563','wait 2100',"paste $dir\slides.pdf",'key {ENTER}','wait 3000',
    'key {ESC}','wait 800','key ^w','wait 900','open review.pptx','wait 2200',
    'shot p-reopen','key ^w','wait 600','key ^w','wait 800','open items.xlsx','wait 2000',
    'shot e-reopen','key ^w','wait 800','click 126,54','wait 1600','click 835,542','click 904,508',
    'wait 2600','shot export'
)
@{id='rest';steps=$steps} | ConvertTo-Json | Set-Content "$dir\steps.json" -Encoding UTF8
