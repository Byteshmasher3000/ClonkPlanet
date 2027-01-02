param([Parameter(Mandatory)][string]$Godot)
$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot\.."
New-Item -ItemType Directory -Force build | Out-Null
Set-Content build/profile-phase.txt idle
$process = Start-Process -FilePath $Godot -WindowStyle Hidden -ArgumentList '--path . --resolution 1280x720 --log-file ./build/profile-run.log --quit-after 15000 res://tests/profile_benchmark.tscn' -PassThru
$timer = [Diagnostics.Stopwatch]::StartNew()
$rows = [Collections.Generic.List[object]]::new()
while (!$process.HasExited) {
    $process.Refresh()
    $key = (Get-Content build/profile-phase.txt -Raw -ErrorAction SilentlyContinue)
    if ($key -match '^[A-Za-z]+-\d-\d$') {
        $rows.Add([pscustomobject]@{key=$key;ms=$timer.ElapsedMilliseconds;cpu=$process.TotalProcessorTime.TotalMilliseconds;ram=$process.WorkingSet64/1MB})
    }
    Start-Sleep -Milliseconds 150
}
$rows | Export-Csv build/profile-process.csv -NoTypeInformation
if (!(Select-String 'PASS profile benchmark' build/profile-run.log)) {throw 'Benchmark incomplete'}
$frames = Import-Csv build/profile-frames.csv
$result = foreach ($frame in $frames) {
    $s = @($rows | Where-Object key -EQ $frame.key)
    if ($s.Count -lt 3) {throw "Missing samples $($frame.key)"}
    $cpu = 100*($s[-1].cpu-$s[0].cpu)/($s[-1].ms-$s[0].ms)/[Environment]::ProcessorCount
    $ram = $s | Measure-Object ram -Average -Maximum
    $frame | Add-Member -NotePropertyMembers @{cpu_pct=[math]::Round($cpu,2);ram_mib=[math]::Round($ram.Average,1);peak_mib=[math]::Round($ram.Maximum,1)} -PassThru
}
foreach ($entry in $result) {
    foreach ($metric in "cpu_pct","ram_mib","peak_mib") {
        $entry.$metric = $entry.$metric.ToString([Globalization.CultureInfo]::InvariantCulture)
    }
}
$result | Export-Csv build/profile-results.csv -NoTypeInformation
Get-Content build/profile-results.csv

