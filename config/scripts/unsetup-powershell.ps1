<#
.SYNOPSIS
Deshace las configuraciones inyectadas para Neovim.
Elimina iterativamente todos los Ctrl+Shift+algo generados.
#>

Write-Host "1. Restaurando atajos de PSReadLine..." -ForegroundColor Cyan
if (Get-Module -Name PSReadLine) {
    Remove-Module PSReadLine
    Import-Module PSReadLine
    Write-Host "   Atajos de PSReadLine restaurados." -ForegroundColor Green
}

Write-Host "`n2. Restaurando Windows Terminal (settings.json)..." -ForegroundColor Cyan

# Remove only the F11 rule inserted by setup, including in Preview and unpackaged installs.
$F11SettingsPaths = @(
    "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json",
    "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json",
    "$env:LOCALAPPDATA\Microsoft\Windows Terminal\settings.json"
) | Where-Object { Test-Path -LiteralPath $_ }
$F11Pattern = '(?m)^[ \t]*// FoxVim F11 passthrough\r?\n[ \t]*\{\s*(?:"keys"\s*:\s*"f11"\s*,\s*"id"\s*:\s*"unbound"|"command"\s*:\s*"unbound"\s*,\s*"keys"\s*:\s*"f11")\s*\}\s*,?\r?\n?'
foreach ($F11SettingsPath in $F11SettingsPaths) {
    $F11Content = Get-Content -LiteralPath $F11SettingsPath -Raw
    $F11Cleaned = [regex]::Replace($F11Content, $F11Pattern, '')
    if ($F11Cleaned -cne $F11Content) {
        Copy-Item -LiteralPath $F11SettingsPath -Destination "$F11SettingsPath.f11_undo_backup" -Force
        Set-Content -LiteralPath $F11SettingsPath -Value $F11Cleaned -Encoding UTF8 -NoNewline
        Write-Host "   Atajo F11 restaurado: $F11SettingsPath" -ForegroundColor Green
    }
}

$SettingsPath = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
$BackupPath = "$SettingsPath.undo_backup"

if (-not (Test-Path $SettingsPath)) {
    Write-Warning "No se encontró settings.json."
    exit
}

Copy-Item -Path $SettingsPath -Destination $BackupPath -Force
$Content = Get-Content -Path $SettingsPath -Raw
$OriginalContent = $Content

# Recreamos la misma lista para saber qué buscar y destruir
$Atajos = @(
    @{ Codigo = 114; Mod = "7u"; Tecla = "ctrl+alt+r"; Id = "FoxVim.ProjectReplace" }
    @{ Codigo = 113; Mod = "6u"; Tecla = "ctrl+shift+q"; Id = "FoxVim.Mode.q" }
    @{ Codigo = 114; Mod = "6u"; Tecla = "ctrl+shift+r"; Id = "FoxVim.Mode.r" }
    @{ Codigo = 111; Mod = "7u"; Tecla = "ctrl+alt+o" }
    @{ Codigo = 13; Mod = "5u"; Tecla = "ctrl+enter" }
    @{ Codigo = 32; Mod = "5u"; Tecla = "ctrl+space" }
    @{ Codigo = 59; Mod = "5u"; Tecla = "ctrl+;" }
    @{ Codigo = 44; Mod = "5u"; Tecla = "ctrl+," }
    @{ Codigo = 46; Mod = "5u"; Tecla = "ctrl+." }
    @{ Codigo = 39; Mod = "5u"; Tecla = "ctrl+'" }
    @{ Codigo = 39; Mod = "6u"; Tecla = "ctrl+shift+'" }
    @{ Codigo = 32; Mod = "6u"; Tecla = "ctrl+shift+space" }
    @{ Codigo = 13; Mod = "6u"; Tecla = "ctrl+shift+enter" }
)

# Agregamos TODAS las letras (sin excluir ninguna, para limpiar todo por si acaso)
for ($i = 65; $i -le 90; $i++) {
    $letra = ([char]$i).ToString().ToLower()
    $Atajos += @{ Codigo = $i; Mod = "6u"; Tecla = "ctrl+shift+$letra" }
}

# Agregamos TODOS los números para limpiar (tanto 5u como 6u)
for ($i = 48; $i -le 57; $i++) {
    $numero = ([char]$i).ToString()
    $Atajos += @{ Codigo = $i; Mod = "5u"; Tecla = "ctrl+$numero" }
    $Atajos += @{ Codigo = $i; Mod = "6u"; Tecla = "ctrl+shift+$numero" }
}

# --- ELIMINACIÓN DINÁMICA ---
foreach ($atajo in $Atajos) {
    $tecla = $atajo.Tecla
    $codigo = $atajo.Codigo
    $mod = $atajo.Mod

    if ($codigo -eq 39 -or $atajo.Id) {
        $actionId = if ($atajo.Id) { $atajo.Id } else { "FoxVim.Comment.$mod" }
        $escapedId = [regex]::Escape($actionId)
        $Content = [regex]::Replace($Content, '\{[^{}]*"id"\s*:\s*"' + $escapedId + '"[^{}]*\}\s*,?', '')
        $Content = [regex]::Replace($Content, '\{\s*"command"\s*:\s*\{[^{}]*\}\s*,\s*"id"\s*:\s*"' + $escapedId + '"\s*\}\s*,?', '')
    }

    # Construimos la expresión regular exacta para este bloque JSON
    $EscapedKey = [regex]::Escape($tecla)
    $Pattern = '(?s)\s*\{\s*"command":\s*\{\s*"action":\s*"sendInput",\s*"input":\s*"\\u001b\[' + $codigo + ';' + $mod + '"\s*\},\s*"keys":\s*"' + $EscapedKey + '"\s*\},?'

    if ($Content -match '"keys":\s*"' + $EscapedKey + '"') {
        $Content = $Content -replace $Pattern, ''
        Write-Host "   [-] Atajo eliminado: $tecla" -ForegroundColor Yellow
    }
}

# --- ELIMINACIÓN DE CONFIGURACIÓN VISUAL ---
$Content = $Content -replace '(?s)\s*"useAcrylic"\s*:\s*(true|false),?', ''
$Content = $Content -replace '(?s)\s*"opacity"\s*:\s*\d+,?', ''
$Content = $Content -replace '(?s)\s*"acrylicOpacity"\s*:\s*[\d\.]+,?', ''
$Content = $Content -replace '(?s)\s*"padding"\s*:\s*"[^"]*",?', ''
$Content = $Content -replace '(?s)\s*"scrollbarState"\s*:\s*"[^"]*",?', ''

if ($OriginalContent -ne $Content) {
    Set-Content -Path $SettingsPath -Value $Content -Encoding UTF8
    Write-Host "   Configuración limpiada con éxito (atajos y visual)." -ForegroundColor Green
    Write-Host "`n¡LISTO! Cierra y vuelve a abrir Windows Terminal." -ForegroundColor Cyan
} else {
    Write-Host "   No se encontraron configuraciones de Neovim que eliminar." -ForegroundColor Green
}
