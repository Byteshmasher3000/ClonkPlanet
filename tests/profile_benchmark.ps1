param([Parameter(Mandatory)][string]$Godot, [switch]$Uncapped)
$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot\.."
New-Item -ItemType Directory -Force build | Out-Null
$prefix = if ($Uncapped) { "build/uncapped-" } else { "build/profile-" }
$mode = if ($Uncapped) { " -- --uncapped" } else { "" }
Set-Content "${prefix}phase.txt" idle
$process = Start-Process -FilePath $Godot -WindowStyle Hidden -ArgumentList "--path . --resolution 1280x720 --log-file ./${prefix}run.log --quit-after 180000 res://tests/profile_benchmark.tscn$mode" -PassThru
$timer = [Diagnostics.Stopwatch]::StartNew()
$rows = [Collections.Generic.List[object]]::new()
while (!$process.HasExited) {
    $process.Refresh()
    $key = (Get-Content "${prefix}phase.txt" -Raw -ErrorAction SilentlyContinue)
    if ($key -match '^[A-Za-z]+-\d-\d$') {
        $rows.Add([pscustomobject]@{key=$key;ms=$timer.ElapsedMilliseconds;cpu=$process.TotalProcessorTime.TotalMilliseconds;ram=$process.WorkingSet64/1MB})
    }
    Start-Sleep -Milliseconds 150
}
$rows | Export-Csv "${prefix}process.csv" -NoTypeInformation
if (!(Select-String 'PASS profile benchmark' "${prefix}run.log")) {throw 'Benchmark incomplete'}
$frames = Import-Csv "${prefix}frames.csv"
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
$result | Export-Csv "${prefix}results.csv" -NoTypeInformation
Get-Content "${prefix}results.csv"
