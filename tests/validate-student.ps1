param(
    [int]$Width=844,
    [int]$Height=390,
    [ValidateSet("drive","center","coach","rear","pause","right","fail","pass")]
    [string]$Case="pass"
)
$ErrorActionPreference="Stop"
$root=(Resolve-Path "$PSScriptRoot/..").Path
$out=Join-Path $root ".tmp/urhox"
New-Item -ItemType Directory -Path $out -Force | Out-Null
$runtime=(Get-Content -Raw -Encoding utf8 "$HOME/.taptap-maker/runtime/installation.json" | ConvertFrom-Json).executable
$python="$HOME/.taptap-maker/lua-lsp-venv/Scripts/python.exe"
$silent="$HOME/.codex/skills/minigame-ui-spec/scripts/silent_preview_validate.py"
$frames=@{drive=40;center=16;coach=26;rear=36;pause=46;right=56;fail=66;pass=45}[$Case]
$stem=Join-Path $out "$Width-$Case"
$extra=@()
if ($Case -ne "drive") {
    $test=if ($Case -eq "pass") {"student_runtime.lua"} else {"student_views.lua"}
    $extra+="-validate-test=$PSScriptRoot\$test"
}
# Windows PowerShell wraps native stderr as errors even on a zero exit code.
$ErrorActionPreference="Continue"
& $python $silent --wrapper-cwd $root --wrapper-timeout 50 --exec $runtime main.lua "-tapcode_dir=$root" -skip_login "-p=Res" "-log=info" -w "-width=$Width" "-height=$Height" -nosound -validate "-validate-frames=$frames" "-validate-timeout=35" "-validate-output=$stem.json" "-screenshot=$stem.png" "-screenshot-frame=$($frames-2)" @extra 2>&1 | Out-File "$stem.log" -Encoding utf8
$ErrorActionPreference="Stop"
if ($LASTEXITCODE -ne 0) { throw "Runtime failed. See $stem.log" }
$r=Get-Content -Raw -Encoding utf8 "$stem.json" | ConvertFrom-Json
if ($r.result -ne "PASS" -or $r.summary.total_errors -or $r.component_census.Camera -ne 5 -or
    ($Case -ne "drive" -and ($r.test_result -ne "PASSED" -or $r.test_assertions.passed -lt 1)) -or
    -not (Test-Path -LiteralPath "$stem.png")) { throw "Check $stem.json" }
"$Width x $Height $Case $($r.result), $($r.test_assertions.passed) assertions"
