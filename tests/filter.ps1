$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Get-Process -Id $PID).SessionId) {throw 'Wrong desktop'}
Set-Location $PSScriptRoot
Start-Transcript filter.log
$app=New-Object -ComObject KET.Application
$app.Visible=$true
$book=$app.Workbooks.Open("$PSScriptRoot\items.xlsx")
try {
    $sheet=$book.Worksheets.Item('Items')
    $sheet.Range('A2:C4').AutoFilter(1,'Blue') | Out-Null
    if ($sheet.Rows.Item(3).Hidden -or !$sheet.Rows.Item(4).Hidden) {throw 'Filter did not isolate Blue'}
    'Filtered Blue'
    $sheet.ShowAllData()
    if ($sheet.Rows.Item(4).Hidden) {throw 'Filter not cleared'}
    $cell=$sheet.Range('B3')
    $cell.Value2=0
    if ($cell.Validation.Value -ne $false) {throw 'Invalid input not recognized'}
    $cell.Value2=5
    if ($cell.Validation.Value -ne $true) {throw 'Valid input not recognized'}
    'Validation recognized both bounds'
} finally {
    $book.Close($false)
    $app.Quit()
    Stop-Transcript
}
