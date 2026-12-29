if ($env:COMPUTERNAME -ne 'WPS-LAB') {throw 'Wrong guest'}
Get-Process | Where-Object Path -like '*Kingsoft*' | ForEach-Object {
    $proc=$_
    $_.Modules | Where-Object FileName -like '*Kingsoft*' | ForEach-Object {
        [pscustomobject]@{id=$proc.Id;name=$proc.Name;module=$_.ModuleName;path=$_.FileName}
    }
} | Export-Csv "$PSScriptRoot\$($args[0]).csv" -NoTypeInformation -Encoding UTF8
