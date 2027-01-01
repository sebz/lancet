# Checks, tests, lints and builds lancet.exe. Needs `blood` on PATH and BLOOD_CC set to clang.exe.
$ProgressPreference = "SilentlyContinue"
Set-Location $PSScriptRoot
$failed = 0
foreach ($step in "check", "test", "lint", "build lancet.main -o lancet.exe") {
  cmd /c "blood $step 2>&1"; "$($step.Split(' ')[0]) $LASTEXITCODE"
  if ($LASTEXITCODE) { $failed = 1 }
}
exit $failed
