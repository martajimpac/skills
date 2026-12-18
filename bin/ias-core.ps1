#requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Position=0)][string]$Command = "help",
    [Parameter(ValueFromRemainingArguments=$true)][string[]]$RemainingArgs
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$ConfigPath = Join-Path $Root "config.json"

function Say($text, $color = "Cyan") { Write-Host "[IAS] $text" -ForegroundColor $color }
function Fail($text) { Write-Host "[ERROR] $text" -ForegroundColor Red; exit 1 }

function Read-Config {
    if (-not (Test-Path -LiteralPath $ConfigPath)) { Fail "Falta config.json: $ConfigPath" }
    try { return (Get-Content -LiteralPath $ConfigPath -Encoding UTF8 -Raw | ConvertFrom-Json) }
    catch { Fail "config.json no es válido: $($_.Exception.Message)" }
}

function Resolve-PathValue([string]$Value) {
    if ([string]::IsNullOrWhiteSpace($Value)) { return $null }
    return [Environment]::ExpandEnvironmentVariables($Value.Replace("~", $HOME))
}

function Test-MobiAISkillRoot([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
    try {
        $resolved = [IO.Path]::GetFullPath((Resolve-PathValue $Path)).TrimEnd([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar)
        $expected = [IO.Path]::GetFullPath((Join-Path $HOME ".mobiai\cache\catalog\skills")).TrimEnd([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar)
        return $resolved.Equals($expected, [StringComparison]::OrdinalIgnoreCase)
    } catch { return $false }
}

function Get-SkillFolders([string[]]$Roots) {
    $found = @()
    foreach ($rootValue in $Roots) {
        $root = Resolve-PathValue $rootValue
        if (-not $root -or -not (Test-Path -LiteralPath $root -PathType Container)) { continue }
        # SKILL.md es el marcador de una Skill. Se permite anidamiento (catálogos por plugin).
        Get-ChildItem -LiteralPath $root -Filter "SKILL.md" -File -Recurse -ErrorAction SilentlyContinue |
            ForEach-Object {
                $dir = $_.Directory.FullName
                $found += [PSCustomObject]@{ Name = $_.Directory.Name; Path = $dir; Root = $root }
            }
    }
    return @($found)
}

function Get-IgnoredNames($Config) {
    $set = @{}
    # Las exclusiones se almacenan en config.json como ignoredSkills.
    foreach ($name in @($Config.ignoredSkills)) {
        $n = ([string]$name).Trim()
        if ($n) { $set[$n.ToLowerInvariant()] = $true }
    }
    return $set
}

function Normalize-ModifiedSkillEntry([string]$Value) {
    if ([string]::IsNullOrWhiteSpace($Value)) { return '' }
    return $Value.Trim().Replace('\', '/').Trim('/').ToLowerInvariant()
}

function Get-ModifiedSkillEntry([object]$Config, [string]$PluginName, [string]$SkillName) {
    $exact = (Normalize-ModifiedSkillEntry ($PluginName + '/' + $SkillName))
    $short = (Normalize-ModifiedSkillEntry $SkillName)
    foreach ($entry in @($Config.modifiedSkills)) {
        $normalized = Normalize-ModifiedSkillEntry ([string]$entry)
        if ($normalized -and ($normalized -eq $exact -or $normalized -eq $short)) { return [string]$entry }
    }
    return $null
}

function Save-ModifiedSkillsConfig([object]$Config, [string[]]$Entries) {
    try {
        $configToSave = Get-Content -LiteralPath $ConfigPath -Encoding UTF8 -Raw | ConvertFrom-Json
        $clean = @($Entries | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ } | Sort-Object -Unique)
        if ($configToSave.PSObject.Properties['modifiedSkills']) { $configToSave.modifiedSkills = $clean }
        else { $configToSave | Add-Member -NotePropertyName modifiedSkills -NotePropertyValue $clean }
        $tempFile = "$ConfigPath.tmp-$([guid]::NewGuid().ToString('N'))"
        $configToSave | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $tempFile -Encoding UTF8
        Move-Item -LiteralPath $tempFile -Destination $ConfigPath -Force
        if ($Config.PSObject.Properties['modifiedSkills']) { $Config.modifiedSkills = $clean }
        else { $Config | Add-Member -NotePropertyName modifiedSkills -NotePropertyValue $clean }
        return $true
    } catch {
        Say "No se pudo guardar modifiedSkills en config.json: $($_.Exception.Message)" 'Red'
        return $false
    }
}

function Get-ModifiedSkillSourceState {
    $stateDir = Join-Path $Root 'state'
    $stateFile = Join-Path $stateDir 'modified-skills-source-hashes.json'
    $state = @{}
    if (Test-Path -LiteralPath $stateFile -PathType Leaf) {
        try {
            $loaded = Get-Content -LiteralPath $stateFile -Encoding UTF8 -Raw | ConvertFrom-Json
            foreach ($property in $loaded.PSObject.Properties) { $state[$property.Name] = [string]$property.Value }
        } catch { Say "No se pudo leer el estado de modifiedSkills; se inicializarán las huellas." 'Yellow' }
    }
    return ,@{ Data = $state; Path = $stateFile }
}

function Save-ModifiedSkillSourceState($State) {
    try {
        $parent = Split-Path -Parent $State.Path
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
        ([PSCustomObject]$State.Data) | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $State.Path -Encoding UTF8
    } catch { Say "No se pudo guardar el historial de fuentes de modifiedSkills: $($_.Exception.Message)" 'Yellow' }
}

function Resolve-ModifiedSkillUpdate([object]$Config, [string]$PluginName, [string]$SkillName, [string]$Source, [string]$Destination, $SourceState) {
    $entry = Get-ModifiedSkillEntry -Config $Config -PluginName $PluginName -SkillName $SkillName
    if (-not $entry) { return 'normal' }

    $key = (Normalize-ModifiedSkillEntry ($PluginName + '/' + $SkillName))
    $sourceHash = Get-DirectoryFingerprint -Path $Source
    if (-not $sourceHash) { Say "No se pudo calcular la huella de origen de $PluginName/$SkillName; se conserva la copia local." 'Yellow'; return 'keep' }

    if (-not $SourceState.Data.ContainsKey($key)) {
        # Primera ejecución tras marcar la Skill: registra el estado actual de la
        # fuente como referencia. No sobrescribe la personalización local.
        $SourceState.Data[$key] = $sourceHash
        Save-ModifiedSkillSourceState -State $SourceState
        Say "Skill protegida por modifiedSkills: $PluginName/$SkillName. Se ha registrado la versión actual de la fuente; se conserva tu copia local." 'Yellow'
        return 'keep'
    }

    if ([string]$SourceState.Data[$key] -eq $sourceHash) {
        Say "Skill local protegida; la fuente no ha cambiado: $PluginName/$SkillName" 'DarkGray'
        return 'keep'
    }

    Write-Host ''
    Write-Host "La fuente de '$PluginName/$SkillName' ha cambiado, pero está protegida por modifiedSkills." -ForegroundColor Yellow
    Write-Host '  [A] Aplicar la actualización de la fuente (reemplaza tus cambios locales y retira la protección)' -ForegroundColor Cyan
    Write-Host '  [M] Mantener mi versión local (posponer esta actualización)' -ForegroundColor Cyan
    while ($true) {
        $choice = (Read-Host '¿Qué quieres hacer? [A/M]').Trim().ToUpperInvariant()
        if ($choice -eq 'A') {
            Copy-SkillSafely -Source $Source -Destination $Destination -WhatIf ([bool]$Config.dryRun)
            if (-not $Config.dryRun) {
                $SourceState.Data[$key] = $sourceHash
                $remaining = @($Config.modifiedSkills | Where-Object { (Normalize-ModifiedSkillEntry ([string]$_)) -ne (Normalize-ModifiedSkillEntry $entry) })
                if (-not (Save-ModifiedSkillsConfig -Config $Config -Entries $remaining)) { return 'keep' }
                Save-ModifiedSkillSourceState -State $SourceState
            }
            Say "Actualización de fuente aplicada: $PluginName/$SkillName" 'Green'
            return 'updated'
        }
        if ($choice -eq 'M') {
            if (-not $Config.dryRun) {
                $SourceState.Data[$key] = $sourceHash
                Save-ModifiedSkillSourceState -State $SourceState
            }
            Say "Se conserva tu versión local. IAS volverá a avisar cuando la fuente vuelva a cambiar: $PluginName/$SkillName" 'Yellow'
            return 'keep'
        }
        Write-Host 'Opción no válida. Escribe A o M.' -ForegroundColor Red
    }
}

function Copy-SkillSafely([string]$Source, [string]$Destination, [bool]$WhatIf) {
    if ($WhatIf) { Say "WHATIF: $Destination <= $Source" "Yellow"; return }
    $parent = Split-Path -Parent $Destination
    $stage = Join-Path $parent (".ias-stage-" + [guid]::NewGuid().ToString("N"))
    $backup = Join-Path $parent (".ias-backup-" + [guid]::NewGuid().ToString("N"))
    try {
        New-Item -ItemType Directory -Path $stage -Force | Out-Null
        Get-ChildItem -LiteralPath $Source -Force | ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination $stage -Recurse -Force
        }
        if (Test-Path -LiteralPath $Destination) {
            Move-Item -LiteralPath $Destination -Destination $backup
        }
        Move-Item -LiteralPath $stage -Destination $Destination
        if (Test-Path -LiteralPath $backup) { Remove-Item -LiteralPath $backup -Recurse -Force }
    }
    catch {
        if (Test-Path -LiteralPath $Destination) { Remove-Item -LiteralPath $Destination -Recurse -Force }
        if (Test-Path -LiteralPath $backup) { Move-Item -LiteralPath $backup -Destination $Destination }
        throw
    }
    finally {
        if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
    }
}

function Get-GitRepositoryRoot([string[]]$Candidates) {
    # No asumir que el directorio actual (por ejemplo C:\Users\marta) es un repo.
    # Capturar la salida de Git evita que stderr de Git interrumpa el motor en PS 5.1.
    foreach ($candidate in $Candidates) {
        if ([string]::IsNullOrWhiteSpace($candidate)) { continue }
        $resolved = Resolve-PathValue $candidate
        if (-not $resolved -or -not (Test-Path -LiteralPath $resolved -PathType Container)) { continue }
        try {
            $gitOutput = @(& git -C $resolved rev-parse --show-toplevel 2>&1)
            $gitExit = $LASTEXITCODE
            if ($gitExit -eq 0 -and $gitOutput.Count -gt 0) {
                $root = ([string]$gitOutput[-1]).Trim()
                if ($root -and (Test-Path -LiteralPath (Join-Path $root '.git'))) { return $root }
                # Worktrees pueden tener .git como archivo.
                if ($root -and (Test-Path -LiteralPath (Join-Path $root '.git') -PathType Leaf)) { return $root }
            }
        } catch { continue }
    }
    return $null
}


function Get-IASRepositoryRoot([string]$RepositoryPath) {
    # repositoryPath debe apuntar al clon Git del marketplace, no necesariamente
    # a la carpeta de datos ~/.ias. Si se configuró ~/.ias por error, probamos
    # el clon habitual ~/skills, siempre validando su estructura.
    $candidates = @()
    if (-not [string]::IsNullOrWhiteSpace($RepositoryPath)) {
        $candidates += $RepositoryPath
    }
    $homeSkills = Join-Path $HOME "skills"
    if (-not ($candidates -contains $homeSkills)) { $candidates += $homeSkills }

    foreach ($candidate in $candidates) {
        $root = Get-GitRepositoryRoot -Candidates @($candidate)
        if (-not $root) { continue }
        $pluginsDir = Join-Path $root "plugins"
        $marketplaceFile = Join-Path $root ".claude-plugin\marketplace.json"
        if ((Test-Path -LiteralPath $pluginsDir -PathType Container) -and
            (Test-Path -LiteralPath $marketplaceFile -PathType Leaf)) {
            return $root
        }
    }
    return $null
}

function Get-DirectoryFingerprint([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) { return $null }
    $root = [IO.Path]::GetFullPath($Path).TrimEnd([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar)
    $builder = New-Object System.Text.StringBuilder
    $files = @(Get-ChildItem -LiteralPath $root -File -Recurse -Force -ErrorAction SilentlyContinue |
        Where-Object {
            $relative = $_.FullName.Substring($root.Length).TrimStart([char[]]@([char]92, [char]47)).Replace('\', '/')
            # Los manifiestos solo cambian por el propio versionado de IAS (Claude y
            # Cursor): incluirlos haría que cada bump provocara otro en la siguiente ejecución.
            $relative -notmatch '(^|/)\.(claude|cursor)-plugin/plugin\.json$'
        } | Sort-Object FullName)
    foreach ($file in $files) {
        $relative = $file.FullName.Substring($root.Length).TrimStart([char[]]@([char]92, [char]47)).Replace('\', '/')
        $fileHash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
        [void]$builder.Append($relative).Append('|').Append($fileHash).Append("`n")
    }
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes($builder.ToString())
        return ([BitConverter]::ToString($sha.ComputeHash($bytes))).Replace('-', '').ToLowerInvariant()
    } finally { $sha.Dispose() }
}

function Sync-LocalPluginSkillsToRepository([string]$LocalPluginsPath, [string]$RepoRoot, $Config) {
    if (-not $RepoRoot -or -not (Test-Path -LiteralPath $LocalPluginsPath -PathType Container)) { return }
    $repoPlugins = Join-Path $RepoRoot "plugins"
    if (-not (Test-Path -LiteralPath $repoPlugins -PathType Container)) { return }
    $ignored = Get-IgnoredNames -Config $Config

    foreach ($localPlugin in Get-ChildItem -LiteralPath $LocalPluginsPath -Directory -ErrorAction SilentlyContinue) {
        $repoPlugin = Join-Path $repoPlugins $localPlugin.Name
        if (-not (Test-Path -LiteralPath $repoPlugin -PathType Container)) { continue }
        $localSkills = Join-Path $localPlugin.FullName "skills"
        if (-not (Test-Path -LiteralPath $localSkills -PathType Container)) { continue }

        foreach ($localSkill in Get-ChildItem -LiteralPath $localSkills -Directory -ErrorAction SilentlyContinue) {
            if (-not (Test-Path -LiteralPath (Join-Path $localSkill.FullName "SKILL.md") -PathType Leaf)) { continue }
            if ($ignored.ContainsKey($localSkill.Name.ToLowerInvariant())) { continue }

            $repoSkill = Join-Path $repoPlugin "skills\$($localSkill.Name)"
            $localFull = [IO.Path]::GetFullPath($localSkill.FullName).TrimEnd('\')
            $repoFull = [IO.Path]::GetFullPath($repoSkill).TrimEnd('\')
            if ($localFull -ieq $repoFull) { continue }

            $localHash = Get-DirectoryFingerprint -Path $localSkill.FullName
            $repoHash = Get-DirectoryFingerprint -Path $repoSkill
            if ($localHash -ne $repoHash) {
                Copy-SkillSafely -Source $localSkill.FullName -Destination $repoSkill -WhatIf ([bool]$Config.dryRun)
                if (-not $Config.dryRun) {
                    Say "Skill local sincronizada al repositorio: plugins/$($localPlugin.Name)/skills/$($localSkill.Name)" "Green"
                }
            }
        }
    }
}

function Get-RelativeGitPath([string]$Root, [string]$Path) {
    $rootFull = [IO.Path]::GetFullPath($Root).TrimEnd([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar)
    $pathFull = [IO.Path]::GetFullPath($Path)
    if (-not $pathFull.StartsWith($rootFull, [StringComparison]::OrdinalIgnoreCase)) { return $null }
    $relative = $pathFull.Substring($rootFull.Length).TrimStart([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar)
    return $relative.Replace('\', '/')
}

function Get-GitChangedFiles([string]$RepoRoot) {
    $files = @()
    try {
        $diffOutput = @(& git -C $RepoRoot diff --name-only HEAD 2>&1)
        if ($LASTEXITCODE -eq 0) { $files += @($diffOutput | Where-Object { $_ }) }
    } catch { }
    try {
        $untrackedOutput = @(& git -C $RepoRoot ls-files --others --exclude-standard 2>&1)
        if ($LASTEXITCODE -eq 0) { $files += @($untrackedOutput | Where-Object { $_ }) }
    } catch { }
    return @($files | ForEach-Object { ([string]$_).Replace('\', '/') } | Sort-Object -Unique)
}

function Increment-PatchVersion([string]$Version) {
    if ($Version -match '^(\d+)\.(\d+)\.(\d+)(?:[-+].*)?$') {
        return ('{0}.{1}.{2}' -f $Matches[1], $Matches[2], ([int]$Matches[3] + 1))
    }
    return $null
}

function Update-MarketplaceVersion([string]$MarketplacePath, [string[]]$Names, [string]$NewVersion) {
    if (-not (Test-Path -LiteralPath $MarketplacePath -PathType Leaf)) { return $false }
    try { $market = Get-Content -LiteralPath $MarketplacePath -Encoding UTF8 -Raw | ConvertFrom-Json }
    catch { Say "No se pudo leer marketplace.json: $($_.Exception.Message)" "Yellow"; return $false }
    $changed = $false
    function Visit-MarketplaceNode($node, [string[]]$TargetNames, [string]$Version) {
        if ($null -eq $node) { return }
        if ($node -is [System.Array]) {
            foreach ($item in $node) { Visit-MarketplaceNode $item $TargetNames $Version }
            return
        }
        if ($node -is [System.Management.Automation.PSCustomObject]) {
            $nameProp = $node.PSObject.Properties['name']
            $versionProp = $node.PSObject.Properties['version']
            if ($nameProp -and $versionProp -and ([string]$nameProp.Value -in $TargetNames)) {
                $versionProp.Value = $Version
            }
            foreach ($prop in $node.PSObject.Properties) { Visit-MarketplaceNode $prop.Value $TargetNames $Version }
        }
    }
    $before = $market | ConvertTo-Json -Depth 50
    Visit-MarketplaceNode $market $Names $NewVersion
    $after = $market | ConvertTo-Json -Depth 50
    if ($before -ne $after) {
        $after | Set-Content -LiteralPath $MarketplacePath -Encoding UTF8
        return $true
    }
    return $false
}

# Cursor usa sus propios manifiestos (.cursor-plugin). Se reemplaza solo el valor
# de "version" para conservar su formato (JSON con 2 espacios y sin BOM).
function Set-JsonVersionText([string]$Path, [string]$Pattern, [string]$NewVersion) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
    $text = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
    $regex = [regex]::new($Pattern)
    $match = $regex.Match($text)
    if (-not $match.Success -or $match.Groups['v'].Value -eq $NewVersion) { return $false }
    $group = $match.Groups['v']
    $updated = $text.Substring(0, $group.Index) + $NewVersion + $text.Substring($group.Index + $group.Length)
    [System.IO.File]::WriteAllText($Path, $updated, (New-Object System.Text.UTF8Encoding($false)))
    return $true
}

function Sync-CursorPluginVersion([string]$RepoRoot, [string]$PluginName, [string]$NewVersion) {
    $changed = @()
    $cursorManifest = Join-Path $RepoRoot "plugins\$PluginName\.cursor-plugin\plugin.json"
    if (Set-JsonVersionText -Path $cursorManifest -Pattern '"version"\s*:\s*"(?<v>[^"]*)"' -NewVersion $NewVersion) {
        $changed += "plugins/$PluginName/.cursor-plugin/plugin.json"
    }
    $cursorMarket = Join-Path $RepoRoot ".cursor-plugin\marketplace.json"
    $entryPattern = '"name"\s*:\s*"' + [regex]::Escape($PluginName) + '"[^{}]*?"version"\s*:\s*"(?<v>[^"]*)"'
    if (Set-JsonVersionText -Path $cursorMarket -Pattern $entryPattern -NewVersion $NewVersion) {
        $changed += ".cursor-plugin/marketplace.json"
    }
    if ($changed.Count -gt 0) {
        Say "Cursor sincronizado con plugin.json: $PluginName $NewVersion ($($changed -join ', '))" "Green"
    }
}

function Sync-UpdatedSkillsToRepository($Config, [object[]]$UpdatedSkills, [string]$LocalPluginsPath) {
    if (-not $UpdatedSkills -or $UpdatedSkills.Count -eq 0) { return }
    $candidateRoots = @()
    if ($Config.repositoryPath) { $candidateRoots += [string]$Config.repositoryPath }
    $repoRoot = Get-GitRepositoryRoot -Candidates $candidateRoots
    if (-not $repoRoot) {
        Say "No se detectó repositorio Git para sincronizar las Skills actualizadas con el marketplace." "Yellow"
        return
    }
    $repoPlugins = Join-Path $repoRoot "plugins"
    if (-not (Test-Path -LiteralPath $repoPlugins -PathType Container)) {
        Say "El repositorio detectado no contiene carpeta plugins; se omite sincronización al marketplace." "Yellow"
        return
    }
    foreach ($record in $UpdatedSkills) {
        $destination = Join-Path $repoPlugins "$($record.Plugin)\skills\$($record.Skill)"
        if (-not (Test-Path -LiteralPath $destination -PathType Container)) {
            Say "Skill $($record.Plugin)/$($record.Skill) no existe en el repositorio; no se añade automáticamente." "Yellow"
            continue
        }
        $source = [string]$record.Source
        $sourceFull = [IO.Path]::GetFullPath($source).TrimEnd('\')
        $destinationFull = [IO.Path]::GetFullPath($destination).TrimEnd('\')
        if ($sourceFull -ieq $destinationFull) { continue }
        Copy-SkillSafely -Source $source -Destination $destination -WhatIf ([bool]$Config.dryRun)
        if (-not $Config.dryRun) { Say "Marketplace sincronizado: $($record.Plugin)/$($record.Skill)" "Green" }
    }
}

function Get-IASPluginDescription([string]$Name) {
    switch ($Name.ToLowerInvariant()) {
        'general-mobile' { return 'Base común multiplataforma, flujo SDD y agentes de desarrollo móvil.' }
        'android' { return 'Desarrollo Android moderno con Kotlin, Jetpack Compose, navegación, arquitectura y testing.' }
        'android-quality' { return 'Seguridad, auditoría, diagnóstico de ANR y rendimiento de aplicaciones Android.' }
        'android-features' { return 'Integraciones y funcionalidades Android: CameraX, Glance, credenciales e identidad.' }
        'android-play' { return 'Integraciones, políticas, engagement y facturación de Google Play.' }
        'android-migration' { return 'Modernización de proyectos Android existentes y migraciones de AGP y Views a Compose.' }
        'android-ai' { return 'IA generativa y modelos on-device en Android: LiteRT y ML Kit GenAI.' }
        'android-wear-xr' { return 'Desarrollo para Wear OS, dispositivos XR, hardware proyectado y gafas inteligentes.' }
        'android-video' { return 'Experiencias de vídeo para Android, Media3, Android TV y Automotive.' }
        'kmp' { return 'Desarrollo Kotlin Multiplatform.' }
        'ios' { return 'Arquitectura, build, dispositivos y testing para iOS.' }
        'supabase' { return 'Desarrollo backend con Supabase, PostgreSQL y herramientas MCP.' }
        'flutter' { return 'Desarrollo multiplataforma con Flutter.' }
        default { return "Skills y recursos especializados del plugin $Name." }
    }
}

function Sync-LocalPluginFoldersToRepository([string]$LocalPluginsPath, [string]$RepoRoot, $Config) {
    if (-not $RepoRoot -or -not (Test-Path -LiteralPath $LocalPluginsPath -PathType Container)) { return }
    $repoPlugins = Join-Path $RepoRoot 'plugins'
    New-Item -ItemType Directory -Path $repoPlugins -Force | Out-Null
    # Si repositoryPath apunta al propio directorio ~/.ias, el origen y el destino
    # son el mismo árbol. En ese caso no se debe copiar sobre sí mismo: basta con
    # continuar con la generación/validación de manifiestos y marketplace.
    $localPluginsFull = [IO.Path]::GetFullPath($LocalPluginsPath).TrimEnd('\', '/')
    $repoPluginsFull = [IO.Path]::GetFullPath($repoPlugins).TrimEnd('\', '/')
    $samePluginsRoot = $localPluginsFull.Equals($repoPluginsFull, [StringComparison]::OrdinalIgnoreCase)

    foreach ($localPlugin in Get-ChildItem -LiteralPath $LocalPluginsPath -Directory -Force -ErrorAction SilentlyContinue) {
        $repoPlugin = Join-Path $repoPlugins $localPlugin.Name
        if ($samePluginsRoot) {
            Say "Plugin '$($localPlugin.Name)' ya está dentro del repositorio; se omite la copia sobre sí mismo." 'DarkGray'
            continue
        }
        $repoPluginFull = [IO.Path]::GetFullPath($repoPlugin).TrimEnd('\', '/')
        $localPluginFull = [IO.Path]::GetFullPath($localPlugin.FullName).TrimEnd('\', '/')
        if ($localPluginFull.Equals($repoPluginFull, [StringComparison]::OrdinalIgnoreCase)) {
            Say "Plugin '$($localPlugin.Name)' ya está en el destino; se omite la copia." 'DarkGray'
            continue
        }
        New-Item -ItemType Directory -Path $repoPlugin -Force | Out-Null
        # Copiar agentes, hooks, scripts, comandos, recursos y metadatos. Las Skills
        # se sincronizan aparte para respetar ignoredSkills y evitar sobrescrituras.
        foreach ($item in Get-ChildItem -LiteralPath $localPlugin.FullName -Force -ErrorAction SilentlyContinue) {
            if ($item.Name -ieq 'skills') { continue }
            Copy-Item -LiteralPath $item.FullName -Destination $repoPlugin -Recurse -Force
        }
        Say "Plugin sincronizado: $($localPlugin.Name) (recursos y estructura)" 'Green'
    }
}

function Ensure-IASPluginManifestsAndMarketplace([string]$RepoRoot) {
    $repoPlugins = Join-Path $RepoRoot 'plugins'
    $marketplacePath = Join-Path $RepoRoot '.claude-plugin\marketplace.json'
    New-Item -ItemType Directory -Path (Split-Path -Parent $marketplacePath) -Force | Out-Null
    if (Test-Path -LiteralPath $marketplacePath -PathType Leaf) {
        try { $market = Get-Content -LiteralPath $marketplacePath -Encoding UTF8 -Raw | ConvertFrom-Json }
        catch { Say "marketplace.json no es JSON válido; no se modificarán sus entradas: $($_.Exception.Message)" 'Yellow'; return }
    } else {
        $market = [PSCustomObject][ordered]@{
            name = 'ia-skills'
            owner = [PSCustomObject]@{ name = 'IA-SKILLS' }
            metadata = [PSCustomObject]@{ description = 'Marketplace de Skills y agentes para desarrollo móvil.'; version = '1.0.0' }
            plugins = @()
        }
    }
    if (-not $market.PSObject.Properties['plugins']) {
        $market | Add-Member -NotePropertyName plugins -NotePropertyValue @()
    }
    $entries = @($market.plugins)
    foreach ($pluginDir in Get-ChildItem -LiteralPath $repoPlugins -Directory -ErrorAction SilentlyContinue) {
        $name = $pluginDir.Name
        $description = Get-IASPluginDescription $name
        $manifestDir = Join-Path $pluginDir.FullName '.claude-plugin'
        $manifestPath = Join-Path $manifestDir 'plugin.json'
        New-Item -ItemType Directory -Path $manifestDir -Force | Out-Null
        if (Test-Path -LiteralPath $manifestPath -PathType Leaf) {
            try { $manifest = Get-Content -LiteralPath $manifestPath -Encoding UTF8 -Raw | ConvertFrom-Json }
            catch { Say "plugin.json inválido en '$name'; se conserva sin modificar." 'Yellow'; continue }
            if (-not $manifest.PSObject.Properties['name']) { $manifest | Add-Member -NotePropertyName name -NotePropertyValue $name }
            if (-not $manifest.PSObject.Properties['version']) { $manifest | Add-Member -NotePropertyName version -NotePropertyValue '1.0.0' }
            elseif (-not $manifest.version) { $manifest.version = '1.0.0' }
            if (-not $manifest.description) { $manifest | Add-Member -NotePropertyName description -NotePropertyValue $description -Force }
        } else {
            $manifest = [PSCustomObject][ordered]@{ name = $name; version = '1.0.0'; description = $description }
        }
        $manifest | ConvertTo-Json -Depth 30 | Set-Content -LiteralPath $manifestPath -Encoding UTF8

        $entryIndex = -1
        for ($i = 0; $i -lt $entries.Count; $i++) {
            if ([string]$entries[$i].name -ieq $name) { $entryIndex = $i; break }
        }
        if ($entryIndex -ge 0) {
            $entry = $entries[$entryIndex]
            if (-not $entry.PSObject.Properties['source'] -or -not $entry.source) { $entry | Add-Member -NotePropertyName source -NotePropertyValue "./plugins/$name" -Force }
            if (-not $entry.description) { $entry | Add-Member -NotePropertyName description -NotePropertyValue $description -Force }
            if ([string]$entry.version -ne [string]$manifest.version) { $entry | Add-Member -NotePropertyName version -NotePropertyValue ([string]$manifest.version) -Force }
            $entries[$entryIndex] = $entry
        } else {
            $entries += [PSCustomObject][ordered]@{
                name = $name
                source = "./plugins/$name"
                description = $description
                version = [string]$manifest.version
            }
            Say "Plugin registrado en marketplace: $name" 'Green'
        }
    }
    $market.plugins = @($entries | Sort-Object -Property @{ Expression = { if ($_.name -ieq 'general-mobile') { '0' } else { [string]$_.name } } })
    $market | ConvertTo-Json -Depth 50 | Set-Content -LiteralPath $marketplacePath -Encoding UTF8
}

function Update-IASRepositoryReadme([string]$RepoRoot) {
    $readmePath = Join-Path $RepoRoot 'README.md'
    $repoPlugins = Join-Path $RepoRoot 'plugins'
    if (-not (Test-Path -LiteralPath $readmePath -PathType Leaf)) {
        $readme = "# IA-SKILLS`r`n`r`nMarketplace de plugins mantenido automáticamente por IAS.`r`n"
    } else { $readme = Get-Content -LiteralPath $readmePath -Encoding UTF8 -Raw }

    $pluginDirs = @(Get-ChildItem -LiteralPath $repoPlugins -Directory | Sort-Object -Property @{ Expression = { if ($_.Name -ieq 'general-mobile') { '0' } else { $_.Name } } })
    $treeLines = @('## Estructura', '', '```text', '.', '├── .claude-plugin/', '│   └── marketplace.json', '├── plugins/')
    for ($i = 0; $i -lt $pluginDirs.Count; $i++) {
        $prefix = if ($i -eq $pluginDirs.Count - 1) { '└── ' } else { '├── ' }
        $treeLines += ($prefix + $pluginDirs[$i].Name + '/')
        $subPrefix = if ($i -eq $pluginDirs.Count - 1) { '    ' } else { '│   ' }
        $treeLines += ($subPrefix + '├── .claude-plugin/plugin.json')
        if (Test-Path -LiteralPath (Join-Path $pluginDirs[$i].FullName 'skills') -PathType Container) { $treeLines += ($subPrefix + '├── skills/') }
        if (Test-Path -LiteralPath (Join-Path $pluginDirs[$i].FullName 'agents') -PathType Container) { $treeLines += ($subPrefix + '├── agents/') }
        if (Test-Path -LiteralPath (Join-Path $pluginDirs[$i].FullName 'hooks') -PathType Container) { $treeLines += ($subPrefix + '├── hooks/') }
        if (Test-Path -LiteralPath (Join-Path $pluginDirs[$i].FullName 'commands') -PathType Container) { $treeLines += ($subPrefix + '├── commands/') }
        if (Test-Path -LiteralPath (Join-Path $pluginDirs[$i].FullName 'scripts') -PathType Container) { $treeLines += ($subPrefix + '└── scripts/') }
    }
    $treeLines += '```'
    $structure = $treeLines -join "`r`n"

    $pluginLines = @('## Plugins', '', '| Plugin | Skills | Agentes | Descripción |', '|---|---:|---:|---|')
    $installLines = @('', '### Instalación de plugins', '', 'Se instalan con `ias plugins` desde la carpeta del proyecto. Si prefieres instalarlos a mano en Claude Code, mira [docs/plugins.md](docs/plugins.md#instalar-los-plugins-a-mano).')
    foreach ($pluginDir in $pluginDirs) {
        $skillDirs = @()
        $skillsRoot = Join-Path $pluginDir.FullName 'skills'
        if (Test-Path -LiteralPath $skillsRoot -PathType Container) {
            $skillDirs = @(Get-ChildItem -LiteralPath $skillsRoot -Directory | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'SKILL.md') } | Sort-Object Name)
        }
        $agentsRoot = Join-Path $pluginDir.FullName 'agents'
        $agentCount = 0
        if (Test-Path -LiteralPath $agentsRoot -PathType Container) { $agentCount = @(Get-ChildItem -LiteralPath $agentsRoot -File -Recurse -ErrorAction SilentlyContinue).Count }
        $description = Get-IASPluginDescription $pluginDir.Name
        $skillNames = @($skillDirs | ForEach-Object { $_.Name }) -join ', '
        $detail = if ($skillNames) { $description + '<br><sub>' + $skillNames.Replace('|','\|') + '</sub>' } else { $description }
        $pluginLines += ('| `' + $pluginDir.Name + '` | ' + $skillDirs.Count + ' | ' + $agentCount + ' | ' + $detail + ' |')
    }
    $installLines += @('', '### Mantenimiento automático con IAS', '', 'Ejecuta `ias update` para actualizar MobiAI, sincronizar las Skills existentes, importar Skills nuevas, sincronizar la estructura completa de los plugins locales (incluidos agentes, comandos, hooks, scripts y recursos), crear los manifiestos `plugin.json` que falten, registrar los plugins en `marketplace.json`, actualizar esta sección del README, incrementar las versiones PATCH modificadas y publicar los cambios mediante Git.', '', '`config.json` es configuración local y no se publica. Usa `ignoredSkills` para excluir Skills y `modifiedSkills` para proteger Skills personalizadas: cuando cambie su fuente, IAS te preguntará si quieres aplicar la actualización o conservar tu versión local. Puedes indicar `plugin/skill` o solo el nombre de la Skill. IAS limita el commit a los plugins, el marketplace, este README y los archivos de código IAS gestionados; no incluye configuraciones personales.', '')
    $pluginSection = ($pluginLines + $installLines) -join "`r`n"

    # Actualiza exclusivamente el bloque de árbol dentro de ## Estructura.
    # No uses ## Plugins como delimitador: puede haber una guía extensa entre
    # ambas secciones y nunca debe eliminarse al refrescar el árbol.
    $structurePattern = '(?s)## Estructura[ \t]*\r?\n[ \t]*\r?\n```text[ \t]*\r?\n.*?\r?\n```(?=\r?\n|$)'
    $structureMatch = [regex]::Match($readme, $structurePattern)
    if ($structureMatch.Success) {
        $readme = [regex]::Replace($readme, $structurePattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $structure }, 1)
    } elseif ($readme -match '(?m)^## Estructura[ \t]*$') {
        # Si el README tiene el encabezado pero no el bloque esperado, añade el
        # árbol debajo del encabezado y conserva intacto todo el contenido previo.
        $treeBody = @($treeLines | Select-Object -Skip 1) -join "`r`n"
        $readme = [regex]::Replace($readme, '(?m)^## Estructura[ \t]*$', [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $m.Value + "`r`n`r`n" + $treeBody }, 1)
    } else {
        $readme = $structure + "`r`n`r`n" + $readme
    }
    if ($readme -match '(?s)## Plugins\s*.*?(?=\r?\n## )') {
        $readme = [regex]::Replace($readme, '(?s)## Plugins\s*.*?(?=\r?\n## )', [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $pluginSection }, 1)
    } elseif ($readme -match '(?s)## Plugins\s*.*$') {
        $readme = [regex]::Replace($readme, '(?s)## Plugins\s*.*$', [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $pluginSection }, 1)
    } else {
        $readme += "`r`n`r`n" + $pluginSection
    }

    # Mantener también actualizado el bloque de instalación tradicional para
    # que no queden comandos obsoletos de plugins que ya se hayan reorganizado.
    $dynamicInstallCommands = @($pluginDirs | ForEach-Object { '/plugin install ' + $_.Name + '@ia-skills' }) -join "`r`n"
    $installPattern = '(?s)(## Instalación.*?```[^
]*
?
)(/plugin install [^
]*(?:
?
/plugin install [^
]*)*)(
?
```)'
    $readme = [regex]::Replace($readme, $installPattern, [System.Text.RegularExpressions.MatchEvaluator]{
        param($m)
        $m.Groups[1].Value + $dynamicInstallCommands + $m.Groups[3].Value
    }, 1)

    Set-Content -LiteralPath $readmePath -Value $readme -Encoding UTF8
    Say "README.md actualizado automáticamente con $($pluginDirs.Count) plugins." 'Green'
}

function Invoke-AutomaticPluginVersionBumps($Config, [string]$PluginsPath) {
    $repoRoot = Get-IASRepositoryRoot -RepositoryPath ([string]$Config.repositoryPath)
    if (-not $repoRoot) {
        Say "No se detectó un repositorio Git válido. No se actualizarán versiones; revisa repositoryPath en config.json." "Yellow"
        return
    }

    $repoPlugins = Join-Path $repoRoot "plugins"
    $relativePluginRoot = Get-RelativeGitPath -Root $repoRoot -Path $repoPlugins
    if (-not $relativePluginRoot -or -not (Test-Path -LiteralPath $repoPlugins -PathType Container)) {
        Say "El repositorio no contiene una carpeta plugins válida. No se pueden calcular versiones." "Yellow"
        return
    }

    # Cambios sin commit (incluidos archivos nuevos) y cambios detectados por
    # huella de contenido desde la última ejecución de IAS.
    $changedFiles = @(Get-GitChangedFiles -RepoRoot $repoRoot)
    $prefix = $relativePluginRoot.TrimEnd('/') + '/'
    $pluginNames = @((Get-ChildItem -LiteralPath $repoPlugins -Directory | Select-Object -ExpandProperty Name))
    $changedPlugins = @()

    foreach ($file in $changedFiles) {
        if ($file -notmatch '(^|/)\.(claude|cursor)-plugin/plugin\.json$' -and
            $file -notmatch '^\.(claude|cursor)-plugin/marketplace\.json$' -and
            $file.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
            $remainder = $file.Substring($prefix.Length)
            $pluginName = ($remainder -split '/', 2)[0]
            if ($pluginName -in $pluginNames) { $changedPlugins += $pluginName }
        }
    }

    # El estado de IAS permite detectar cambios incluso si el usuario hizo
    # commit antes de ejecutar ias update.
    $stateDir = Join-Path $Root "state"
    $statePath = Join-Path $stateDir "plugin-content-hashes.json"
    $previousHashes = @{}
    if (Test-Path -LiteralPath $statePath -PathType Leaf) {
        try {
            $saved = Get-Content -LiteralPath $statePath -Encoding UTF8 -Raw | ConvertFrom-Json
            foreach ($property in $saved.PSObject.Properties) {
                $previousHashes[$property.Name] = [string]$property.Value
            }
        } catch {
            Say "No se pudo leer el estado de versiones; se utilizará Git diff en esta ejecución." "Yellow"
        }
    }

    $currentHashes = @{}
    foreach ($pluginName in $pluginNames) {
        $pluginDir = Join-Path $repoPlugins $pluginName
        $fingerprint = Get-DirectoryFingerprint -Path $pluginDir
        if ($fingerprint) {
            $currentHashes[$pluginName] = $fingerprint
            if ($previousHashes.ContainsKey($pluginName) -and
                $previousHashes[$pluginName] -ne $fingerprint) {
                $changedPlugins += $pluginName
            }
        }

        # Primera ejecución: detectar Skills ya confirmadas en Git que se
        # modificaron después del último cambio de versión de plugin.json.
        $skillPath = "$prefix$pluginName/skills"
        $manifestPath = "$prefix$pluginName/.claude-plugin/plugin.json"
        try {
            $skillCommit = @(& git -C $repoRoot log -1 --format=%ct HEAD -- $skillPath 2>$null)
            $manifestCommit = @(& git -C $repoRoot log -1 --format=%ct HEAD -- $manifestPath 2>$null)
            if ($LASTEXITCODE -eq 0 -and $skillCommit.Count -gt 0 -and $manifestCommit.Count -gt 0) {
                $skillTimestamp = 0L
                $manifestTimestamp = 0L
                if ([long]::TryParse(([string]$skillCommit[-1]).Trim(), [ref]$skillTimestamp) -and
                    [long]::TryParse(([string]$manifestCommit[-1]).Trim(), [ref]$manifestTimestamp) -and
                    $skillTimestamp -gt $manifestTimestamp) {
                    $changedPlugins += $pluginName
                }
            }
        } catch { }
    }

    $changedPlugins = @($changedPlugins | Sort-Object -Unique)
    if ($changedPlugins.Count -eq 0) {
        Say "Versiones: no hay cambios de contenido nuevos en los plugins." "Green"
    }

    $marketplacePath = Join-Path $repoRoot ".claude-plugin\marketplace.json"
    foreach ($pluginName in $changedPlugins) {
        $pluginManifest = Join-Path $repoPlugins "$pluginName\.claude-plugin\plugin.json"
        if (-not (Test-Path -LiteralPath $pluginManifest -PathType Leaf)) {
            Say "Plugin '$pluginName' cambió, pero no tiene plugin.json; se omite el versionado." "Yellow"
            continue
        }
        try { $manifest = Get-Content -LiteralPath $pluginManifest -Encoding UTF8 -Raw | ConvertFrom-Json }
        catch { Say "No se pudo leer plugin.json de '$pluginName': $($_.Exception.Message)" "Yellow"; continue }

        $oldVersion = [string]$manifest.version
        $manifestRelative = Get-RelativeGitPath -Root $repoRoot -Path $pluginManifest
        $headManifest = $null
        if ($manifestRelative) {
            try {
                $headText = @(& git -C $repoRoot show ("HEAD:{0}" -f $manifestRelative) 2>&1)
                if ($LASTEXITCODE -eq 0 -and $headText) {
                    try { $headManifest = ($headText -join "`n") | ConvertFrom-Json } catch { $headManifest = $null }
                }
            } catch { $headManifest = $null }
        }

        # Un plugin nuevo comienza en 1.0.0: no necesita bump en su primer alta.
        $manifestExistsInHead = $false
        if ($manifestRelative) {
            & git -C $repoRoot cat-file -e ("HEAD:{0}" -f $manifestRelative) 2>$null
            $manifestExistsInHead = ($LASTEXITCODE -eq 0)
        }
        if (-not $manifestExistsInHead) {
            Say "Plugin nuevo '$pluginName': se conserva su versión inicial $oldVersion." "Green"
            continue
        }

        # Si IAS ya incrementó la versión pero aún no se ha hecho commit,
        # todas las modificaciones adicionales quedan cubiertas por ese bump.
        if ($headManifest -and ([string]$headManifest.version -ne $oldVersion)) {
            Say "'$pluginName' ya tiene una versión pendiente de publicar ($([string]$headManifest.version) -> $oldVersion); no se vuelve a incrementar." "Yellow"
            continue
        }

        $newVersion = Increment-PatchVersion $oldVersion
        if (-not $newVersion) {
            Say "Versión '$oldVersion' de '$pluginName' no es SemVer X.Y.Z; se omite." "Yellow"
            continue
        }

        $manifest.version = $newVersion
        $manifest | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $pluginManifest -Encoding UTF8
        $names = @($pluginName)
        if ($manifest.name) { $names += [string]$manifest.name }
        $marketplaceUpdated = Update-MarketplaceVersion -MarketplacePath $marketplacePath -Names $names -NewVersion $newVersion

        if ($marketplaceUpdated) {
            Say "Versión automática: $pluginName $oldVersion -> $newVersion (plugin.json + marketplace.json)" "Green"
        } else {
            Say "Versión automática: $pluginName $oldVersion -> $newVersion; no se encontró una entrada coincidente en marketplace.json. Revisa el nombre del plugin." "Yellow"
        }
    }

    # Mantener marketplace.json alineado con plugin.json incluso si la versión
    # del plugin ya se había cambiado manualmente o en una ejecución anterior.
    foreach ($pluginName in $pluginNames) {
        $pluginManifest = Join-Path $repoPlugins "$pluginName\.claude-plugin\plugin.json"
        if (-not (Test-Path -LiteralPath $pluginManifest -PathType Leaf)) { continue }
        try {
            $manifestForSync = Get-Content -LiteralPath $pluginManifest -Encoding UTF8 -Raw | ConvertFrom-Json
            $manifestVersion = [string]$manifestForSync.version
            if (-not $manifestVersion) { continue }
            $namesForSync = @($pluginName)
            if ($manifestForSync.name) { $namesForSync += [string]$manifestForSync.name }
            if (Update-MarketplaceVersion -MarketplacePath $marketplacePath -Names $namesForSync -NewVersion $manifestVersion) {
                Say "marketplace.json sincronizado con plugin.json: $pluginName $manifestVersion" "Green"
            }
            Sync-CursorPluginVersion -RepoRoot $repoRoot -PluginName $pluginName -NewVersion $manifestVersion
        } catch {
            Say "No se pudo sincronizar marketplace.json para '$pluginName': $($_.Exception.Message)" "Yellow"
        }
    }

    # Guardar las huellas después del versionado para evitar incrementos
    # repetidos en ejecuciones sin cambios nuevos.
    try {
        New-Item -ItemType Directory -Path $stateDir -Force | Out-Null
        $savedHashes = [PSCustomObject]$currentHashes
        $savedHashes | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $statePath -Encoding UTF8
    } catch {
        Say "No se pudo guardar el estado de versiones de IAS: $($_.Exception.Message)" "Yellow"
    }
}

function Get-PluginSkillNames([string]$PluginsPath, [string]$RepositoryPath) {
    $names = @{}
    $roots = @($PluginsPath)
    $resolvedRepository = Resolve-PathValue $RepositoryPath
    if ($resolvedRepository) { $roots += (Join-Path $resolvedRepository "plugins") }
    foreach ($root in $roots) {
        if (-not $root -or -not (Test-Path -LiteralPath $root -PathType Container)) { continue }
        Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | ForEach-Object {
            $skillsDir = Join-Path $_.FullName "skills"
            if (Test-Path -LiteralPath $skillsDir -PathType Container) {
                Get-ChildItem -LiteralPath $skillsDir -Directory -ErrorAction SilentlyContinue | ForEach-Object {
                    $names[$_.Name.ToLowerInvariant()] = $true
                }
            }
        }
    }
    return $names
}

function Get-PluginChoices([string]$PluginsPath, [string]$RepositoryPath) {
    # Combina plugins locales con plugins del repositorio configurado. Esto permite
    # que plugins recién añadidos (por ejemplo flutter) estén disponibles aunque
    # todavía no exista su carpeta local en ~/.ias/plugins.
    $pluginNames = @{}
    if (Test-Path -LiteralPath $PluginsPath -PathType Container) {
        Get-ChildItem -LiteralPath $PluginsPath -Directory -ErrorAction SilentlyContinue | ForEach-Object {
            $pluginNames[$_.Name.ToLowerInvariant()] = $_.Name
        }
    }
    $repoRoot = $null
    if ($RepositoryPath) { $repoRoot = Get-GitRepositoryRoot -Candidates @($RepositoryPath) }
    if ($repoRoot) {
        $repoPlugins = Join-Path $repoRoot "plugins"
        if (Test-Path -LiteralPath $repoPlugins -PathType Container) {
            Get-ChildItem -LiteralPath $repoPlugins -Directory -ErrorAction SilentlyContinue | ForEach-Object {
                $pluginNames[$_.Name.ToLowerInvariant()] = $_.Name
            }
        }
    }
    return @($pluginNames.Values | Sort-Object)
}

function Save-IgnoredSkillToConfig([string]$SkillName, $Config, [bool]$DryRun) {
    if ($DryRun) {
        Say "WHATIF: se guardaría '$SkillName' en ignoredSkills de config.json" "Yellow"
        return $true
    }
    try {
        $configFile = $ConfigPath
        if (Test-Path -LiteralPath $configFile -PathType Leaf) {
            $configToSave = Get-Content -LiteralPath $configFile -Encoding UTF8 -Raw | ConvertFrom-Json
        } else {
            $configToSave = $Config
        }

        $names = @()
        if ($configToSave.PSObject.Properties['ignoredSkills']) {
            $names += @($configToSave.ignoredSkills)
        }
        $alreadyPresent = @($names | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ }) -contains $SkillName
        if (-not $alreadyPresent) { $names += $SkillName }
        $names = @($names | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ } | Sort-Object -Unique)

        if ($configToSave.PSObject.Properties['ignoredSkills']) {
            $configToSave.ignoredSkills = $names
        } else {
            $configToSave | Add-Member -NotePropertyName ignoredSkills -NotePropertyValue $names
        }

        $tempFile = "$configFile.tmp-$([guid]::NewGuid().ToString('N'))"
        $configToSave | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $tempFile -Encoding UTF8
        Move-Item -LiteralPath $tempFile -Destination $configFile -Force

        # Mantener también el objeto de configuración en memoria actualizado.
        if ($Config.PSObject.Properties['ignoredSkills']) {
            $Config.ignoredSkills = $names
        } else {
            $Config | Add-Member -NotePropertyName ignoredSkills -NotePropertyValue $names
        }
        Say "Exclusión guardada en config.json: $SkillName" "Green"
        return $true
    } catch {
        Say "No se pudo guardar '$SkillName' en ignoredSkills de config.json: $($_.Exception.Message)" "Red"
        return $false
    }
}

function Select-PluginForSkill([string]$SkillName, [string]$SkillPath, [string]$SourceRoot, [object[]]$PluginChoices) {
    Say "Skill nueva detectada: $SkillName" "Yellow"
    Write-Host "Carpeta donde se encontró: $SkillPath" -ForegroundColor Gray
    if ($SourceRoot -and $SourceRoot -ne $SkillPath) {
        Write-Host "Origen/fuente: $SourceRoot" -ForegroundColor Gray
    }
    $skillFile = Join-Path $SkillPath "SKILL.md"
    if (Test-Path -LiteralPath $skillFile) {
        $description = (Get-Content -LiteralPath $skillFile -Encoding UTF8 -TotalCount 18 -ErrorAction SilentlyContinue) -join "`n"
        if ($description) { Write-Host "`nDescripción / primeras líneas:`n$description`n" -ForegroundColor Gray }
    }
    while ($true) {
        Write-Host "¿Dónde quieres añadirla?" -ForegroundColor Cyan
        for ($i = 0; $i -lt $PluginChoices.Count; $i++) {
            Write-Host ("  [{0}] {1}" -f ($i + 1), $PluginChoices[$i])
        }
        Write-Host ("  [{0}] Ignorar" -f ($PluginChoices.Count + 1))
        $answer = Read-Host "Selecciona una opción"
        $number = 0
        if ([int]::TryParse($answer, [ref]$number)) {
            if ($number -ge 1 -and $number -le $PluginChoices.Count) { return [string]$PluginChoices[$number - 1] }
            if ($number -eq ($PluginChoices.Count + 1)) { return $null }
        }
        Write-Host "Opción no válida. Inténtalo de nuevo." -ForegroundColor Red
    }
}

function Add-NewSkillToPlugin([string]$Source, [string]$SkillName, [string]$PluginName, [string]$PluginsPath, [string]$RepositoryPath, [bool]$DryRun) {
    $localDestination = Join-Path $PluginsPath "$PluginName\skills\$SkillName"
    if (Test-Path -LiteralPath $localDestination) {
        Say "Ya existe en el plugin local; no se añadirá duplicada: $PluginName/$SkillName" "Yellow"
        return $false
    }
    Copy-SkillSafely -Source $Source -Destination $localDestination -WhatIf $DryRun
    if ($DryRun) { return $true }

    # Solo buscar el repositorio en repositoryPath configurado. No ejecutar Git
    # desde C:\Users\... ni desde el directorio de plugins local.
    $repoRoot = $null
    if ($RepositoryPath) { $repoRoot = Get-GitRepositoryRoot -Candidates @($RepositoryPath) }
    if ($repoRoot) {
        $repoPlugins = Join-Path $repoRoot "plugins"
        $repoDestination = Join-Path $repoPlugins "$PluginName\skills\$SkillName"
        if (Test-Path -LiteralPath (Join-Path $repoPlugins $PluginName) -PathType Container) {
            if (-not (Test-Path -LiteralPath $repoDestination)) {
                Copy-SkillSafely -Source $Source -Destination $repoDestination -WhatIf $false
                Say "Skill añadida al repositorio: plugins/$PluginName/skills/$SkillName" "Green"
            } else {
                Say "Ya existe en el repositorio: $PluginName/$SkillName" "Yellow"
            }
        } else {
            Say "El plugin '$PluginName' no existe en el repositorio detectado; se añadió solo a plugins locales." "Yellow"
        }
    } else {
        Say "No se detectó repositorio Git; la Skill se añadió solo a plugins locales." "Yellow"
    }
    return $true
}

function Process-NewSkills($Config, [string]$PluginsPath, [object[]]$SourceSkills, [hashtable]$Ignored) {
    $existing = Get-PluginSkillNames -PluginsPath $PluginsPath -RepositoryPath $Config.repositoryPath
    $pluginChoices = @(Get-PluginChoices -PluginsPath $PluginsPath -RepositoryPath $Config.repositoryPath)
    if ($pluginChoices.Count -eq 0) { Say "No hay plugins disponibles para asignar Skills nuevas." "Yellow"; return 0 }
    $incomingRoot = Resolve-PathValue $Config.incomingSkillsPath
    $manualSkills = @()
    if ($incomingRoot -and (Test-Path -LiteralPath $incomingRoot -PathType Container)) {
        $manualSkills = @(Get-SkillFolders -Roots @($incomingRoot))
    }
    $allCandidates = @($SourceSkills) + @($manualSkills)
    # Dedupe por nombre; prioridad: incoming-skills (manual) y luego sourcePaths.
    $unique = @{}
    foreach ($candidate in $manualSkills) { $unique[$candidate.Name.ToLowerInvariant()] = $candidate }
    foreach ($candidate in $SourceSkills) {
        $key = $candidate.Name.ToLowerInvariant()
        if (-not $unique.ContainsKey($key)) { $unique[$key] = $candidate }
    }
    $added = 0
    foreach ($candidate in ($unique.Values | Sort-Object Name)) {
        $key = $candidate.Name.ToLowerInvariant()
        if ($existing.ContainsKey($key)) { continue }
        if ($Ignored.ContainsKey($key)) { Say "Skill nueva ignorada por ignoredSkills en config.json: $($candidate.Name)" "Yellow"; continue }
        if (-not (Test-Path -LiteralPath (Join-Path $candidate.Path "SKILL.md") -PathType Leaf)) { continue }
        $targetPlugin = Select-PluginForSkill -SkillName $candidate.Name -SkillPath $candidate.Path -SourceRoot $candidate.Root -PluginChoices $pluginChoices
        if (-not $targetPlugin) {
            Say "Ignorada: $($candidate.Name)" "Yellow"
            [void](Save-IgnoredSkillToConfig -SkillName $candidate.Name -Config $Config -DryRun ([bool]$Config.dryRun))
            $Ignored[$key] = $true
            continue
        }
        $didAdd = Add-NewSkillToPlugin -Source $candidate.Path -SkillName $candidate.Name -PluginName $targetPlugin -PluginsPath $PluginsPath -RepositoryPath $Config.repositoryPath -DryRun ([bool]$Config.dryRun)
        if ($didAdd) {
            $added++
            if (-not $Config.dryRun) { $existing[$key] = $true }
        }
    }
    return $added
}

function Find-AndroidSdkManager([string]$CommandName) {
    $resolved = Get-Command $CommandName -ErrorAction SilentlyContinue
    if ($resolved) { return $resolved.Source }

    $sdkRoots = @()
    if ($env:ANDROID_HOME) { $sdkRoots += $env:ANDROID_HOME }
    if ($env:ANDROID_SDK_ROOT) { $sdkRoots += $env:ANDROID_SDK_ROOT }
    $sdkRoots += (Join-Path $env:LOCALAPPDATA "Android\Sdk")
    $sdkRoots += (Join-Path $HOME "AppData\Local\Android\Sdk")
    $sdkRoots = @($sdkRoots | Where-Object { $_ } | ForEach-Object { [Environment]::ExpandEnvironmentVariables($_) } | Sort-Object -Unique)

    foreach ($sdkRoot in $sdkRoots) {
        if (-not (Test-Path -LiteralPath $sdkRoot -PathType Container)) { continue }
        $toolsRoot = Join-Path $sdkRoot "cmdline-tools"
        if (-not (Test-Path -LiteralPath $toolsRoot -PathType Container)) { continue }
        $candidates = @()
        $latest = Join-Path $toolsRoot "latest\bin\sdkmanager.bat"
        if (Test-Path -LiteralPath $latest -PathType Leaf) { $candidates += $latest }
        $candidates += @(Get-ChildItem -LiteralPath $toolsRoot -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | ForEach-Object { Join-Path $_.FullName "bin\sdkmanager.bat" })
        foreach ($candidate in $candidates) {
            if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
        }
    }
    return $null
}


function ConvertTo-GitArgument([string]$Argument) {
    # Escapado compatible con la convención de argumentos de Windows.
    if ($null -eq $Argument -or $Argument.Length -eq 0) { return '""' }
    $builder = New-Object System.Text.StringBuilder
    [void]$builder.Append('"')
    $slashes = 0
    foreach ($character in $Argument.ToCharArray()) {
        if ($character -eq [char]92) {
            $slashes++
            continue
        }
        if ($character -eq [char]34) {
            if ($slashes -gt 0) { [void]$builder.Append(([char]92), (2 * $slashes + 1)) }
            else { [void]$builder.Append([char]92) }
            [void]$builder.Append([char]34)
            $slashes = 0
            continue
        }
        if ($slashes -gt 0) {
            [void]$builder.Append(([char]92), $slashes)
            $slashes = 0
        }
        [void]$builder.Append($character)
    }
    if ($slashes -gt 0) { [void]$builder.Append(([char]92), (2 * $slashes)) }
    [void]$builder.Append('"')
    return $builder.ToString()
}

function Invoke-GitNative([string]$WorkingDirectory, [string[]]$Arguments) {
    # No ejecutar git mediante el pipeline de PowerShell: en Windows PowerShell
    # 5.1, stderr puede convertirse en ErrorRecord y detener el script aunque
    # Git haya terminado con código 0 (por ejemplo, avisos LF/CRLF).
    $gitCommand = Get-Command git -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if (-not $gitCommand) {
        return [PSCustomObject]@{ ExitCode = 9009; StdOut = ""; StdErr = "No se encuentra git.exe en PATH." }
    }

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $gitCommand.Source
    $psi.WorkingDirectory = $WorkingDirectory
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $psi.Arguments = (($Arguments | ForEach-Object { ConvertTo-GitArgument ([string]$_) }) -join " ")

    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $psi
    try {
        $null = $process.Start()
        $stdoutTask = $process.StandardOutput.ReadToEndAsync()
        $stderrTask = $process.StandardError.ReadToEndAsync()
        $process.WaitForExit()
        $stdout = $stdoutTask.Result
        $stderr = $stderrTask.Result
        return [PSCustomObject]@{
            ExitCode = $process.ExitCode
            StdOut = [string]$stdout
            StdErr = [string]$stderr
        }
    } catch {
        return [PSCustomObject]@{ ExitCode = 1; StdOut = ""; StdErr = $_.Exception.Message }
    } finally {
        $process.Dispose()
    }
}

function Write-GitOutput($Result, [string]$Context) {
    if ($Result.StdOut) {
        foreach ($line in ($Result.StdOut -split "`r?`n" | Where-Object { $_ })) { Write-Host $line }
    }
    if ($Result.StdErr) {
        # stderr no implica fallo por sí mismo: Git puede emitir advertencias
        # LF/CRLF y devolver código 0. Se muestran como aviso y se continúa.
        foreach ($line in ($Result.StdErr -split "`r?`n" | Where-Object { $_ })) {
            Say "Git aviso ($Context): $line" "Yellow"
        }
    }
}

function Invoke-AutomaticGitCommitPush([string]$RepoRoot) {
    if ([string]::IsNullOrWhiteSpace($RepoRoot) -or
        -not (Test-Path -LiteralPath (Join-Path $RepoRoot ".git"))) {
        Say "Git automático omitido: no se ha encontrado un repositorio válido." "Yellow"
        return
    }

    # Verificar rama e identidad antes de tocar el índice.
    $branchResult = Invoke-GitNative -WorkingDirectory $RepoRoot -Arguments @("branch", "--show-current")
    Write-GitOutput $branchResult "branch"
    if ($branchResult.ExitCode -ne 0 -or [string]::IsNullOrWhiteSpace($branchResult.StdOut.Trim())) {
        Say "Git automático omitido: no se pudo determinar la rama actual (posible HEAD detached)." "Yellow"
        return
    }
    $branch = $branchResult.StdOut.Trim()

    $nameResult = Invoke-GitNative -WorkingDirectory $RepoRoot -Arguments @("config", "user.name")
    $emailResult = Invoke-GitNative -WorkingDirectory $RepoRoot -Arguments @("config", "user.email")
    if ($nameResult.ExitCode -ne 0 -or $emailResult.ExitCode -ne 0 -or
        [string]::IsNullOrWhiteSpace($nameResult.StdOut.Trim()) -or
        [string]::IsNullOrWhiteSpace($emailResult.StdOut.Trim())) {
        Say "Git automático omitido: configura git config user.name y git config user.email." "Yellow"
        return
    }

    # Se permiten cambios staged previos. El commit se limita expresamente a
    # plugins/ y .claude-plugin/marketplace.json, por lo que otros archivos
    # preparados por el usuario permanecen staged y fuera del commit de IAS.
    $stagedList = Invoke-GitNative -WorkingDirectory $RepoRoot -Arguments @("diff", "--cached", "--name-only")
    if ($stagedList.ExitCode -ne 0) {
        Write-GitOutput $stagedList "diff --cached --name-only"
        Say "No se pudo consultar el índice de Git; se omite commit/push." "Yellow"
        return
    }
    if (-not [string]::IsNullOrWhiteSpace($stagedList.StdOut)) {
        $managedPaths = @("plugins", ".claude-plugin/marketplace.json", ".cursor-plugin/marketplace.json")
        foreach ($optionalPath in @("README.md", "docs", "ias-core.ps1", "bin/ias-core.ps1", "Install-IAS.ps1")) {
            if (Test-Path -LiteralPath (Join-Path $RepoRoot ($optionalPath.Replace('/', '\')))) { $managedPaths += $optionalPath }
        }
        $stagedManaged = @($stagedList.StdOut -split "`r?`n" | Where-Object {
            $path = $_
            @($managedPaths | Where-Object { $path -eq $_ -or $path.StartsWith($_.TrimEnd('/') + '/') }).Count -gt 0
        })
        $stagedOther = @($stagedList.StdOut -split "`r?`n" | Where-Object {
            $path = $_
            $path -and @($managedPaths | Where-Object { $path -eq $_ -or $path.StartsWith($_.TrimEnd('/') + '/') }).Count -eq 0
        })
        if ($stagedOther.Count -gt 0) {
            Say "Hay otros archivos staged que no se incluirán en el commit de IAS: $($stagedOther -join ', ')" "Yellow"
        }
        if ($stagedManaged.Count -gt 0) {
            Say "Se incluirán cambios staged de archivos gestionados por IAS: $($stagedManaged -join ', ')" "Yellow"
        }
    }

    # Añadir plugins, marketplace, documentación y código IAS. Nunca incluir config.json.
    $managedPaths = @("plugins", ".claude-plugin/marketplace.json", ".cursor-plugin/marketplace.json")
    foreach ($optionalPath in @("README.md", "docs", "ias-core.ps1", "bin/ias-core.ps1", "Install-IAS.ps1")) {
        if (Test-Path -LiteralPath (Join-Path $RepoRoot ($optionalPath.Replace('/', '\')))) { $managedPaths += $optionalPath }
    }
    $addResult = Invoke-GitNative -WorkingDirectory $RepoRoot -Arguments (@("add", "--all", "--") + $managedPaths)
    Write-GitOutput $addResult "add"
    if ($addResult.ExitCode -ne 0) {
        Say "git add ha fallado (código $($addResult.ExitCode)); no se hará commit ni push." "Red"
        return
    }
    Say "Git add completado: plugins, marketplace, README y código IAS preparados (config.json excluido)." "Green"

    $diffResult = Invoke-GitNative -WorkingDirectory $RepoRoot -Arguments (@("diff", "--cached", "--quiet", "--") + $managedPaths)
    if ($diffResult.ExitCode -eq 0) {
        Say "Git: no hay cambios gestionados por IAS que confirmar; no se crea commit." "Green"
        return
    }
    if ($diffResult.ExitCode -ne 1) {
        Write-GitOutput $diffResult "diff --cached"
        Say "No se pudo comprobar el diff preparado; se omite commit/push." "Yellow"
        return
    }

    $commitMessage = "chore(ias): update skills and plugin versions"
    # Pathspec obligatorio: no confirmar cambios staged ajenos a IAS.
    $commitResult = Invoke-GitNative -WorkingDirectory $RepoRoot -Arguments (@(
        "commit", "-m", $commitMessage, "--"
    ) + $managedPaths)
    Write-GitOutput $commitResult "commit"
    if ($commitResult.ExitCode -ne 0) {
        Say "git commit ha fallado (código $($commitResult.ExitCode)); no se hará push." "Red"
        return
    }
    Say "Git commit creado: $commitMessage" "Green"

    $upstreamResult = Invoke-GitNative -WorkingDirectory $RepoRoot -Arguments @("rev-parse", "--abbrev-ref", "--symbolic-full-name", "@{u}")
    $hasUpstream = ($upstreamResult.ExitCode -eq 0 -and
        -not [string]::IsNullOrWhiteSpace($upstreamResult.StdOut.Trim()))

    if ($hasUpstream) {
        $pushResult = Invoke-GitNative -WorkingDirectory $RepoRoot -Arguments @("push")
    } else {
        $remoteResult = Invoke-GitNative -WorkingDirectory $RepoRoot -Arguments @("remote")
        if ($remoteResult.ExitCode -ne 0 -or
            @($remoteResult.StdOut -split "`r?`n" | Where-Object { $_ -eq "origin" }).Count -eq 0) {
            Say "El commit está guardado localmente, pero no existe upstream ni remoto origin. Configura el remoto y ejecuta git push." "Yellow"
            return
        }
        $pushResult = Invoke-GitNative -WorkingDirectory $RepoRoot -Arguments @("push", "-u", "origin", $branch)
    }

    Write-GitOutput $pushResult "push"
    if ($pushResult.ExitCode -ne 0) {
        Say "git push ha fallado (código $($pushResult.ExitCode)). El commit permanece en local; revisa autenticación, conexión o conflictos." "Red"
        return
    }
    Say "Git push completado correctamente (rama: $branch)." "Green"
}

function Invoke-Update {
    $cfg = Read-Config

    $validatedRepoRoot = Get-IASRepositoryRoot -RepositoryPath ([string]$cfg.repositoryPath)
    if ($validatedRepoRoot) {
        if ([string]$cfg.repositoryPath -ne $validatedRepoRoot) {
            Say "repositoryPath corregido automáticamente: $($cfg.repositoryPath) -> $validatedRepoRoot" "Yellow"
            $cfg.repositoryPath = $validatedRepoRoot
            try {
                $cfg | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $ConfigPath -Encoding UTF8
            } catch {
                Say "No se pudo guardar repositoryPath corregido en config.json: $($_.Exception.Message)" "Yellow"
            }
        } else {
            Say "Repositorio Git: $validatedRepoRoot" "Green"
        }
    } else {
        Say "No se encontró el repositorio IA-SKILLS. repositoryPath debe apuntar al clon Git que contiene plugins y .claude-plugin/marketplace.json. Ruta configurada: $($cfg.repositoryPath)" "Yellow"
    }

    $plugins = Resolve-PathValue $cfg.pluginsPath
    if (-not (Test-Path -LiteralPath $plugins -PathType Container)) { Fail "No existe la carpeta de plugins: $plugins" }

    # Protección explícita: MobiAI solo se actualiza si installed.json no registra packs globales.
    $installedState = Join-Path $HOME ".mobiai\state\installed.json"
    if ((Get-Command "mobiai" -ErrorAction SilentlyContinue) -and -not (Test-Path -LiteralPath $installedState)) {
        Fail "No existe installed.json para verificar los packs globales. Por seguridad no ejecutaré 'mobiai update'."
    }
    if (Test-Path -LiteralPath $installedState) {
        try {
            $state = Get-Content -LiteralPath $installedState -Encoding UTF8 -Raw | ConvertFrom-Json
            if ($state.packs -and @($state.packs.PSObject.Properties).Count -gt 0) {
                Fail "MobiAI registra packs instalados globalmente. Por seguridad no ejecutaré 'mobiai update'. Revisa $installedState."
            }
        } catch {
            if ($_.Exception.Message -like "MobiAI registra*") { throw }
            Fail "No puedo verificar installed.json; se cancela la actualización por seguridad."
        }
    }

    if (-not $cfg.skipOriginUpdates) {
        $commands = @($cfg.updateCommands)
        foreach ($entry in $commands) {
            $exe = [string]$entry.command
            $argsList = @($entry.args)
            $resolvedExe = $null
            if ($exe -ieq "sdkmanager") {
                Say "Android SDK detectado, pero sdkmanager está obsoleto en esta instalación. IAS no actualizará Command-line Tools automáticamente; se omite sin detener el proceso." "Yellow"
                continue
            }
            $commandInfo = Get-Command $exe -ErrorAction SilentlyContinue
            if ($commandInfo) { $resolvedExe = $commandInfo.Source }
            if (-not $resolvedExe) {
                Say "No está instalado '$exe'; se omite: $($entry.label)" "Yellow"
                continue
            }
            Say "Actualizando origen: $($entry.label) ($resolvedExe)"
            & $resolvedExe @argsList
            if ($LASTEXITCODE -ne 0) { Fail "Falló $resolvedExe $($argsList -join ' ') (código $LASTEXITCODE). No se sincronizarán archivos." }
        }
    }

    $incomingRootForCheck = Resolve-PathValue $cfg.incomingSkillsPath
    # Seguridad: las fuentes automáticas se restringen al catálogo de MobiAI.
    # Se descartan explícitamente .claude, .cursor, .agents y cualquier otra ruta.
    $roots = @()
    foreach ($configuredRoot in @($cfg.sourcePaths)) {
        $resolvedRoot = Resolve-PathValue ([string]$configuredRoot)
        # Comparación de rutas normalizadas: el patrón anterior [\/] no
        # reconocía correctamente las barras invertidas de Windows.
        if (Test-MobiAISkillRoot $resolvedRoot) {
            if (Test-Path -LiteralPath $resolvedRoot -PathType Container) {
                $roots += $resolvedRoot
                Say "Fuente MobiAI aceptada: $resolvedRoot" "Green"
            } else {
                Say "La carpeta de Skills de MobiAI no existe todavía: $resolvedRoot" "Yellow"
            }
        } else {
            Say "Fuente descartada (solo se admite el catálogo de Skills de MobiAI): $resolvedRoot" "Yellow"
        }
    }
    # La carpeta incoming-skills se mantiene como importación manual explícita,
    # no como fuente automática de .claude/.cursor.
    if ($incomingRootForCheck -and (Test-Path -LiteralPath $incomingRootForCheck -PathType Container)) {
        $roots = @($incomingRootForCheck) + $roots
    }
    $sourceSkills = @(Get-SkillFolders -Roots $roots)
    if ($sourceSkills.Count -eq 0) {
        Say "No se encontraron Skills nuevas/fuente en MobiAI ni en incoming-skills. Se continuará sin detener IAS." "Yellow"
    }

    $ignored = Get-IgnoredNames -Config $cfg
    $modifiedSourceState = Get-ModifiedSkillSourceState
    $pluginDirs = @(Get-ChildItem -LiteralPath $plugins -Directory)
    $updated = 0
    $modifiedKept = 0
    $updatedSkills = @()
    $ignoredCount = 0
    $notFound = @()

    foreach ($plugin in $pluginDirs) {
        $skillsDir = Join-Path $plugin.FullName "skills"
        if (-not (Test-Path -LiteralPath $skillsDir -PathType Container)) { continue }

        foreach ($skill in Get-ChildItem -LiteralPath $skillsDir -Directory) {
            if ($ignored.ContainsKey($skill.Name.ToLowerInvariant())) {
                Say "Protegida por ignoredSkills en config.json: $($plugin.Name)/$($skill.Name)" "Yellow"
                $ignoredCount++
                continue
            }

            $matches = @($sourceSkills | Where-Object { $_.Name -ieq $skill.Name })
            if ($matches.Count -eq 0) {
                $notFound += "$($plugin.Name)/$($skill.Name)"
                continue
            }
            if ($matches.Count -gt 1) {
                Say "Hay $($matches.Count) fuentes para '$($skill.Name)'; se usará la primera según sourcePaths." "Yellow"
            }

            $source = $matches[0].Path
            $modifiedDecision = Resolve-ModifiedSkillUpdate -Config $cfg -PluginName $plugin.Name -SkillName $skill.Name -Source $source -Destination $skill.FullName -SourceState $modifiedSourceState
            if ($modifiedDecision -eq 'keep') {
                $modifiedKept++
                continue
            }
            if ($modifiedDecision -eq 'updated') {
                if (-not $cfg.dryRun) {
                    $updated++
                    $updatedSkills += [PSCustomObject]@{ Plugin = $plugin.Name; Skill = $skill.Name; Source = $source }
                }
                continue
            }
            Copy-SkillSafely -Source $source -Destination $skill.FullName -WhatIf ([bool]$cfg.dryRun)
            if (-not $cfg.dryRun) {
                $updated++
                $updatedSkills += [PSCustomObject]@{ Plugin = $plugin.Name; Skill = $skill.Name; Source = $source }
            }
        }
    }

    $newSkillsAdded = Process-NewSkills -Config $cfg -PluginsPath $plugins -SourceSkills $sourceSkills -Ignored $ignored
    Say "Resumen: sincronizadas=$updated; protegidas modifiedSkills=$modifiedKept; nuevas añadidas=$newSkillsAdded; ignoradas=$ignoredCount; sin fuente=$($notFound.Count)" "Green"
    if (-not $cfg.dryRun) {
        Sync-UpdatedSkillsToRepository -Config $cfg -UpdatedSkills $updatedSkills -LocalPluginsPath $plugins
        # Las carpetas ~/.ias/plugins son la copia de trabajo de IAS. Sincronizar
        # también ediciones manuales realizadas directamente sobre esas Skills.
        $repoForSync = Get-IASRepositoryRoot -RepositoryPath ([string]$cfg.repositoryPath)
        if ($repoForSync) {
            # Incorporar plugins nuevos y sincronizar todos sus recursos; después
            # sincronizar Skills respetando ignoredSkills y completar marketplace/README.
            Sync-LocalPluginFoldersToRepository -LocalPluginsPath $plugins -RepoRoot $repoForSync -Config $cfg
            Sync-LocalPluginSkillsToRepository -LocalPluginsPath $plugins -RepoRoot $repoForSync -Config $cfg
            Ensure-IASPluginManifestsAndMarketplace -RepoRoot $repoForSync
            Update-IASRepositoryReadme -RepoRoot $repoForSync
        }
        Invoke-AutomaticPluginVersionBumps -Config $cfg -PluginsPath $plugins
        if ($repoForSync) {
            Invoke-AutomaticGitCommitPush -RepoRoot $repoForSync
        } else {
            Say "Git commit/push omitido: repositoryPath no apunta a un repositorio IA-SKILLS válido." "Yellow"
        }
    }
    foreach ($item in ($notFound | Sort-Object -Unique)) { Say "Sin fuente, no modificada: $item" "Yellow" }
    Say "Finalizado. No se han instalado plugins en Claude Code ni Cursor." "Green"
}

# ---------------------------------------------------------------------------
# ias plugins: elegir qué plugins de IA-SKILLS están instalados en Claude Code.
# general-mobile es obligatorio y no se puede desmarcar.
# ---------------------------------------------------------------------------
$IASMarketplaceName = 'ia-skills'
$IASMarketplaceRepo = 'martajimpac/skills'
$IASRequiredPlugins = @('general-mobile')
$IASPluginGroups = @(
    [PSCustomObject]@{ Key = 'A'; Label = 'Android';       Plugins = @('general-mobile', 'android') }
    [PSCustomObject]@{ Key = 'V'; Label = 'Android vídeo'; Plugins = @('general-mobile', 'android', 'android-video') }
    [PSCustomObject]@{ Key = 'K'; Label = 'KMP';           Plugins = @('general-mobile', 'android', 'kmp', 'ios') }
    [PSCustomObject]@{ Key = 'I'; Label = 'iOS';           Plugins = @('general-mobile', 'ios') }
    [PSCustomObject]@{ Key = 'F'; Label = 'Flutter';       Plugins = @('general-mobile', 'flutter') }
    [PSCustomObject]@{ Key = 'R'; Label = 'React Native';  Plugins = @('general-mobile') }
)

function Get-ClaudeCliPath {
    $cmd = Get-Command claude -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $cmd) { Fail "No se encontró el CLI 'claude' en el PATH. Instala Claude Code o abre una terminal donde 'claude' funcione." }
    return $cmd.Source
}

function Invoke-ClaudeCli([string]$Claude, [string]$WorkDir, [string[]]$Arguments, [switch]$Capture) {
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    Push-Location -LiteralPath $WorkDir
    try {
        if ($Capture) {
            $output = & $Claude @Arguments 2>$null
            return [PSCustomObject]@{ ExitCode = $LASTEXITCODE; Output = (@($output) -join "`n") }
        }
        & $Claude @Arguments
        return [PSCustomObject]@{ ExitCode = $LASTEXITCODE; Output = '' }
    } finally {
        Pop-Location
        $ErrorActionPreference = $previous
    }
}

function ConvertFrom-ClaudeJsonList([string]$Text) {
    if ([string]::IsNullOrWhiteSpace($Text)) { return @() }
    try { $parsed = $Text | ConvertFrom-Json } catch { return @() }
    return @($parsed | ForEach-Object { $_ })
}

function Get-NormalizedPath([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { return '' }
    try { return [IO.Path]::GetFullPath($Path).TrimEnd('\', '/').ToLowerInvariant() } catch { return $Path.ToLowerInvariant() }
}

function Get-IASCatalogPlugins([string]$CatalogPath) {
    if (-not $CatalogPath -or -not (Test-Path -LiteralPath $CatalogPath -PathType Leaf)) { return @() }
    try { $catalog = Get-Content -LiteralPath $CatalogPath -Encoding UTF8 -Raw | ConvertFrom-Json } catch { return @() }
    $items = @()
    foreach ($p in @($catalog.plugins)) {
        $name = [string]$p.name
        if (-not $name) { continue }
        $description = Get-IASPluginDescription $name
        if (-not $description) { $description = [string]$p.description }
        $items += [PSCustomObject]@{ Name = $name; Description = $description }
    }
    # Los obligatorios primero; el resto en el orden del catálogo.
    $required = @($items | Where-Object { $IASRequiredPlugins -contains $_.Name })
    $others = @($items | Where-Object { $IASRequiredPlugins -notcontains $_.Name })
    return @($required + $others)
}

function Get-InstalledIASPlugins([string]$Claude, [string]$Scope, [string]$ProjectPath) {
    $result = Invoke-ClaudeCli -Claude $Claude -WorkDir $ProjectPath -Arguments @('plugin', 'list', '--json') -Capture
    $installed = @{}
    $project = Get-NormalizedPath $ProjectPath
    foreach ($item in (ConvertFrom-ClaudeJsonList $result.Output)) {
        $id = [string]$item.id
        if ($id -notlike "*@$IASMarketplaceName") { continue }
        if ([string]$item.scope -ne $Scope) { continue }
        if ($Scope -ne 'user' -and (Get-NormalizedPath ([string]$item.projectPath)) -ne $project) { continue }
        $installed[$id.Substring(0, $id.Length - $IASMarketplaceName.Length - 1)] = $true
    }
    return $installed
}

function Show-IASPluginSelector([object[]]$Plugins, [hashtable]$Selected, [hashtable]$Installed, [string]$Header) {
    $groupsLine = ($IASPluginGroups | ForEach-Object { "[$($_.Key)] $($_.Label)" }) -join '  '
    $applyGroup = {
        param($group)
        $Selected.Clear()
        foreach ($name in $group.Plugins) { $Selected[$name] = $true }
    }
    foreach ($name in $IASRequiredPlugins) { $Selected[$name] = $true }

    $interactive = $true
    try { if ([Console]::IsInputRedirected) { $interactive = $false } } catch { $interactive = $false }

    if (-not $interactive) {
        # Modo sin teclado (entrada redirigida): lista numerada y una sola respuesta.
        Write-Host $Header
        for ($i = 0; $i -lt $Plugins.Count; $i++) {
            $p = $Plugins[$i]
            $mark = if ($Selected[$p.Name]) { 'x' } else { ' ' }
            $extra = if ($IASRequiredPlugins -contains $p.Name) { ' (obligatorio)' } elseif ($Installed[$p.Name]) { ' (instalado)' } else { '' }
            Write-Host ("  {0,2}. [{1}] {2}{3}" -f ($i + 1), $mark, $p.Name, $extra)
        }
        Write-Host "Grupos: $groupsLine"
        $answer = Read-Host "Números de los plugins que quieres (ej. 2,5), una letra de grupo o Enter para dejarlo como está"
        if ([string]::IsNullOrWhiteSpace($answer)) { return $Selected }
        $group = $IASPluginGroups | Where-Object { $_.Key -ieq $answer.Trim() } | Select-Object -First 1
        if ($group) { & $applyGroup $group; return $Selected }
        $Selected.Clear()
        foreach ($name in $IASRequiredPlugins) { $Selected[$name] = $true }
        foreach ($token in ($answer -split '[,\s;]+' | Where-Object { $_ })) {
            $n = 0
            if ([int]::TryParse($token, [ref]$n) -and $n -ge 1 -and $n -le $Plugins.Count) { $Selected[$Plugins[$n - 1].Name] = $true }
            else { Say "Opción no válida ignorada: $token" "Yellow" }
        }
        return $Selected
    }

    $index = 0
    $message = ''
    while ($true) {
        Clear-Host
        Write-Host $Header -ForegroundColor Cyan
        Write-Host ''
        for ($i = 0; $i -lt $Plugins.Count; $i++) {
            $p = $Plugins[$i]
            $required = $IASRequiredPlugins -contains $p.Name
            $cursor = if ($i -eq $index) { '>' } else { ' ' }
            $mark = if ($Selected[$p.Name]) { 'x' } else { ' ' }
            $extra = if ($required) { ' (obligatorio)' } elseif ($Installed[$p.Name]) { ' (instalado)' } else { '' }
            $color = if ($i -eq $index) { 'Yellow' } elseif ($required) { 'DarkGray' } else { 'White' }
            Write-Host ("{0} [{1}] {2,-18}{3}" -f $cursor, $mark, $p.Name, $extra) -ForegroundColor $color
            if ($i -eq $index -and $p.Description) { Write-Host ("        {0}" -f $p.Description) -ForegroundColor DarkGray }
        }
        Write-Host ''
        Write-Host "Grupos (sustituyen la selección): $groupsLine" -ForegroundColor Cyan
        Write-Host "Flechas arriba/abajo: moverse   Espacio: marcar/desmarcar   Enter: aplicar   Esc: cancelar" -ForegroundColor Gray
        if ($message) { Write-Host $message -ForegroundColor Yellow; $message = '' }

        $key = [Console]::ReadKey($true)
        switch ($key.Key) {
            'UpArrow'   { $index = ($index - 1 + $Plugins.Count) % $Plugins.Count; continue }
            'DownArrow' { $index = ($index + 1) % $Plugins.Count; continue }
            'Spacebar'  {
                $name = $Plugins[$index].Name
                if ($IASRequiredPlugins -contains $name) { $message = "$name es obligatorio y no se puede desmarcar." }
                elseif ($Selected[$name]) { $Selected.Remove($name) }
                else { $Selected[$name] = $true }
                continue
            }
            'Enter'  { return $Selected }
            'Escape' { return $null }
            default {
                $ch = ([string]$key.KeyChar).ToUpperInvariant()
                $group = $IASPluginGroups | Where-Object { $_.Key -eq $ch } | Select-Object -First 1
                if ($group) { & $applyGroup $group; $message = "Grupo aplicado: $($group.Label)" }
            }
        }
    }
}

function Invoke-PluginSelection([string[]]$Arguments) {
    $scope = 'project'
    $projectPath = (Get-Location).Path
    $dryRun = $false
    $assumeYes = $false
    for ($i = 0; $i -lt $Arguments.Count; $i++) {
        $arg = [string]$Arguments[$i]
        switch -Regex ($arg) {
            '^(-s|--scope)$' { $i++; $scope = [string]$Arguments[$i]; continue }
            '^--dry-run$'    { $dryRun = $true; continue }
            '^(-y|--yes)$'   { $assumeYes = $true; continue }
            '^-'             { Fail "Opción desconocida: $arg. Usa: ias help" }
            default          { $projectPath = $arg }
        }
    }
    if (@('project', 'user', 'local') -notcontains $scope) { Fail "Ámbito no válido: '$scope'. Usa project, user o local." }
    if (-not (Test-Path -LiteralPath $projectPath -PathType Container)) { Fail "No existe la carpeta del proyecto: $projectPath" }
    $projectPath = (Resolve-Path -LiteralPath $projectPath).Path

    $claude = Get-ClaudeCliPath

    # Marketplace: añadirlo si falta y actualizar el catálogo para ver los plugins publicados.
    $markets = ConvertFrom-ClaudeJsonList (Invoke-ClaudeCli -Claude $claude -WorkDir $projectPath -Arguments @('plugin', 'marketplace', 'list', '--json') -Capture).Output
    $market = $markets | Where-Object { $_.name -eq $IASMarketplaceName } | Select-Object -First 1
    if (-not $market) {
        if ($dryRun) { Say "WHATIF: claude plugin marketplace add $IASMarketplaceRepo" "Yellow" }
        else {
            Say "Añadiendo el marketplace $IASMarketplaceName ($IASMarketplaceRepo)..."
            $r = Invoke-ClaudeCli -Claude $claude -WorkDir $projectPath -Arguments @('plugin', 'marketplace', 'add', $IASMarketplaceRepo)
            if ($r.ExitCode -ne 0) { Fail "No se pudo añadir el marketplace $IASMarketplaceRepo." }
            $markets = ConvertFrom-ClaudeJsonList (Invoke-ClaudeCli -Claude $claude -WorkDir $projectPath -Arguments @('plugin', 'marketplace', 'list', '--json') -Capture).Output
            $market = $markets | Where-Object { $_.name -eq $IASMarketplaceName } | Select-Object -First 1
        }
    } elseif (-not $dryRun) {
        Say "Actualizando el catálogo $IASMarketplaceName..."
        $null = Invoke-ClaudeCli -Claude $claude -WorkDir $projectPath -Arguments @('plugin', 'marketplace', 'update', $IASMarketplaceName) -Capture
    }

    # Catálogo publicado (el que instala Claude Code); si no está, el del repositorio local.
    $catalogPath = $null
    if ($market -and $market.installLocation) { $catalogPath = Join-Path ([string]$market.installLocation) '.claude-plugin\marketplace.json' }
    if (-not $catalogPath -or -not (Test-Path -LiteralPath $catalogPath -PathType Leaf)) { $catalogPath = Join-Path $Root '.claude-plugin\marketplace.json' }
    $plugins = @(Get-IASCatalogPlugins $catalogPath)
    if ($plugins.Count -eq 0) { Fail "No se pudo leer la lista de plugins de $catalogPath" }

    $installed = Get-InstalledIASPlugins -Claude $claude -Scope $scope -ProjectPath $projectPath
    $selected = @{}
    foreach ($name in $installed.Keys) { $selected[$name] = $true }

    $where = if ($scope -eq 'user') { 'para tu usuario (todos los proyectos)' } else { "en el proyecto $projectPath (ámbito $scope)" }
    $header = "IAS - Plugins de $IASMarketplaceName $where"
    $selected = Show-IASPluginSelector -Plugins $plugins -Selected $selected -Installed $installed -Header $header
    if ($null -eq $selected) { Say "Cancelado. No se ha cambiado nada." "Yellow"; return }

    $toInstall = @($plugins | Where-Object { $selected[$_.Name] -and -not $installed[$_.Name] } | ForEach-Object { $_.Name })
    $toRemove = @($plugins | Where-Object { $installed[$_.Name] -and -not $selected[$_.Name] } | ForEach-Object { $_.Name })
    if ($toInstall.Count -eq 0 -and $toRemove.Count -eq 0) { Say "No hay cambios: los plugins marcados ya están instalados." "Green"; return }

    Write-Host ''
    Say "Cambios $where`:"
    foreach ($name in $toInstall) { Write-Host "  + instalar    $name" -ForegroundColor Green }
    foreach ($name in $toRemove) { Write-Host "  - desinstalar $name" -ForegroundColor Red }
    if ($dryRun) { Say "WHATIF: no se ha aplicado ningún cambio (--dry-run)." "Yellow"; return }
    if (-not $assumeYes) {
        $answer = Read-Host "¿Aplicar estos cambios? [s/N]"
        if ($answer -notmatch '^(s|si|sí|y|yes)$') { Say "Cancelado. No se ha cambiado nada." "Yellow"; return }
    }

    $failed = @()
    foreach ($name in $toInstall) {
        Say "Instalando $name..."
        $r = Invoke-ClaudeCli -Claude $claude -WorkDir $projectPath -Arguments @('plugin', 'install', "$name@$IASMarketplaceName", '--scope', $scope)
        if ($r.ExitCode -ne 0) { $failed += "instalar $name" }
    }
    foreach ($name in $toRemove) {
        Say "Desinstalando $name..."
        $r = Invoke-ClaudeCli -Claude $claude -WorkDir $projectPath -Arguments @('plugin', 'uninstall', "$name@$IASMarketplaceName", '--scope', $scope)
        if ($r.ExitCode -ne 0) { $failed += "desinstalar $name" }
    }

    if ($failed.Count -gt 0) { Say "No se pudo: $($failed -join ', ')" "Red" }
    else { Say "Plugins actualizados." "Green" }
    Say "Reinicia Claude Code para cargar los cambios. Si aún no lo has hecho, prepara el proyecto con: ias sdd" "Cyan"
    Say "En Cursor, marca los mismos plugins en Customize -> Marketplace." "Gray"
    if ($failed.Count -gt 0) { exit 1 }
}

function Get-GitBashPath {
    # Bash de Git for Windows. No se usa C:\Windows\System32\bash.exe (WSL): no ve las rutas de Windows igual.
    $candidates = @()
    $git = Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($git) {
        $gitRoot = Split-Path -Parent (Split-Path -Parent $git.Source)
        $candidates += (Join-Path $gitRoot 'bin\bash.exe')
        $candidates += (Join-Path $gitRoot 'usr\bin\bash.exe')
    }
    if ($env:ProgramFiles) { $candidates += (Join-Path $env:ProgramFiles 'Git\bin\bash.exe') }
    if ($env:LOCALAPPDATA) { $candidates += (Join-Path $env:LOCALAPPDATA 'Programs\Git\bin\bash.exe') }
    foreach ($c in $candidates) { if (Test-Path -LiteralPath $c -PathType Leaf) { return $c } }
    $bash = Get-Command bash -CommandType Application -ErrorAction SilentlyContinue |
        Where-Object { $_.Source -notmatch '\\Windows\\System32\\' } | Select-Object -First 1
    if ($bash) { return $bash.Source }
    Fail "No se encuentra bash (Git for Windows). Instala Git for Windows: https://git-scm.com/download/win"
}

function Invoke-SddSetup([string[]]$Arguments) {
    # Prepara el proyecto para SDD con general-mobile (lo que hacía /sdd_mobile) y lo comprueba (/sdd_init).
    $client = 'claude'
    $projectPath = (Get-Location).Path
    foreach ($arg in $Arguments) {
        switch -Regex ([string]$arg) {
            '^--cursor$' { $client = 'cursor'; continue }
            '^--claude$' { $client = 'claude'; continue }
            '^-'         { Fail "Opción desconocida: $arg. Usa: ias help" }
            default      { $projectPath = [string]$arg }
        }
    }
    if (-not (Test-Path -LiteralPath $projectPath -PathType Container)) { Fail "No existe la carpeta del proyecto: $projectPath" }
    $projectPath = (Resolve-Path -LiteralPath $projectPath).Path

    # general-mobile del repositorio local de IAS (no hace falta tener el plugin instalado).
    $pluginRoot = $null
    $candidates = @()
    if (Test-Path -LiteralPath $ConfigPath -PathType Leaf) {
        $cfg = Read-Config
        if ($cfg.pluginsPath) { $candidates += (Join-Path (Resolve-PathValue $cfg.pluginsPath) 'general-mobile') }
    }
    $candidates += (Join-Path $Root 'plugins\general-mobile')
    foreach ($c in $candidates) {
        if (Test-Path -LiteralPath (Join-Path $c 'scripts\project-init.sh') -PathType Leaf) { $pluginRoot = $c; break }
    }
    if (-not $pluginRoot) { Fail "No se encuentra plugins\general-mobile\scripts\project-init.sh en $Root. Ejecuta ias update." }

    $bash = Get-GitBashPath
    $toBash = { param([string]$p) $p -replace '\\', '/' }
    $clientDir = if ($client -eq 'cursor') { '.cursor' } else { '.claude' }

    $previousEncoding = [Console]::OutputEncoding
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8

        Say "Preparando $projectPath para SDD (general-mobile, $client)..."
        & $bash (& $toBash (Join-Path $pluginRoot 'scripts\project-init.sh')) $client (& $toBash $projectPath)
        if ($LASTEXITCODE -ne 0) { Fail "No se ha podido preparar el proyecto (ver el mensaje anterior)." }

        # Comprobación final: la copia de la skill del proyecto si existe; si no, la del plugin.
        $check = Join-Path $projectPath "$clientDir\skills\spec-driven-development\scripts\sdd-check.sh"
        if (-not (Test-Path -LiteralPath $check -PathType Leaf)) {
            $check = Join-Path $pluginRoot 'skills\spec-driven-development\scripts\sdd-check.sh'
        }
        Write-Host ''
        Say "Comprobando que el proyecto está listo para SDD..."
        & $bash (& $toBash $check) (& $toBash $projectPath)
        $checkExit = $LASTEXITCODE
    } finally {
        [Console]::OutputEncoding = $previousEncoding
    }

    Write-Host ''
    if ($checkExit -ne 0) {
        Say "El proyecto no está listo para SDD: corrige los [ERROR] de arriba y vuelve a ejecutar ias sdd." "Red"
        exit 1
    }
    Say "Proyecto listo. Siguiente paso: ias plugins (elige los plugins del proyecto) y reinicia Claude Code." "Green"
}

switch ($Command.ToLowerInvariant()) {
    "sdd" {
        try { Invoke-SddSetup -Arguments @($RemainingArgs | Where-Object { $_ }) } catch { Fail $_.Exception.Message }
    }
    "plugins" {
        try { Invoke-PluginSelection -Arguments @($RemainingArgs | Where-Object { $_ }) } catch { Fail $_.Exception.Message }
    }
    "test" {
        & (Join-Path $PSScriptRoot 'ias-test.ps1') -Arguments @($RemainingArgs | Where-Object { $_ })
        exit $LASTEXITCODE
    }
    "update" {
        try { Invoke-Update } catch { Fail $_.Exception.Message }
    }
    "status" {
        $cfg = Read-Config
        Say "Plugins: $(Resolve-PathValue $cfg.pluginsPath)"
        Say "Fuentes configuradas:"
        foreach ($p in $cfg.sourcePaths) {
            $resolved = Resolve-PathValue $p
            $exists = Test-Path -LiteralPath $resolved -PathType Container
            Write-Host ("  [{0}] {1}" -f ($(if ($exists) {"OK"} else {"FALTA"}), $resolved))
        }
    }
    "help" { 
        Write-Host "IAS - Skills updater"
        Write-Host "  ias update  Actualiza fuentes, sincroniza Skills y consulta cambios en modifiedSkills"
        Write-Host "  modifiedSkills en config.json protege Skills personalizadas y pregunta antes de aplicar cambios de su fuente."
        Write-Host "  ias sdd [ruta] [--cursor]"
        Write-Host "              Prepara el proyecto para SDD (agentes, skills de general-mobile, reglas en AGENTS.md, MobiAI)"
        Write-Host "              y comprueba que está listo. Ejecútalo antes de ias plugins y cada vez que actualices IA-SKILLS."
        Write-Host "  ias plugins [ruta] [--scope project|user|local] [--dry-run] [-y]"
        Write-Host "              Elige qué plugins de ia-skills instalar en Claude Code (general-mobile es obligatorio)."
        Write-Host "              Por defecto: proyecto de la carpeta actual, ámbito project."
        Write-Host "  ias test [ruta] [--all|--android] [--module m] [--tests patrón] [--rerun]"
        Write-Host "              Ejecuta rápido todos los tests del proyecto (Gradle o Flutter) y resume los fallos. Más: ias test --help"
        Write-Host "  ias status  Comprueba rutas configuradas"
        Write-Host "  ias help    Muestra esta ayuda"
    }
    default { Write-Host "Comando desconocido: $Command"; Write-Host "Usa: ias help"; exit 2 }
}
