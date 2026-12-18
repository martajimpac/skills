#requires -Version 5.1
# ias test: ejecuta todos los tests de un proyecto mobile lo más rápido posible y resume
# el resultado. Lo invoca `ias test` (bin/ias-core.ps1); también se puede lanzar suelto:
#   powershell -File ias-test.ps1 -Arguments @('--rerun')
#
# Gradle (Android, KMP, JVM): una sola invocación de gradlew con el init script
# ias-test-init.gradle, que agrupa las tareas de test de todos los módulos en `iasTests`.
# Rápido porque: usa el daemon, --parallel, --build-cache, varios forks de JVM por módulo,
# solo el build type debug (no release) y, sin --rerun, Gradle salta los tests al día.
# Flutter: flutter test.
param([string[]]$Arguments = @())

$ErrorActionPreference = 'Stop'

function Say($text, $color = 'Cyan') { Write-Host "[IAS] $text" -ForegroundColor $color }
function Fail($text) { Write-Host "[ERROR] $text" -ForegroundColor Red; exit 1 }

function Show-TestHelp {
    Write-Host 'ias test [ruta] [opciones]'
    Write-Host '  Ejecuta todos los tests del proyecto (por defecto, los unitarios JVM de debug) y resume los fallos.'
    Write-Host '  --all              Unitarios y después instrumentados (necesita un dispositivo o emulador).'
    Write-Host '  --android          Solo los instrumentados (connected<Variant>AndroidTest).'
    Write-Host '  --module <m>       Solo ese módulo; repetible o separado por comas (app,shared).'
    Write-Host '  --tests <patrón>   Filtra clases o métodos (ej. "*ViewModelTest", "*.CartTest.given*").'
    Write-Host '  --variant <v>      Build type de Android (por defecto debug).'
    Write-Host '  --flavor <f>       Solo los variants de ese flavor.'
    Write-Host '  --rerun            Ejecuta los tests aunque Gradle los tenga al día o en caché.'
    Write-Host '  --forks <n>        JVMs de test en paralelo por módulo (por defecto, la mitad de los núcleos, máx. 4).'
    Write-Host '  --offline          Gradle sin red.'
    Write-Host '  --no-summary       No lee los informes XML al terminar.'
}

# --- Argumentos ---------------------------------------------------------------------------
$projectPath = $null
$runUnit = $true
$runInstrumented = $false
$modules = @()
$testFilter = $null
$variant = 'debug'
$flavor = $null
$rerun = $false
$forks = $null
$offline = $false
$summary = $true

function Get-OptionValue([string[]]$List, [int]$Index, [string]$Name) {
    if ($Index + 1 -ge $List.Count -or [string]::IsNullOrWhiteSpace($List[$Index + 1])) { Fail "Falta el valor de $Name." }
    return $List[$Index + 1]
}

$argList = @($Arguments | Where-Object { $_ -ne $null -and $_ -ne '' })
for ($i = 0; $i -lt $argList.Count; $i++) {
    $a = $argList[$i]
    switch -Regex ($a) {
        '^(--help|-h|help)$' { Show-TestHelp; exit 0 }
        '^--all$'            { $runUnit = $true; $runInstrumented = $true; continue }
        '^--android$'        { $runUnit = $false; $runInstrumented = $true; continue }
        '^--unit$'           { $runUnit = $true; $runInstrumented = $false; continue }
        '^--module$'         { $modules += (Get-OptionValue $argList $i $a) -split ','; $i++; continue }
        '^--tests$'          { $testFilter = Get-OptionValue $argList $i $a; $i++; continue }
        '^--variant$'        { $variant = Get-OptionValue $argList $i $a; $i++; continue }
        '^--flavor$'         { $flavor = Get-OptionValue $argList $i $a; $i++; continue }
        '^--forks$'          { $forks = Get-OptionValue $argList $i $a; $i++; if ($forks -notmatch '^\d+$' -or [int]$forks -lt 1) { Fail '--forks necesita un número mayor que 0.' }; continue }
        '^--rerun$'          { $rerun = $true; continue }
        '^--offline$'        { $offline = $true; continue }
        '^--no-summary$'     { $summary = $false; continue }
        '^-'                 { Fail "Opción desconocida: $a. Usa: ias test --help" }
        default {
            if ($projectPath) { Fail "Sobra el argumento: $a" }
            $projectPath = $a
        }
    }
}

if (-not $projectPath) { $projectPath = (Get-Location).Path }
if (-not (Test-Path -LiteralPath $projectPath -PathType Container)) { Fail "No existe la carpeta del proyecto: $projectPath" }
$projectPath = (Resolve-Path -LiteralPath $projectPath).Path

