# Lot 2 - Preuves système (processus et connexion)
# Responsable : Steven
# Windows PowerShell 5.1 en administrateur, sur une VM de test uniquement.
# Chaque preuve posée est inscrite au registre avec Register-Evidence (lot 4).

function Initialize-SystemEvidence {
    <#
    .SYNOPSIS
        Pose les preuves de type processus et connexion de la mission.
    .DESCRIPTION
        Pour chaque preuve "processus" : copier powershell.exe sous le nom voulu dans le dossier de
        travail, le lancer caché sur un script factice, inscrire son PID et son chemin au registre
        (Kind = processus).
        Pour chaque preuve "connexion" : faire ouvrir par ce même processus un listener et un client
        sur l'adresse et le port de la mission, pour que Get-NetTCPConnection montre un
        OwningProcess égal à son PID. Attendre la connexion (boucle courte, limite de temps).
        Les types du lot 3 (evenement, fichier_cache) sont laissés de côté sans message ; un type
        inconnu de tous les lots : Write-Warning et on continue.
        Le processus et ses fichiers vivent dans <Dossier>\bin (supprimé par le lot 4) ; le processus
        se termine de lui-même au bout de DureeVieSecondes si le nettoyage n'a pas lieu.
        Seules les adresses de boucle locale (127.x.x.x) sont acceptées : rien ne sort de la machine.
    .PARAMETER Mission
        La mission chargée par Import-Mission.
    .PARAMETER Dossier
        Dossier de travail du jeu.
    .PARAMETER DureeVieSecondes
        Durée de vie maximale du processus (facultatif, 3 heures par défaut).
    .OUTPUTS
        [bool] $true si toutes les preuves de ces types sont en place.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Mission,
        [Parameter(Mandatory)][string]$Dossier,
        [int]$DureeVieSecondes = 10800
    )

    $typesLot2 = 'processus', 'connexion'
    $typesLot3 = 'evenement', 'fichier_cache'
    $motifNom = '^[A-Za-z0-9_.-]+$'
    $surPlace = $true

    $preuves = @($Mission.preuves)
    foreach ($preuve in $preuves) {
        if (($typesLot2 + $typesLot3) -notcontains $preuve.type) {
            Write-Warning "Initialize-SystemEvidence : type de preuve inconnu '$($preuve.type)', ignoré."
        }
    }

    $processus = @($preuves | Where-Object { $_.type -eq 'processus' })
    $connexions = @($preuves | Where-Object { $_.type -eq 'connexion' })

    # Une connexion appartient forcément à un processus de la même mission.
    foreach ($connexion in $connexions) {
        if (-not ($processus | Where-Object { $_.nom -eq $connexion.processus })) {
            throw "Initialize-SystemEvidence : la connexion vise le processus '$($connexion.processus)', absent des preuves de la mission."
        }
    }

    if ($processus.Count -eq 0) {
        return $true
    }

    $bin = Join-Path $Dossier 'bin'
    Register-Evidence -Dossier $Dossier -Kind chemin -Data @{ chemin = $bin }
    New-Item -ItemType Directory -Path $bin -Force | Out-Null
    $powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'

    foreach ($p in $processus) {
        $nom = [string]$p.nom
        if ($nom -notmatch $motifNom) {
            throw "Initialize-SystemEvidence : nom de processus invalide '$nom' (lettres, chiffres, _ . - uniquement)."
        }

        $connexion = $connexions | Where-Object { $_.processus -eq $nom } | Select-Object -First 1
        $lignes = New-Object System.Collections.ArrayList
        if ($connexion) {
            $adresse = [System.Net.IPAddress]::Parse([string]$connexion.adresse)
            $port = [int]$connexion.port
            if (-not [System.Net.IPAddress]::IsLoopback($adresse)) {
                throw "Initialize-SystemEvidence : l'adresse $adresse n'est pas une adresse de boucle locale (127.x.x.x)."
            }
            if (($port -lt 1) -or ($port -gt 65535)) {
                throw "Initialize-SystemEvidence : port invalide $port."
            }
            # Écoute et client dans le même processus : les deux extrémités appartiennent à ce processus.
            [void]$lignes.Add("`$ecoute = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Parse('$adresse'), $port)")
            [void]$lignes.Add('$ecoute.Start()')
            [void]$lignes.Add('$client = New-Object System.Net.Sockets.TcpClient')
            [void]$lignes.Add("`$client.Connect('$adresse', $port)")
            [void]$lignes.Add('$serveur = $ecoute.AcceptTcpClient()')
        }
        [void]$lignes.Add("Start-Sleep -Seconds $DureeVieSecondes")

        $exe = Join-Path $bin "$nom.exe"
        $script = Join-Path $bin "$nom.ps1"
        Copy-Item -LiteralPath $powershell -Destination $exe -Force
        Set-Content -LiteralPath $script -Value $lignes -Encoding UTF8

        $lance = Start-Process -FilePath $exe -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$script`"" -WindowStyle Hidden -PassThru
        # On enregistre le chemin tel que Windows le rapporte (un TEMP en nom court 8.3 donnerait un chemin différent) :
        # Remove-Evidence compare ce chemin à celui du processus avant de l'arrêter.
        $cheminReel = (Get-Process -Id $lance.Id -ErrorAction SilentlyContinue).Path
        if (-not $cheminReel) { $cheminReel = $exe }
        Register-Evidence -Dossier $Dossier -Kind processus -Data @{ pid = $lance.Id; chemin = $cheminReel }

        if ($connexion) {
            # On attend la connexion (10 secondes au maximum).
            $vue = $null
            for ($i = 0; ($i -lt 20) -and (-not $vue); $i++) {
                Start-Sleep -Milliseconds 500
                $vue = Get-NetTCPConnection -RemoteAddress ([string]$adresse) -RemotePort $port -State Established -ErrorAction SilentlyContinue |
                    Where-Object { $_.OwningProcess -eq $lance.Id } | Select-Object -First 1
            }
            if (-not $vue) {
                Write-Warning "Initialize-SystemEvidence : la connexion ${adresse}:$port n'est pas apparue pour '$nom'."
                $surPlace = $false
            }
        }
        elseif (-not (Get-Process -Id $lance.Id -ErrorAction SilentlyContinue)) {
            Write-Warning "Initialize-SystemEvidence : le processus '$nom' s'est arrêté trop tôt."
            $surPlace = $false
        }
    }

    $surPlace
}
