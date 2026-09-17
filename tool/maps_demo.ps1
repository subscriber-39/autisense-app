param([ValidateSet('run', 'build')][string]$Action = 'run')
$ErrorActionPreference = 'Stop'
$projectDirectory = Split-Path -Parent $PSScriptRoot
$configurationPath = Join-Path $projectDirectory '.env.maps-demo.json'
if (-not (Test-Path -LiteralPath $configurationPath)) {
    throw 'Save the local Demo Key in .env.maps-demo.json first. See MAPS_INTEGRATION.md.'
}
try {
    $configuration = Get-Content -LiteralPath $configurationPath -Raw | ConvertFrom-Json
} catch {
    throw 'The local Maps configuration is not valid JSON.'
}
if ([string]::IsNullOrWhiteSpace($configuration.AUTISENSE_MAPS_DEMO_KEY) -or
    $configuration.AUTISENSE_MAPS_DEMO_KEY -eq 'YOUR_DEMO_KEY') {
    throw 'The local Maps configuration needs a real Demo Key.'
}
# Pass the ignored filename, never the actual value, on the process command line.
Push-Location $projectDirectory
try {
    # Successful Gradle warnings can become error records in Windows PowerShell.
    # Determine the Flutter result from its native exit code instead.
    $ErrorActionPreference = 'Continue'
    # Gradle's Windows wrapper echoes command arguments when DEBUG is set.
    $previousDebug = $env:DEBUG
    $env:DEBUG = ''
    if ($Action -eq 'build') {
        & flutter build apk --debug "--dart-define-from-file=$configurationPath"
    } else {
        & flutter run "--dart-define-from-file=$configurationPath"
    }
    $commandExitCode = $LASTEXITCODE
} finally {
    $env:DEBUG = $previousDebug
    Pop-Location
}
exit $commandExitCode
