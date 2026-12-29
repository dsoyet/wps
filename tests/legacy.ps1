$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Get-Process -Id $PID).SessionId) {throw 'Wrong guest'}
Set-Location $PSScriptRoot
Start-Transcript legacy.log
$dir=$PSScriptRoot
foreach ($id in 'KWPS','KET','KWPP') {
    $app=$null
    try {
        "$id launch"
        $app=New-Object -ComObject "$id.Application"
        $app.Visible=$true
        switch ($id) {
            KWPS {
                $doc=$app.Documents.Add()
                $sel=$app.Selection
                $sel.Font.Bold=1
                $sel.TypeText('测试 Writer 23196')
                $sel.TypeParagraph()
                $sel.InlineShapes.AddPicture("$dir\mark.png") | Out-Null
                $sel.EndKey(6) | Out-Null
                $sel.TypeParagraph()
                $table=$doc.Tables.Add($sel.Range,2,2)
                $table.Cell(1,1).Range.Text='Blue'
                $doc.SaveAs("$dir\new.docx",12)
                $doc.Close(0)
                $doc=$app.Documents.Open("$dir\new.docx")
                if ($doc.Content.Text -notmatch '测试 Writer' -or $doc.Tables.Count -ne 1 -or $doc.InlineShapes.Count -ne 1 -or !$doc.Characters.Item(1).Font.Bold) {throw 'W01 structure'}
                'W01 reopened'
                $doc.SaveAs("$dir\old.doc",0)
                $doc.Close(0)
                $doc=$app.Documents.Open("$dir\old.doc")
                $doc.Tables.Item(1).Cell(2,2).Range.Text='修改'
                $doc.Save()
                $doc.Close(0)
                $doc=$app.Documents.Open("$dir\old.doc")
                if ($doc.Content.Text -notmatch '修改' -or $doc.InlineShapes.Count -ne 1 -or !$doc.Characters.Item(1).Font.Bold) {throw 'W03 structure'}
                'W03 reopened'
                $doc.Close(0)
            }
            KET {
                $book=$app.Workbooks.Add()
                $sheet=$book.Worksheets.Item(1)
                $sheet.Range('A1').Value2='测试'
                $sheet.Range('A1').Font.Bold=$true
                $book.SaveAs("$dir\old.xls",56)
                $book.Close($false)
                $book=$app.Workbooks.Open("$dir\old.xls")
                $book.Worksheets.Item(1).Range('B1').Value2=42
                $book.SaveAs("$dir\edited.xls",56)
                $book.Close($false)
                $book=$app.Workbooks.Open("$dir\edited.xls")
                $sheet=$book.Worksheets.Item(1)
                if ($sheet.Range('A1').Value2 -ne '测试' -or !$sheet.Range('A1').Font.Bold -or $sheet.Range('B1').Value2 -ne 42) {throw 'E03 structure'}
                'E03 reopened'
                $book.Close($false)
            }
            KWPP {
                $deck=$app.Presentations.Add()
                $slide=$deck.Slides.Add(1,1)
                $slide.Shapes.Title.TextFrame.TextRange.Text='测试 Test'
                $slide.Shapes.AddPicture("$dir\mark.png",0,-1,120,220,120,60) | Out-Null
                $deck.SaveAs("$dir\new.pptx",24)
                $deck.SaveAs("$dir\old.ppt",1)
                $deck.Close()
                $deck=$app.Presentations.Open("$dir\old.ppt")
                $deck.Slides.Item(1).Shapes.Title.TextFrame.TextRange.Text='修改 23196'
                $deck.Save()
                $deck.Close()
                $deck=$app.Presentations.Open("$dir\old.ppt")
                if ($deck.Slides.Item(1).Shapes.Title.TextFrame.TextRange.Text -notmatch '修改' -or $deck.Slides.Item(1).Shapes.Count -lt 3) {throw 'P01 structure'}
                'P01 reopened'
                $show=$deck.SlideShowSettings.Run()
                Start-Sleep 2
                $show.View.Exit()
                $deck.Close()
            }
        }
        $app.Quit()
        "$id success"
    } catch {
        "$id failed $_ $($_.ScriptStackTrace)"
    }
}
Stop-Transcript
