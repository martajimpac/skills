#requires -Version 5.1
# Instalador del CLI `ias`. Lo lanza bin/Install-IAS.cmd desde el clon de IA-SKILLS
# (normalmente ~\.ias). Se puede ejecutar varias veces: solo cambia lo que falta.
#   1. Comprueba que la carpeta es el repositorio IA-SKILLS (plugins y marketplace).
#   2. Añade <repo>\bin al PATH del usuario para que `ias` funcione en cualquier terminal.
#   3. Crea config.json si falta, o corrige sus rutas si apuntan a otra máquina o usuario.
#   4. Comprueba los requisitos (Git, bash de Git for Windows, Python o Node, Claude Code, MobiAI).
#   5. Muestra `ias help`.
param([switch]$NoPath)

$ErrorActionPreference = 'Stop'

function Say($text, $color = 'Cyan') { Write-Host "[IAS] $text" -ForegroundColor $color }
function Fail($text) { Write-Host "[ERROR] $text" -ForegroundColor Red; exit 1 }

$bin = $PSScriptRoot
$root = Split-Path -Parent $bin
$plugins = Join-Path $root 'plugins'
$configPath = Join-Path $root 'config.json'

# 1. Repositorio
if (-not (Test-Path -LiteralPath (Join-Path $bin 'ias.cmd')) -or -not (Test-Path -LiteralPath (Join-Path $bin 'ias-core.ps1'))) {
    Fail "Faltan bin\ias.cmd o bin\ias-core.ps1 en $root."
}
if (-not (Test-Path -LiteralPath $plugins -PathType Container) -or -not (Test-Path -LiteralPath (Join-Path $root '.claude-plugin\marketplace.json'))) {
    Fail "$root no parece el repositorio IA-SKILLS (faltan plugins\ o .claude-plugin\marketplace.json)."
}
$expected = Join-Path $HOME '.ias'
if (-not $root.TrimEnd('\').Equals($expected, [StringComparison]::OrdinalIgnoreCase)) {
    Say "El repositorio está en $root y no en $expected. IAS funcionará, pero la documentación asume $expected." 'Yellow'
}
Say "Repositorio IA-SKILLS: $root" 'Green'

# 2. PATH del usuario
if ($NoPath) {
    Say 'PATH sin cambios (-NoPath).' 'Yellow'
} else {
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    $entries = @(($userPath -split ';') | Where-Object { $_ })
    $present = @($entries | Where-Object { $_.TrimEnd('\').Equals($bin.TrimEnd('\'), [StringComparison]::OrdinalIgnoreCase) }).Count -gt 0
    if ($present) {
        Say "$bin ya está en el PATH del usuario." 'Green'
    } else {
        # Quita entradas de otras instalaciones de IAS (otra carpeta con ias.cmd) para que no se pisen.
        $stale = @($entries | Where-Object { (Test-Path -LiteralPath (Join-Path $_ 'ias-core.ps1')) -and (Test-Path -LiteralPath (Join-Path $_ 'ias.cmd')) })
        foreach ($s in $stale) { Say "Quito del PATH otra instalación de IAS: $s" 'Yellow' }
        $newEntries = @($entries | Where-Object { $_ -notin $stale }) + $bin
        [Environment]::SetEnvironmentVariable('Path', ($newEntries -join ';'), 'User')
        Say "Añadido $bin al PATH del usuario. Abre una terminal nueva para usar ias." 'Green'
    }
    if (-not (($env:Path -split ';') -contains $bin)) { $env:Path = "$env:Path;$bin" }
}

# 3. config.json
$mobiaiSkills = Join-Path $HOME '.mobiai\cache\catalog\skills'
$incoming = Join-Path $root 'incoming-skills'
$repoForConfig = $root.Replace('\', '/')
if (-not (Test-Path -LiteralPath $configPath)) {
    $config = [PSCustomObject][ordered]@{
        pluginsPath        = $plugins
        sourcePaths        = @($mobiaiSkills)
        skipOriginUpdates  = $false
        dryRun             = $false
        updateCommands     = @([PSCustomObject][ordered]@{ label = 'MobiAI'; command = 'mobiai'; args = @('update') })
        repositoryPath     = $repoForConfig
        incomingSkillsPath = $incoming
        modifiedSkills     = @()
        ignoredSkills      = @()
    }
    $config | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $configPath -Encoding UTF8
    Say "Creado config.json con las rutas de este equipo." 'Green'
} else {
    try { $config = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json }
    catch { Fail "config.json no es válido: $($_.Exception.Message)" }
    $fixed = @()
    function Test-ConfigPath([string]$Value) {
        if ([string]::IsNullOrWhiteSpace($Value)) { return $false }
        return Test-Path -LiteralPath ([Environment]::ExpandEnvironmentVariables($Value.Replace('~', $HOME)))
    }
    if (-not (Test-ConfigPath ([string]$config.pluginsPath))) { $config.pluginsPath = $plugins; $fixed += 'pluginsPath' }
    if (-not (Test-ConfigPath ([string]$config.repositoryPath))) { $config.repositoryPath = $repoForConfig; $fixed += 'repositoryPath' }
    if ($config.PSObject.Properties['incomingSkillsPath'] -and -not ([string]$config.incomingSkillsPath).StartsWith($root, [StringComparison]::OrdinalIgnoreCase) -and
        -not (Test-ConfigPath ([string]$config.incomingSkillsPath))) { $config.incomingSkillsPath = $incoming; $fixed += 'incomingSkillsPath' }
    # sourcePaths de otro usuario (otra carpeta de perfil): se cambian por la caché de MobiAI de este usuario.
    $sources = @($config.sourcePaths | ForEach-Object {
        $value = [string]$_
        if ($value -match '^[A-Za-z]:\\Users\\[^\\]+\\' -and -not $value.StartsWith($HOME, [StringComparison]::OrdinalIgnoreCase)) { $fixed += 'sourcePaths'; $mobiaiSkills } else { $value }
    } | Select-Object -Unique)
    $config.sourcePaths = @($sources)
    $fixed = @($fixed | Select-Object -Unique)
    if ($fixed.Count -gt 0) {
        $config | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $configPath -Encoding UTF8
        Say "config.json corregido para este equipo: $($fixed -join ', ')." 'Yellow'
    } else {
        Say 'config.json correcto.' 'Green'
    }
}

# 4. Requisitos
function Test-Tool([string]$Name, [string]$Hint, [switch]$Optional) {
    if (Get-Command $Name -ErrorAction SilentlyContinue) { Write-Host "  [OK]    $Name" -ForegroundColor Green; return $true }
    $color = if ($Optional) { 'Yellow' } else { 'Red' }
    $tag = if ($Optional) { '[AVISO]' } else { '[FALTA]' }
    Write-Host "  $tag $Name - $Hint" -ForegroundColor $color
    return $false
}

Say 'Requisitos:'
$ok = $true
$ok = (Test-Tool 'git' 'instala Git for Windows: https://git-scm.com/download/win') -and $ok
$gitBash = @('C:\Program Files\Git\bin\bash.exe', 'C:\Program Files (x86)\Git\bin\bash.exe') | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if ($gitBash) { Write-Host "  [OK]    bash ($gitBash)" -ForegroundColor Green }
else { $ok = (Test-Tool 'bash' 'viene con Git for Windows; ias sdd lo necesita para sus scripts') -and $ok }
$hasPython = [bool](Get-Command python -ErrorAction SilentlyContinue)
$hasNode = [bool](Get-Command node -ErrorAction SilentlyContinue)
if ($hasPython -or $hasNode) { Write-Host "  [OK]    $(if ($hasPython) { 'python' } else { 'node' })" -ForegroundColor Green }
else { Write-Host '  [FALTA] python o node - los scripts de SDD necesitan uno de los dos' -ForegroundColor Red; $ok = $false }
$ok = (Test-Tool 'claude' 'instala Claude Code: https://claude.com/claude-code') -and $ok
[void](Test-Tool 'mobiai' 'instala MobiAI: iwr -useb https://mobiai.dev/install.ps1 | iex' -Optional)

# 5. Resultado
Write-Host ''
& (Join-Path $bin 'ias.cmd') help
Write-Host ''
if ($ok) {
    Say 'IAS instalado. Siguiente paso, dentro de claude: /plugin marketplace add martajimpac/skills (o ias plugins lo añade solo).' 'Green'
} else {
    Say 'IAS instalado, pero faltan requisitos (arriba en rojo). Instálalos y vuelve a ejecutar Install-IAS.cmd.' 'Yellow'
}
