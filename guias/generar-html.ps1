#requires -Version 5.1
# Genera, para cada guía .md de esta carpeta, un .html del mismo nombre donde las tareas
# (- [ ]) se pueden marcar. Usa plantilla.html. Ejecútalo después de editar una guía:
#   powershell -ExecutionPolicy Bypass -File guias\generar-html.ps1
$ErrorActionPreference = 'Stop'
$dir = $PSScriptRoot
$template = [IO.File]::ReadAllText((Join-Path $dir 'plantilla.html'), [Text.Encoding]::UTF8)
$utf8 = New-Object System.Text.UTF8Encoding($false)

Get-ChildItem -LiteralPath $dir -Filter '*.md' -File | Where-Object { $_.Name -ne 'README.md' } | ForEach-Object {
    $md = [IO.File]::ReadAllText($_.FullName, [Text.Encoding]::UTF8).Replace("`r`n", "`n")
    $titleMatch = [regex]::Match($md, '(?m)^# (.+)$')
    $title = if ($titleMatch.Success) { $titleMatch.Groups[1].Value.Trim() } else { $_.BaseName }
    $titleHtml = $title.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;')
    # El Markdown va dentro de un <script type="text/markdown">: solo hay que evitar que cierre la etiqueta.
    $mdSafe = [regex]::Replace($md, '</(script)', '<\/$1', 'IgnoreCase')
    $html = $template.Replace('{{TITLE}}', $titleHtml).Replace('{{MARKDOWN}}', $mdSafe.TrimEnd("`n"))
    $out = Join-Path $dir ($_.BaseName + '.html')
    [IO.File]::WriteAllText($out, $html, $utf8)
    Write-Host "[IAS] Generado $out" -ForegroundColor Green
}