# Sube desde la carpeta indicada hasta encontrar la raíz del proyecto (gradlew o pubspec.yaml).
function Find-ProjectRoot([string]$Start) {
    $dir = Get-Item -LiteralPath $Start
    while ($dir) {
        if (Test-Path -LiteralPath (Join-Path $dir.FullName 'gradlew.bat')) { return @{ Kind = 'gradle'; Path = $dir.FullName } }
        if (Test-Path -LiteralPath (Join-Path $dir.FullName 'pubspec.yaml')) { return @{ Kind = 'flutter'; Path = $dir.FullName } }
        $dir = $dir.Parent
    }
    return $null
}

$project = Find-ProjectRoot $projectPath
if (-not $project) { Fail "No encuentro un proyecto Gradle (gradlew.bat) ni Flutter (pubspec.yaml) en $projectPath ni en sus carpetas padre." }
$root = $project.Path

# --- Resumen de resultados -----------------------------------------------------------------
function Show-TestSummary([string]$Root, [datetime]$Since) {
    $reports = @(Get-ChildItem -LiteralPath $Root -Recurse -File -Filter 'TEST-*.xml' -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -match '[\\/]build[\\/]' -and $_.LastWriteTime -ge $Since })
    if ($reports.Count -eq 0) {
        if ($testFilter -and $rerun) { Say "Ningún test coincide con --tests '$testFilter'." 'Yellow' }
        elseif ($testFilter) { Say "Ningún test nuevo: o no coincide ninguno con --tests '$testFilter' o Gradle los tenía al día (usa --rerun)." 'Yellow' }
        else { Say 'No se ha ejecutado ningún test nuevo: Gradle los tenía al día (usa --rerun para forzarlos).' 'Yellow' }
        return
    }

    $total = 0; $failed = 0; $skipped = 0; $seconds = 0.0
    $failures = @()
    foreach ($report in $reports) {
        try { [xml]$xml = Get-Content -LiteralPath $report.FullName -Raw -Encoding UTF8 } catch { continue }
        $suites = @($xml.SelectNodes('//testsuite'))
        foreach ($suite in $suites) {
            $total += [int]$suite.tests
            $failed += [int]$suite.failures + [int]$suite.errors
            if ($suite.skipped) { $skipped += [int]$suite.skipped }
            $parsed = 0.0
            if ([double]::TryParse([string]$suite.time, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$parsed)) { $seconds += $parsed }
            foreach ($case in @($suite.SelectNodes('testcase'))) {
                $problem = $case.SelectSingleNode('failure')
                if (-not $problem) { $problem = $case.SelectSingleNode('error') }
                if ($problem) {
                    $message = [string]$problem.GetAttribute('message')
                    if (-not $message) { $message = ([string]$problem.InnerText) }
                    $message = (($message -split "`r?`n") | Where-Object { $_.Trim() } | Select-Object -First 1)
                    if ($message -and $message.Length -gt 200) { $message = $message.Substring(0, 200) + '...' }
                    $module = ($report.FullName.Substring($Root.Length).TrimStart('\', '/') -split '[\\/]build[\\/]')[0]
                    $failures += [PSCustomObject]@{ Module = $module; Test = "$($case.classname).$($case.name)"; Message = $message }
                }
            }
        }
    }

    $passed = $total - $failed - $skipped
    $color = if ($failed -gt 0) { 'Red' } else { 'Green' }
    Say ("Tests: {0} ejecutados, {1} correctos, {2} fallidos, {3} ignorados ({4:N1} s de test)." -f $total, $passed, $failed, $skipped, $seconds) $color
    foreach ($f in $failures) {
        Write-Host ("  [FALLO] {0} > {1}" -f $f.Module, $f.Test) -ForegroundColor Red
        if ($f.Message) { Write-Host "          $($f.Message)" -ForegroundColor DarkGray }
    }
    if ($failures.Count -gt 0) {
        $htmlReports = @($reports | ForEach-Object {
            $moduleBuild = ($_.FullName -split '([\\/]build[\\/])')[0..1] -join ''
            Join-Path $moduleBuild 'reports'
        } | Select-Object -Unique | Where-Object { Test-Path -LiteralPath $_ })
        foreach ($dir in $htmlReports) { Write-Host "  Informes HTML: $dir" -ForegroundColor DarkGray }
    }
}

function Test-AndroidDevice {
    $adb = Get-Command adb -ErrorAction SilentlyContinue
    if (-not $adb -and $env:ANDROID_HOME) { $candidate = Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'; if (Test-Path $candidate) { $adb = $candidate } }
    if (-not $adb) { $candidate = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'; if (Test-Path $candidate) { $adb = $candidate } }
    if (-not $adb) { return $false }
    $lines = @(& $adb devices 2>$null)
    return @($lines | Where-Object { $_ -match "^\S+\s+device$" }).Count -gt 0
}

# --- Gradle ---------------------------------------------------------------------------------
function Invoke-GradleTests([string]$Mode) {
    $initScript = Join-Path $PSScriptRoot 'ias-test-init.gradle'
    if (-not (Test-Path -LiteralPath $initScript)) { Fail "Falta el init script: $initScript" }

    $gradleArgs = @('-I', $initScript, 'iasTests', '--parallel', '--build-cache', '--continue', "-PiasMode=$Mode", "-PiasVariant=$variant")
    if ($modules.Count -gt 0) { $gradleArgs += "-PiasModules=$(($modules | ForEach-Object { $_.Trim() } | Where-Object { $_ }) -join ',')" }
    if ($flavor) { $gradleArgs += "-PiasFlavor=$flavor" }
    if ($forks) { $gradleArgs += "-PiasForks=$forks" }
    if ($Mode -eq 'unit') {
        if ($testFilter) { $gradleArgs += "-PiasTests=$testFilter" }
        if ($rerun) { $gradleArgs += '-PiasRerun=true' }
    } elseif ($testFilter) {
        # Los instrumentados filtran por clase con el runner de AndroidX.
        $gradleArgs += "-Pandroid.testInstrumentationRunnerArguments.class=$($testFilter.Trim('*'))"
    }
    if ($offline) { $gradleArgs += '--offline' }

    $label = if ($Mode -eq 'android') { 'instrumentados' } else { 'unitarios' }
    Say "Ejecutando tests $label en $root"
    Write-Host "  gradlew $($gradleArgs[2..($gradleArgs.Count - 1)] -join ' ')" -ForegroundColor DarkGray

    $start = Get-Date
    Push-Location -LiteralPath $root
    try {
        & (Join-Path $root 'gradlew.bat') @gradleArgs | Out-Host
        $code = $LASTEXITCODE
    } finally { Pop-Location }
    $elapsed = (Get-Date) - $start

    if ($summary) { Show-TestSummary -Root $root -Since $start.AddSeconds(-2) }
    $color = if ($code -eq 0) { 'Green' } else { 'Red' }
    $result = if ($code -eq 0) { 'OK' } else { "FALLO (gradlew salió con $code)" }
    Say ("Tests {0}: {1} en {2:mm\:ss}." -f $label, $result, $elapsed) $color
    return $code
}

# --- Flutter --------------------------------------------------------------------------------
function Invoke-FlutterTests {
    if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) { Fail 'No encuentro flutter en el PATH.' }
    $flutterArgs = @('test')
    if ($testFilter) { $flutterArgs += @('--plain-name', $testFilter.Trim('*')) }
    Say "Ejecutando flutter test en $root"
    $start = Get-Date
    Push-Location -LiteralPath $root
    try { & flutter @flutterArgs | Out-Host; $code = $LASTEXITCODE } finally { Pop-Location }
    $color = if ($code -eq 0) { 'Green' } else { 'Red' }
    Say ("flutter test: {0} en {1:mm\:ss}." -f $(if ($code -eq 0) { 'OK' } else { 'FALLO' }), ((Get-Date) - $start)) $color
    return $code
}

# --- Ejecución ------------------------------------------------------------------------------
$exitCode = 0
if ($project.Kind -eq 'flutter') {
    if ($runInstrumented -and -not $runUnit) { Fail 'En Flutter, ias test solo ejecuta flutter test; usa flutter test integration_test para los de integración.' }
    $exitCode = Invoke-FlutterTests
} else {
    if ($runUnit) { $exitCode = Invoke-GradleTests -Mode 'unit' }
    if ($runInstrumented) {
        if ($exitCode -ne 0) {
            Say 'Los unitarios fallan: no ejecuto los instrumentados.' 'Yellow'
        } elseif (-not (Test-AndroidDevice)) {
            Say 'No hay ningún dispositivo ni emulador conectado (adb devices): no ejecuto los instrumentados.' 'Yellow'
            $exitCode = 1
        } else {
            $exitCode = Invoke-GradleTests -Mode 'android'
        }
    }
}
exit $exitCode
