@echo off
chcp 65001 >nul
setlocal EnableDelayedExpansion

:: "URL=https://nuvem.umbraosm.com.br/public.php/dav/files/wRaAcA6cmwETDxX"

set "URL=https://raw.githubusercontent.com/santamariense/ibgecnefe2022toosm/refs/heads/main/other_tools/josm_plugins/cnefe-2022/dist/cnefe.jar"
set "TMP_ROOT=%TEMP%\josm_cnefe_%RANDOM%_%RANDOM%"
mkdir "%TMP_ROOT%" >nul 2>&1

set "PS_SCRIPT=%TMP_ROOT%\runner.ps1"

> "%PS_SCRIPT%" (
    echo Set-StrictMode -Version Latest
    echo $ErrorActionPreference = "Stop"
    echo.
    echo $Url = "%URL%"
    echo $AppDataPlugins    = Join-Path $env:APPDATA "JOSM\plugins"
    echo $LocalAppPlugins   = Join-Path $env:LOCALAPPDATA "JOSM\plugins"
    echo $LegacyJosmPlugins = Join-Path $env:USERPROFILE ".josm\plugins"
    echo $TmpDir          = "%TMP_ROOT%"
    echo.
    echo function Sanitize-FileName {
    echo     param([string]$Name^)
    echo     if ([string]::IsNullOrWhiteSpace($Name^)^) { return "" }
    echo     $leaf = [System.IO.Path]::GetFileName($Name^)
    echo     return (($leaf -replace '[^A-Za-z0-9._-]', '_'^).Trim(^)^)
    echo }
    echo.
    echo function Get-RemoteJarFileName {
    echo     param([string]$ContentDisposition, [string]$EffectiveUri^)
    echo     $candidate = ""
    echo     if (-not [string]::IsNullOrWhiteSpace($ContentDisposition^)^) {
    echo         if ($ContentDisposition -match "filename\*=([^;\r\n]+)"^) {
    echo             $rawStar = $Matches[1].Trim(^)
    echo             if ($rawStar -match "^[^']*'[^']*'(.*)$"^) {
    echo                 $candidate = [System.Uri]::UnescapeDataString($Matches[1]^)
    echo             } else {
    echo                 $candidate = [System.Uri]::UnescapeDataString($rawStar^)
    echo             }
    echo         }
    echo         if ([string]::IsNullOrWhiteSpace($candidate^) -and $ContentDisposition -match 'filename\s*=\s*"([^"]+)"'^) {
    echo             $candidate = $Matches[1]
    echo         } elseif ([string]::IsNullOrWhiteSpace($candidate^) -and $ContentDisposition -match 'filename\s*=\s*([^;\r\n]+)'^) {
    echo             $candidate = $Matches[1].Trim(^).Trim('"'^)
    echo         }
    echo     }
    echo     if ([string]::IsNullOrWhiteSpace($candidate^) -and -not [string]::IsNullOrWhiteSpace($EffectiveUri^)^) {
    echo         try {
    echo             $uriObj = [System.Uri]$EffectiveUri
    echo             $lastSeg = [System.IO.Path]::GetFileName($uriObj.AbsolutePath.TrimEnd('/'^)^)
    echo             if ($lastSeg -match '\.jar$'^) { $candidate = $lastSeg }
    echo         } catch {}
    echo     }
    echo     $safe = Sanitize-FileName -Name $candidate
    echo     if (-not [string]::IsNullOrWhiteSpace($safe^) -and $safe -ne "." -and $safe -ne ".."^) {
    echo         if ($safe -notmatch '\.jar$'^) { $safe = "$safe.jar" }
    echo         return $safe
    echo     }
    echo     return $null
    echo }
    echo.
    echo function Download-PluginFile {
    echo     param([string]$TargetUrl, [string]$OutFile^)
    echo     $result = [PSCustomObject]@{
    echo         Success = $false; ContentDisposition = ""; EffectiveUri = $TargetUrl; StatusCode = 0; ErrorMessage = ""
    echo     }
    echo     $handler = New-Object System.Net.Http.HttpClientHandler
    echo     $handler.AllowAutoRedirect = $true
    echo     $client = New-Object System.Net.Http.HttpClient($handler^)
    echo     $client.Timeout = [TimeSpan]::FromSeconds(60^)
    echo     try {
    echo         $response = $client.GetAsync($TargetUrl, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead^).GetAwaiter(^).GetResult(^)
    echo         $result.StatusCode = [int]$response.StatusCode
    echo         if ($null -ne $response.RequestMessage -and $null -ne $response.RequestMessage.RequestUri^) {
    echo             $result.EffectiveUri = $response.RequestMessage.RequestUri.AbsoluteUri
    echo         }
    echo         if ($null -ne $response.Content -and $null -ne $response.Content.Headers -and $null -ne $response.Content.Headers.ContentDisposition^) {
    echo             $cd = $response.Content.Headers.ContentDisposition
    echo             if (-not [string]::IsNullOrWhiteSpace($cd.FileNameStar^)^) {
    echo                 $result.ContentDisposition = "filename*=UTF-8''" + [System.Uri]::EscapeDataString($cd.FileNameStar^)
    echo             } elseif (-not [string]::IsNullOrWhiteSpace($cd.FileName^)^) {
    echo                 $result.ContentDisposition = 'filename="' + $cd.FileName.Trim('"'^) + '"'
    echo             } else {
    echo                 $result.ContentDisposition = $cd.ToString(^)
    echo             }
    echo         }
    echo         if (-not $response.IsSuccessStatusCode^) {
    echo             $result.ErrorMessage = "HTTP $($result.StatusCode)"
    echo             return $result
    echo         }
    echo         $bytes = $response.Content.ReadAsByteArrayAsync(^).GetAwaiter(^).GetResult(^)
    echo         if ($null -eq $bytes -or $bytes.Length -eq 0^) {
    echo             $result.ErrorMessage = "Arquivo vazio"
    echo             return $result
    echo         }
    echo         [System.IO.File]::WriteAllBytes($OutFile, $bytes^)
    echo         $result.Success = $true
    echo         return $result
    echo     } catch {
    echo         $result.ErrorMessage = $_.Exception.Message
    echo         return $result
    echo     } finally {
    echo         if ($null -ne $client^) { $client.Dispose(^) }
    echo         if ($null -ne $handler^) { $handler.Dispose(^) }
    echo     }
    echo }
    echo.
    echo function Test-IsHtmlContent {
    echo     param([string]$FilePath^)
    echo     $bytes = [System.IO.File]::ReadAllBytes($FilePath^)
    echo     $len = [Math]::Min($bytes.Length, 256^)
    echo     $snippet = [System.Text.Encoding]::UTF8.GetString($bytes, 0, $len^)
    echo     return ($snippet -match '<!doctype\s+html|<html'^)
    echo }
    echo.
    echo function Show-PluginsInFolder {
    echo     param([string]$FolderPath^)
    echo     Write-Host "Plugins (.jar) encontrados em '$FolderPath':"
    echo     if (-not (Test-Path -LiteralPath $FolderPath -PathType Container^)^) {
    echo         Write-Host "  (Pasta ainda não existe; será criada se você confirmar^)"
    echo         return
    echo     }
    echo     $jars = @(Get-ChildItem -LiteralPath $FolderPath -Filter "*.jar" -File -ErrorAction SilentlyContinue ^| Sort-Object Name^)
    echo     if ($jars.Count -eq 0^) {
    echo         Write-Host "  (Nenhum arquivo .jar encontrado^)"
    echo     } else {
    echo         foreach ($jar in $jars^) { Write-Host "  - $($jar.Name)" }
    echo     }
    echo }
    echo.
    echo function Get-JosmPluginFolders {
    echo     $foundList = New-Object System.Collections.Generic.List[string]
    echo     $addUnique = {
    echo         param([string]$p^)
    echo         if ([string]::IsNullOrWhiteSpace($p^)^) { return }
    echo         $norm = $p.TrimEnd('\', '/'^)
    echo         foreach ($existing in $foundList^) {
    echo             if ($existing.TrimEnd('\', '/'^).ToLowerInvariant(^) -eq $norm.ToLowerInvariant(^)^) { return }
    echo         }
    echo         $foundList.Add($norm^)
    echo     }
    echo     foreach ($cand in @($AppDataPlugins, $LocalAppPlugins, $LegacyJosmPlugins^)^) {
    echo         if (Test-Path -LiteralPath $cand -PathType Container^) { ^& $addUnique $cand }
    echo     }
    echo     $skipRegex = '\\(AppData\\Local\\Temp|AppData\\Local\\Microsoft\\Windows\\INetCache|Downloads|github|\.git|node_modules|org\\openstreetmap\\josm\\plugins|build^)(\\|$)'
    echo     if (-not [string]::IsNullOrWhiteSpace($env:USERPROFILE^) -and (Test-Path -LiteralPath $env:USERPROFILE^)^) {
    echo         $dirs = Get-ChildItem -Path $env:USERPROFILE -Directory -Recurse -ErrorAction SilentlyContinue ^| Where-Object {
    echo             $_.Name -ieq "plugins" -and $_.FullName -imatch "josm" -and $_.FullName -notmatch $skipRegex
    echo         }
    echo         foreach ($d in $dirs^) { ^& $addUnique $d.FullName }
    echo     }
    echo     return @($foundList^)
    echo }
    echo.
    echo Write-Host "=== Instalador de Plugin do JOSM (CNEFE 2022) - Windows ==="
    echo Write-Host ""
    echo Write-Host "Baixando plugin de:"
    echo Write-Host "  $Url"
    echo Write-Host ""
    echo $tmpDownload = Join-Path $TmpDir "plugin_download.bin"
    echo $dl = Download-PluginFile -TargetUrl $Url -OutFile $tmpDownload
    echo if (-not $dl.Success^) {
    echo     $dl = Download-PluginFile -TargetUrl (($Url.TrimEnd('/'^)^) + "/download"^) -OutFile $tmpDownload
    echo }
    echo if (-not $dl.Success^) {
    echo     Write-Host "Erro: não foi possível baixar o arquivo do servidor ($($dl.ErrorMessage)^)."
    echo     exit 1
    echo }
    echo if (Test-IsHtmlContent -FilePath $tmpDownload^) {
    echo     Write-Host "Aviso: o servidor retornou uma página HTML em vez de um arquivo binário direto."
    echo     exit 1
    echo }
    echo $finalFileName = Get-RemoteJarFileName -ContentDisposition $dl.ContentDisposition -EffectiveUri $dl.EffectiveUri
    echo if ([string]::IsNullOrWhiteSpace($finalFileName^)^) { $finalFileName = "cnefe2022.jar" }
    echo Write-Host "Nome original do arquivo identificado: $finalFileName"
    echo Write-Host ""
    echo $collectedDirs = @(Get-JosmPluginFolders^)
    echo $targetDirs = @()
    echo $multiMode = $false
    echo if ($collectedDirs.Count -eq 0^) {
    echo     Write-Host "Nenhuma pasta de plugins do JOSM foi encontrada automaticamente."
    echo     Write-Host "Como não foi possível detectar a pasta correta, o arquivo será copiado para todas as pastas possíveis:"
    echo     Write-Host "  - $AppDataPlugins"
    echo     Write-Host "  - $LegacyJosmPlugins"
    echo     $targetDirs = @($AppDataPlugins, $LegacyJosmPlugins^)
    echo     $multiMode = $true
    echo } elseif ($collectedDirs.Count -eq 1 -and
    echo         $collectedDirs[0].ToLowerInvariant(^) -eq $AppDataPlugins.ToLowerInvariant(^) -and
    echo         -not (Test-Path -LiteralPath $LegacyJosmPlugins -PathType Container^) -and
    echo         -not (Test-Path -LiteralPath $LocalAppPlugins -PathType Container^)^) {
    echo     Write-Host "Pasta única detectada: $($collectedDirs[0])"
    echo     $targetDirs = @($collectedDirs[0]^)
    echo     $multiMode = $false
    echo } else {
    echo     Write-Host "Não foi possível detectar uma única pasta com segurança (múltiplas pastas encontradas^):"
    echo     foreach ($d in $collectedDirs^) { Write-Host "  - $d" }
    echo     Write-Host "O arquivo '$finalFileName' será inserido em TODAS as pastas possíveis acima após sua confirmação."
    echo     $targetDirs = @($collectedDirs^)
    echo     $multiMode = $true
    echo }
    echo Write-Host ""
    echo foreach ($dir in $targetDirs^) {
    echo     Show-PluginsInFolder -FolderPath $dir
    echo     Write-Host ""
    echo }
    echo if ($multiMode^) {
    echo     $prompt = "Confirmar a cópia de '$finalFileName' para TODAS as $($targetDirs.Count) pastas listadas? [s/N]"
    echo } else {
    echo     $prompt = "Confirmar a instalação de '$finalFileName' em '$($targetDirs[0])'? [s/N]"
    echo }
    echo $answer = Read-Host $prompt
    echo if ($answer -notmatch '^(s|sim^)$'^) {
    echo     Write-Host "Instalação cancelada. Nenhum arquivo foi copiado."
    echo     exit 0
    echo }
    echo $copiedAny = $false
    echo foreach ($dir in $targetDirs^) {
    echo     try {
    echo         if (-not (Test-Path -LiteralPath $dir -PathType Container^)^) {
    echo             New-Item -ItemType Directory -Path $dir -Force ^| Out-Null
    echo         }
    echo         $destPath = Join-Path $dir $finalFileName
    echo         Copy-Item -LiteralPath $tmpDownload -Destination $destPath -Force
    echo         Write-Host "Copiado com sucesso para: $destPath"
    echo         $copiedAny = $true
    echo     } catch {
    echo         Write-Host "Erro ao copiar o arquivo para '$dir': $($_.Exception.Message)"
    echo     }
    echo }
    echo if (-not $copiedAny^) {
    echo     Write-Host "Falha ao copiar o arquivo em todas as pastas."
    echo     exit 1
    echo }
    echo Write-Host ""
    echo Write-Host "===================================================================="
    echo Write-Host "Próximos passos:"
    echo Write-Host "Abra o JOSM -> F12 -> Plugins -> Ative/Atualize o plugin CNEFE 2022."
    echo Write-Host "===================================================================="
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%PS_SCRIPT%"
set "EXIT_CODE=%ERRORLEVEL%"

rmdir /s /q "%TMP_ROOT%" >nul 2>&1
echo.
pause
exit /b %EXIT_CODE%
