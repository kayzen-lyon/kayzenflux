# Installe la 1.0 publiée, dépose des données fictives, puis installe cette version par-dessus.
$ErrorActionPreference = 'Stop'
$script:ko = 0
function Test-That($nom, $ok) { if ($ok) { "OK    $nom" } else { "ÉCHEC $nom"; $script:ko++ } }
function Get-Entries { @(Get-ItemProperty HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\* -EA SilentlyContinue | Where-Object DisplayName -like 'KAYZEN Flux*') }
gh release download v1.0.0 -R kayzen-lyon/kayzenflux -p 'kayzen-flux-1.0.0-win-x64.exe' -D v1
$dir = if ($env:CAS -eq 'dossier') { 'C:\Flux Perso\KAYZEN Flux' } else { "$env:LOCALAPPDATA\Programs\kayzen-flux" }
$a = if ($env:CAS -eq 'dossier') { "/S /D=$dir" } else { '/S' }
Start-Process v1\kayzen-flux-1.0.0-win-x64.exe -ArgumentList $a -Wait
$e = Get-Entries; "1.0 : $($e.Count) entrée, $($e.DisplayVersion), $($e.UninstallString)"
Test-That '1.0 installée au bon endroit' (Test-Path "$dir\kayzen-flux.exe")
# Premier lancement réel de la 1.0 (crée ses fichiers et le lien kayzenflux://)
Start-Process "$dir\kayzen-flux.exe"; Start-Sleep 15
Get-Process kayzen-flux -EA SilentlyContinue | Stop-Process -Force; Start-Sleep 3
$d = "$env:APPDATA\KAYZEN Flux"; New-Item -ItemType Directory -Force "$d\whisper" | Out-Null
'{"downloadDir":"C:\\Médias été","defaultPreset":"flac","sponsorBlock":true,"embedMetadata":true,"subtitles":false,"maxParallel":3,"filenameTemplate":"title-id","autoUpdate":false}' | Set-Content "$d\settings.json" -Encoding utf8
'[{"id":"a","title":"Été 🎵 fictif","author":"Essai","site":"exemple","preset":"opus","filePath":"C:\\Médias été\\a.opus","fileName":"a.opus","sizeBytes":12,"durationSec":3,"thumbnail":null,"sourceUrl":"https://example.org/a","createdAt":"2026-12-01T10:00:00.000Z","favorite":true}]' | Set-Content "$d\library.json" -Encoding utf8
'[{"id":"s","url":"https://example.org/feed","title":"Fictif","seen":["1"]}]' | Set-Content "$d\subscriptions.json" -Encoding utf8
'modele' | Set-Content "$d\whisper\modele.bin"
$noms = 'settings.json','library.json','subscriptions.json','whisper\modele.bin'
$avant = $noms | ForEach-Object { (Get-FileHash "$d\$_").Hash }
$opt = if ($env:CAS -eq 'visible') { '--updated --force-run' } else { '--updated /S' }
"2.0 lancée avec : $opt"
$neuf = Get-Item v2\kayzen-flux-*-win-x64.exe
$version = $neuf.Name -replace '^kayzen-flux-(.+)-win-x64\.exe$', '$1'
if ($env:CAS -eq 'recente') {
  # Dernière version publiée, installée entre les deux : le cas des utilisateurs déjà à jour.
  gh release download -R kayzen-lyon/kayzenflux -p 'kayzen-flux-*-win-x64.exe' -D entre
  $entre = Get-Item entre\*.exe; Start-Process $entre.FullName -ArgumentList '--updated /S' -Wait
  "Version intermédiaire : $((Get-Entries).DisplayVersion)"
}
$t = Get-Date
$p = Start-Process $neuf.FullName -ArgumentList $opt -PassThru
$fini = $p.WaitForExit(180000); "Installeur : fini=$fini, code=$($p.ExitCode), $([int]((Get-Date)-$t).TotalSeconds) s"
Test-That 'installeur terminé sans intervention' $fini
if ($env:CAS -eq 'visible') { Start-Sleep 8; Test-That '2.0 relancée automatiquement' ([bool](Get-Process kayzen-flux -EA SilentlyContinue)); Get-Process kayzen-flux -EA SilentlyContinue | Stop-Process -Force; Start-Sleep 2 }
$e = Get-Entries
Test-That "une seule entrée de désinstallation ($($e.Count))" ($e.Count -eq 1)
Test-That "version affichée $($e.DisplayVersion)" ($e.DisplayVersion -eq $version)
Test-That 'même dossier' (Test-Path "$dir\flutter_windows.dll")
Test-That 'ancien Electron retiré' (-not (Test-Path "$dir\resources\app.asar") -and -not (Test-Path "$dir\icudtl.dat"))
$apres = $noms | ForEach-Object { (Get-FileHash "$d\$_").Hash }
Test-That 'données intactes' (-not (Compare-Object $avant $apres))
$cmd = (Get-ItemProperty 'HKCU:\Software\Classes\kayzenflux\shell\open\command' -EA SilentlyContinue).'(default)'
"Lien : $cmd"; Test-That 'lien kayzenflux:// vers la 2.0' ($cmd -like "*$dir\kayzen-flux.exe*")
Start-Process "$dir\kayzen-flux.exe"; Start-Sleep 20
Test-That 'la 2.0 démarre et trouve son moteur' ([bool](Get-Content "$d\logs\flux.log" -EA SilentlyContinue | Select-String 'Démarrage 2\..*moteur ready'))
Get-Content "$d\logs\flux.log" -EA SilentlyContinue | Select-Object -Last 5
Test-That 'la 2.0 tourne toujours' ([bool](Get-Process kayzen-flux -EA SilentlyContinue))
Get-Process kayzen-flux -EA SilentlyContinue | Stop-Process -Force; Start-Sleep 3
$b = Get-Content "$d\library.json" -Raw -Encoding utf8 | ConvertFrom-Json; $r = Get-Content "$d\settings.json" -Raw -Encoding utf8 | ConvertFrom-Json; $a = Get-Content "$d\subscriptions.json" -Raw -Encoding utf8 | ConvertFrom-Json
Test-That 'bibliothèque, réglages et abonnements relus par la 2.0' ($b[0].title -eq 'Été 🎵 fictif' -and $b[0].favorite -and $r.defaultPreset -eq 'flac' -and $r.downloadDir -eq 'C:\Médias été' -and @($a).Count -eq 1)
Test-That 'sauvegarde des données de la 1.0' (Test-Path "$d\backup-v1\library.json")
$u = $e[0].QuietUninstallString; "Désinstallation : $u"
cmd /c $u; Start-Sleep 12
Test-That 'désinstallation propre' ((Get-Entries).Count -eq 0 -and -not (Test-Path "$dir\kayzen-flux.exe"))
Test-That 'données conservées après désinstallation' (Test-Path "$d\library.json")
"Échecs : $script:ko"; exit $script:ko
