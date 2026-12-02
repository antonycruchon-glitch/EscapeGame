# Script jetable : valide la technique du lot 2 (Steven) avant de l'intégrer.
# À lancer sur la VM de test, Windows PowerShell 5.1, en administrateur :
#   .\Test-Lot2-Technique.ps1
# Ce qu'il vérifie :
#   1. une copie de powershell.exe renommée sys_helper.exe se lance cachée ;
#   2. elle ouvre une connexion simulée en boucle locale (127.66.6.6:4444, rien ne sort de la machine) ;
#   3. Get-Process montre le nom sys_helper et Get-NetTCPConnection montre le même PID ;
#   4. tout est nettoyé à la fin (processus arrêté, fichiers supprimés).
# Le processus se termine de lui-même après 5 minutes si le script est interrompu.

$ErrorActionPreference = 'Stop'
$adresse = '127.66.6.6'
$port = 4444
$dossier = Join-Path $env:ProgramData 'EscapeGame\test-lot2'
$exe = Join-Path $dossier 'sys_helper.exe'
$worker = Join-Path $dossier 'worker.ps1'
$processus = $null

function Show-Resultat {
    param([string]$Texte, [bool]$Ok)
    if ($Ok) { Write-Host "[OK] $Texte" -ForegroundColor Green } else { Write-Host "[KO] $Texte" -ForegroundColor Red }
}

try {
    New-Item -ItemType Directory -Path $dossier -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') -Destination $exe -Force

    # Le worker ouvre l'écoute et la connexion dans le MÊME processus : les deux extrémités appartiennent à sys_helper.
    @"
`$ecoute = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Parse('$adresse'), $port)
`$ecoute.Start()
`$client = New-Object System.Net.Sockets.TcpClient
`$client.Connect('$adresse', $port)
`$serveur = `$ecoute.AcceptTcpClient()
Start-Sleep -Seconds 300
"@ | Set-Content -LiteralPath $worker -Encoding UTF8

    $processus = Start-Process -FilePath $exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$worker`"" -WindowStyle Hidden -PassThru
    Write-Host "Lancé : PID $($processus.Id)"

    # On attend que la connexion apparaisse (10 s au maximum).
    $connexion = $null
    for ($i = 0; $i -lt 20 -and -not $connexion; $i++) {
        Start-Sleep -Milliseconds 500
        $connexion = Get-NetTCPConnection -RemoteAddress $adresse -RemotePort $port -State Established -ErrorAction SilentlyContinue |
            Where-Object { $_.OwningProcess -eq $processus.Id } | Select-Object -First 1
    }

    $vu = Get-Process -Name 'sys_helper' -ErrorAction SilentlyContinue
    Show-Resultat "Get-Process voit un processus nommé sys_helper" ([bool]$vu)
    Show-Resultat "Son chemin est $exe" ($vu -and $vu.Path -eq $exe)
    Show-Resultat "Une connexion établie vers ${adresse}:$port existe" ([bool]$connexion)
    Show-Resultat "Son OwningProcess ($($connexion.OwningProcess)) est le PID de sys_helper ($($processus.Id))" ($connexion -and $connexion.OwningProcess -eq $processus.Id)

    Write-Host "`nCe que verra le joueur :" -ForegroundColor Cyan
    Get-NetTCPConnection -OwningProcess $processus.Id -ErrorAction SilentlyContinue |
        Select-Object LocalAddress, LocalPort, RemoteAddress, RemotePort, State, OwningProcess | Format-Table -AutoSize
}
finally {
    if ($processus) { Stop-Process -Id $processus.Id -Force -ErrorAction SilentlyContinue; $null = $processus.WaitForExit(3000) }
    Remove-Item -LiteralPath $dossier -Recurse -Force -ErrorAction SilentlyContinue
    Show-Resultat 'Nettoyage : plus de processus sys_helper ni de fichiers' (-not (Get-Process -Name 'sys_helper' -ErrorAction SilentlyContinue) -and -not (Test-Path -LiteralPath $dossier))
}
