param([string]$Suite='all',[string]$Engine='D:\develop\game-tools\godot-4.8\Godot_v4.8-stable_win64_console.exe')
$ErrorActionPreference='Stop'
$dir=Join-Path $env:TEMP ("m16-qa-"+[guid]::NewGuid())
$old=@{}
Push-Location "$PSScriptRoot\..\.."
try {
    foreach ($key in 'APPDATA','LOCALAPPDATA','TEMP','TMP') {
        $old[$key]=[Environment]::GetEnvironmentVariable($key)
        $path=New-Item -ItemType Directory -Path "$dir\$key"
        [Environment]::SetEnvironmentVariable($key,$path.FullName)
    }
    Write-Host $dir
    $cases=[ordered]@{
        import=''
        routes='m16_qa/routes'
        units='m16_qa/units'
        sources='m16_qa/sources'
        branches='integration/march_play'
        missions='integration/missions'
        optional='optional/routes'
        duos='bonds/test_duos'
        pair='pair_command/test_pair_command'
        careers='careers/test_careers'
        roster='company_roster/test_roster'
    }
    $markers=@{
        routes='M16_routes_OK'
        units='M16_units_OK'
        sources='M16_sources_OK'
        branches='MARCH_PLAY_OK'
        missions='MISSIONS_OK'
        optional='checks, failures 0'
        duos='checks, 0 failures'
        pair='checks, 0 failures'
        careers='checks, 0 failures'
        roster='checks, 0 failures'
    }
    if ($Suite -ne 'all' -and !$cases.Contains($Suite)) { throw $Suite }
    foreach ($name in $cases.Keys) {
        if ($Suite -ne 'all' -and $Suite -ne $name) { continue }
        $log="$dir\$name.log"
        $params=@('--headless','--path','game','--log-file',$log)
        if ($name -eq 'import') { $params+='--import' }
        else { $params+=@('--fixed-fps','60','--script',"../tests/$($cases[$name]).gd",'--quit-after','3600') }
        & $Engine @params
        $code=$LASTEXITCODE
        Write-Host "$name exit=$code"
        if ($code -ne 0 -or (Select-String -Path $log -Pattern 'ERROR') -or
            ($markers.ContainsKey($name) -and !(Select-String -Path $log -SimpleMatch $markers[$name]))) { throw $log }
    }
} finally {
    foreach ($key in $old.Keys) { [Environment]::SetEnvironmentVariable($key,$old[$key]) }
    Pop-Location
}
