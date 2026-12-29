# Run alongside gui.ps1 -Candidate ... in the interactive guest's test folder.
param([Parameter(Mandatory)][ValidateSet('start','legacy','reopen')][string]$Stage)
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Test-Path "$PSScriptRoot\lab.pub")) {throw 'Wrong guest'}
$dir=$PSScriptRoot
if ($Stage -eq 'start') {
    $steps=@('open form.docx')
} elseif ($Stage -eq 'reopen') {
    $steps=@('open filled.docx','wait 5200','expect filled.docx','open items.xlsx','wait 3200',
        'expect items.xlsx','open review.pptx','wait 3500','expect review.pptx','shot check22','key %{F4}')
} else {
    # Begin after closing the PDF export result, with filled.docx active.
    foreach ($ext in 'doc','xls','ppt') {
        if (!(Test-Path "$dir\old.$ext") -or (Test-Path "$dir\new.$($ext)x")) {throw 'Check fixture folder'}
    }
    $steps=@(
        'expect filled.docx','key ^n','wait 1400','expect Document1','open old.doc','wait 2600','expect old.doc',
        'key ^a','key ^c','key ^{TAB}','expect Document1','key ^v','wait 900','key ^{HOME}','key ^b',
        'paste M22 Writer ','key ^s','wait 1800',"paste $dir\new.docx",'key {ENTER}','wait 1800',
        'expect new.docx','shot newDoc','key ^w','wait 800','expect old.doc','key ^{HOME}','paste M22Doc ',
        'key ^s','wait 1500','key ^w','wait 700','open old.doc','wait 1700','expect old.doc','shot docAgain',
        'key ^w','wait 700','open new.docx','wait 1600','expect new.docx','shot newAgain','key ^w','wait 700',
        'open old.xls','wait 2200','expect old.xls','key ^{HOME}','key {RIGHT}','key 42','key {ENTER}',
        'key ^s','wait 1800','key ^w','wait 800','open old.xls','wait 1800','expect old.xls','shot xlsAgain',
        'key ^n','wait 2000','expect Book1','paste Book22','key {ENTER}','key ^s','wait 1500',
        "paste $dir\new.xlsx",'key {ENTER}','wait 1800','expect new.xlsx','key ^w','wait 800','open new.xlsx',
        'wait 2000','expect new.xlsx','shot bookAgain','key ^w','wait 600','expect old.xls','key ^w','wait 800',
        'open old.ppt','wait 2700','expect old.ppt','click 738,389','key {END}','paste  M22Slide','key {ESC}',
        'key ^s','wait 1600','key ^w','wait 800','open old.ppt','wait 2000','expect old.ppt','shot pptAgain',
        'key {F5}','wait 1800','shot pptShow','key {ESC}','wait 800','key ^n','wait 1700','expect Presentation1',
        'click 747,385','paste Deck22','key {ESC}','key ^s','wait 1800',"paste $dir\new.pptx",'key {ENTER}',
        'wait 1900','expect new.pptx','key ^w','wait 800','open new.pptx','wait 1800','expect new.pptx',
        'shot deckAgain','key %{F4}'
    )
}
@{id=$Stage; steps=$steps} | ConvertTo-Json | Set-Content "$dir\portable.tmp" -Encoding UTF8
Move-Item "$dir\portable.tmp" "$dir\steps.json"
