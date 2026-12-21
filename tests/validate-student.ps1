param(
    [int]$Width=844,
    [int]$Height=390,
    [ValidateSet("guide","drive","center","coach","rear","pause","right","fail","pass","high","low","map","left","voice","scene","side")]
    [string]$Case="pass"
)
$ErrorActionPreference="Stop"
$root=(Resolve-Path "$PSScriptRoot/..").Path
$out=Join-Path $root ".tmp/urhox"
New-Item -ItemType Directory -Path $out -Force | Out-Null
$runtime=(Get-Content -Raw -Encoding utf8 "$HOME/.taptap-maker/runtime/installation.json" | ConvertFrom-Json).executable
$python="$HOME/.taptap-maker/lua-lsp-venv/Scripts/python.exe"
$silent="$HOME/.codex/skills/minigame-ui-spec/scripts/silent_preview_validate.py"
$frames=@{guide=40;drive=19;center=16;coach=26;rear=36;pause=46;right=56;fail=66;pass=45;high=29;low=39;map=49;left=59;voice=85;scene=372;side=166}[$Case]
$stem=Join-Path $out "$Width-$Case"
$extra=@()
if ($Case -eq "guide") {
    $extra+="-validate-test=$PSScriptRoot\student_guide.lua"
} else {
    $test=if ($Case -eq "pass") {"student_runtime.lua"} elseif ($Case -eq "voice") {"student_voice.lua"} elseif ($Case -in "scene","side") {"student_scene.lua"} elseif ($Case -in "drive","low","high","map","left") {"student_cabin.lua"} else {"student_views.lua"}
    $extra+="-validate-test=$PSScriptRoot\$test"
}
if ($Case -ne "voice") { $extra+="-nosound" }
# Windows PowerShell wraps native stderr as errors even on a zero exit code.
$ErrorActionPreference="Continue"
& $python $silent --wrapper-cwd $root --wrapper-timeout 50 --exec $runtime main.lua "-tapcode_dir=$root" -skip_login "-p=Res" "-log=info" -w "-width=$Width" "-height=$Height" -validate "-validate-frames=$frames" "-validate-timeout=35" "-validate-output=$stem.json" "-screenshot=$stem.png" "-screenshot-frame=$($frames-2)" @extra 2>&1 | Out-File "$stem.log" -Encoding utf8
$ErrorActionPreference="Stop"
if ($LASTEXITCODE -ne 0) { throw "Runtime failed. See $stem.log" }
$r=Get-Content -Raw -Encoding utf8 "$stem.json" | ConvertFrom-Json
if ($r.result -ne "PASS" -or $r.summary.total_errors -or $r.component_census.Camera -ne 5 -or
    ($r.test_result -ne "PASSED" -or $r.test_assertions.passed -lt 1) -or
    -not (Test-Path -LiteralPath "$stem.png")) { throw "Check $stem.json" }
"$Width x $Height $Case $($r.result), $($r.test_assertions.passed) assertions"
