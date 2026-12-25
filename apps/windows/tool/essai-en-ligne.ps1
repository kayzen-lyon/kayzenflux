# Une 1.0 réellement installée se met à jour toute seule depuis le site en ligne.
$ErrorActionPreference = 'Stop'
$script:ko = 0
function Test-That($nom, $ok) { if ($ok) { "OK    $nom" } else { "ÉCHEC $nom"; $script:ko++ } }
function Get-Entries { @(Get-ItemProperty HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\* -EA SilentlyContinue | Where-Object DisplayName -like 'KAYZEN Flux*') }
$attendue = (Get-Content apps\windows\packaging\package.json -Raw | ConvertFrom-Json).version
gh release download v1.0.0 -R kayzen-lyon/kayzenflux -p 'kayzen-flux-1.0.0-win-x64.exe' -D v1
$dir = "$env:LOCALAPPDATA\Programs\kayzen-flux"; $d = "$env:APPDATA\KAYZEN Flux"
Start-Process v1\kayzen-flux-1.0.0-win-x64.exe -ArgumentList '/S' -Wait
Test-That '1.0 installée' ((Get-Entries).DisplayVersion -eq '1.0.0')
New-Item -ItemType Directory -Force $d | Out-Null
'{"downloadDir":"C:\\Essai","defaultPreset":"flac","autoUpdate":true}' | Set-Content "$d\settings.json" -Encoding utf8
'[{"id":"a","title":"Été fictif","author":"Essai","site":"exemple","preset":"opus","filePath":"C:\\Essai\\a.opus","fileName":"a.opus","sizeBytes":12,"durationSec":3,"thumbnail":null,"sourceUrl":"https://example.org/a","createdAt":"2026-12-01T10:00:00.000Z","favorite":true}]' | Set-Content "$d\library.json" -Encoding utf8
Start-Process "$dir\kayzen-flux.exe"
$pret = $null; $fin = (Get-Date).AddMinutes(6)
while (-not $pret -and (Get-Date) -lt $fin) { Start-Sleep 3; $pret = Get-ChildItem "$env:LOCALAPPDATA\*updater\pending\update-info.json" -EA SilentlyContinue }
Test-That 'la 1.0 a téléchargé la mise à jour annoncée par le site' ([bool]$pret)
if ($pret) { Get-ChildItem $pret.DirectoryName | ForEach-Object { "  $($_.Name) $($_.Length)" } }
Start-Sleep 5
# Fermeture normale de la fenêtre : la 1.0 installe alors la mise à jour.
Get-Process kayzen-flux | Where-Object MainWindowHandle -ne 0 | ForEach-Object { [void]$_.CloseMainWindow() }
$fin = (Get-Date).AddMinutes(3)
while ((Get-Entries).DisplayVersion -ne $attendue -and (Get-Date) -lt $fin) { Start-Sleep 3 }
Start-Sleep 5
Test-That "version installée : $((Get-Entries).DisplayVersion)" ((Get-Entries).DisplayVersion -eq $attendue)
Get-Process kayzen-flux -EA SilentlyContinue | Stop-Process -Force; Start-Sleep 2
Start-Process "$dir\kayzen-flux.exe"; Start-Sleep 25
Test-That 'la nouvelle version démarre et trouve son moteur' ([bool](Get-Content "$d\logs\flux.log" -EA SilentlyContinue | Select-String "Démarrage $([regex]::Escape($attendue)), moteur ready"))
Get-Content "$d\logs\flux.log" -EA SilentlyContinue | Select-Object -Last 5
Get-Process kayzen-flux -EA SilentlyContinue | Stop-Process -Force; Start-Sleep 2
$b = Get-Content "$d\library.json" -Raw -Encoding utf8 | ConvertFrom-Json
Test-That 'bibliothèque conservée' ($b[0].title -eq 'Été fictif' -and $b[0].favorite)
"Échecs : $script:ko"; exit $script:ko
