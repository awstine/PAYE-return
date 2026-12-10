$ErrorActionPreference = 'Stop'

$rootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$backendDir = Join-Path $rootDir 'backend'
$mobileDir = Join-Path $rootDir 'mobile'
$venvPython = Join-Path $backendDir '.venv\Scripts\python.exe'

Write-Host '==> Running backend tests...'
Push-Location $backendDir
try {
    if (Test-Path $venvPython) {
        & $venvPython -m pytest -v
    }
    else {
        python -m pytest -v
    }

    if ($LASTEXITCODE -ne 0) {
        throw "Backend tests failed with exit code $LASTEXITCODE."
    }
}
finally {
    Pop-Location
}

if (Get-Command flutter -ErrorAction SilentlyContinue) {
    Write-Host ''
    Write-Host '==> Running Flutter tests...'
    Push-Location $mobileDir
    try {
        flutter test
        if ($LASTEXITCODE -ne 0) {
            throw "Flutter tests failed with exit code $LASTEXITCODE."
        }
    }
    finally {
        Pop-Location
    }
}
else {
    Write-Host ''
    Write-Host "Skipping Flutter tests because 'flutter' is not installed in PATH."
}
