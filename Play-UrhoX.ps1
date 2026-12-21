param(
    [int]$Width=1280,
    [int]$Height=720,
    [string]$Runtime,
    [switch]$Smoke
)
$ErrorActionPreference="Stop"
if (-not $Runtime) {
    $install=Join-Path $HOME ".taptap-maker/runtime/installation.json"
    if (-not (Test-Path -LiteralPath $install)) {
        throw "UrhoXRuntime is missing. Pass -Runtime with its full executable path."
    }
    $Runtime=(Get-Content -LiteralPath $install -Encoding utf8 -Raw | ConvertFrom-Json).executable
}
Push-Location -LiteralPath $PSScriptRoot
try {
    $options=@()
    if ($Smoke) {
        $folder=Join-Path $PSScriptRoot ".tmp/urhox"
        New-Item -ItemType Directory -Path $folder -Force | Out-Null
        $options=@("-validate","-validate-frames=60","-validate-timeout=30",
            "-validate-output=$folder/launcher.json","-screenshot=$folder/launcher.png","-screenshot-frame=55")
    }
    & $Runtime main.lua "-tapcode_dir=$PSScriptRoot" -skip_login "-p=Res" -w "-width=$Width" "-height=$Height" @options | Out-Host
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
