$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Get-Process -Id $PID).SessionId) {throw 'Wrong desktop'}
Start-Transcript "$PSScriptRoot\layout.log"
try {
    $writer=New-Object -ComObject KWPS.Application
    $writer.Visible=$true
    $doc=$writer.Documents.Add()
    try {
        $sel=$writer.Selection
        $sel.Font.Size=18
        $sel.TypeText('Page one')
        $sel.InsertBreak(7)
        $sel.TypeText('Page two')
        if ($doc.Characters.Item(1).Font.Size -ne 18 -or $doc.ComputeStatistics(2) -ne 2) {throw 'Page layout'}
        '18 pt, two pages'
    } finally {$doc.Close(0); $writer.Quit()}
    $et=New-Object -ComObject KET.Application
    $et.Visible=$true
    $book=$et.Workbooks.Add()
    try {
        $sheet=$book.Worksheets.Item(1)
        $sheet.Range('A1').Value2=12
        $sheet.Range('A2').Value2=34
        $chart=$sheet.ChartObjects().Add(40,40,300,200).Chart
        $chart.SetSourceData($sheet.Range('A1:A2'))
        if ($chart.SeriesCollection().Count -ne 1) {throw 'Chart data'}
        'Chart with one series'
        if (Test-Path "$PSScriptRoot\minimal-local.json") {
            $picture=$sheet.Shapes.AddPicture("$PSScriptRoot\mark.png",0,-1,10,250,120,60)
            $name=$picture.Name
            $book.SaveAs("$PSScriptRoot\picture.xlsx",51)
            $book.Close($false)
            $book=$et.Workbooks.Open("$PSScriptRoot\picture.xlsx")
            if ($book.Worksheets.Item(1).Shapes.Item($name).Type -ne 13) {throw 'Missing embedded picture'}
            'Spreadsheet picture reopened'
        }
    } finally {$book.Close($false); $et.Quit()}
} finally {Stop-Transcript}
