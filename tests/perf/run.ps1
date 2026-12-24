param(
    [string]$Godot = 'D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe',
    [switch]$Render
)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$name = 'coa-perf-' + [guid]::NewGuid().ToString('N')
$tmp = Join-Path ([IO.Path]::GetTempPath()) $name
$data = Join-Path $env:APPDATA $name
if ((Test-Path $tmp) -or (Test-Path $data)) { throw 'Unexpected existing test directory' }
New-Item -ItemType Directory -Path $tmp | Out-Null

function Invoke-BenchmarkStage([string]$Label, [string[]]$Options, [string]$Marker) {
    if (Test-Path "$tmp\game\perf.pid") { Remove-Item -LiteralPath "$tmp\game\perf.pid" }
    $outFile = Join-Path $tmp "$Label.out"
    $errFile = Join-Path $tmp "$Label.err"
    $start = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    $process = Start-Process -FilePath $Godot -WorkingDirectory $tmp -WindowStyle Hidden -PassThru `
        -ArgumentList ($Options + @('--', $name, "$start")) -RedirectStandardOutput $outFile -RedirectStandardError $errFile
    $null = $process.Handle
    $peak = 0
    while (!$process.WaitForExit(100)) {
        if (Test-Path "$tmp\game\perf.pid") {
            $engineId = Get-Content "$tmp\game\perf.pid" -First 1
            if ($engineId) {
                $engine = Get-Process -Id $engineId -ErrorAction SilentlyContinue
                if ($engine) { $peak = [Math]::Max([long]$peak, $engine.PeakWorkingSet64) }
            }
        }
    }
    $process.WaitForExit()
    $log = (Get-Content -Encoding UTF8 $outFile,$errFile) -join [Environment]::NewLine
    Write-Output "$Label exit=$($process.ExitCode)"
    if ($peak) { Write-Output "peak_working_set_bytes=$peak" }
    if ($process.ExitCode -ne 0 -or $log -match 'ERROR' -or $log -notmatch $Marker) {
        Write-Output ($log -split "`n" | Select-Object -Last 24)
        throw "$Label failed"
    }
    $log -split "`n" | Where-Object { $_ -match 'board checks|PERF|_OK|WARNING|OpenGL|Godot Engine' }
}

try {
    Copy-Item -LiteralPath "$repo\game" -Destination "$tmp\game" -Recurse -Exclude '.godot','override.cfg'
    $config = "$tmp\game\project.godot"
    $source = [IO.File]::ReadAllText($config)
    if (!$source.Contains('[application]') -or $source.Contains('custom_user_dir')) { throw 'Check isolation settings' }
    $settings = "[application]`nconfig/use_custom_user_dir=true`nconfig/custom_user_dir_name=`"$name`""
    [IO.File]::WriteAllText($config, $source.Replace('[application]', $settings))
    New-Item -ItemType Directory "$tmp\tests" | Out-Null
    Copy-Item "$repo\tests\integration" "$tmp\tests" -Recurse
    Copy-Item "$repo\tests\map" "$tmp\tests" -Recurse
    Copy-Item $PSScriptRoot "$tmp\tests" -Recurse
    Invoke-BenchmarkStage 'import' @('--headless','--path','game','--import') 'Godot Engine'
    $fixed = @('--fixed-fps','60','--quit-after','3600')
    $board = @('--path','game','--script','../tests/map/test_board.gd') + $fixed
    Invoke-BenchmarkStage 'map' (@('--headless') + $board) 'board checks=\d+ failures=0'
    Invoke-BenchmarkStage 'campaign' (@('--headless','--path','game','--script','../tests/integration/campaign.gd') + $fixed) 'CAMPAIGN_OK'
    $profile = @('--path','game','--script','../tests/perf/profile.gd')
    Invoke-BenchmarkStage 'headless' (@('--headless') + $profile + $fixed) 'PERF_OK headless'
    if ($Render) {
        $grid = @('--path','game','--script','../tests/perf/grid.gd') + $fixed
        Invoke-BenchmarkStage 'grid' ($grid + @('--resolution','1280x720')) 'GRID_OK'
        Invoke-BenchmarkStage 'grid1080' ($grid + @('--fullscreen','--resolution','1920x1080')) 'GRID_OK'
        Invoke-BenchmarkStage 'pixels' ($board + @('--resolution','1280x720')) 'board checks=\d+ failures=0'
        Invoke-BenchmarkStage 'window' ($profile + @('--fullscreen','--resolution','1920x1080','--disable-vsync','--quit-after','3600')) 'PERF_OK windows'
    }
} finally {
    foreach ($dir in @($tmp, $data)) {
        if ((Split-Path $dir -Leaf) -eq $name -and (Test-Path -LiteralPath $dir)) {
            Remove-Item -LiteralPath $dir -Recurse -Force
        }
    }
}
