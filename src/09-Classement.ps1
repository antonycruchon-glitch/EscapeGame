# Lot 9 - Classement (meilleurs scores)
# Responsable : Steven
# Les scores sont enregistrés dans un fichier JSON (scores.json à côté du script par défaut), hors du dossier
# de travail du jeu : le nettoyage de fin de partie ne le touche jamais.
#   Classement perso    = meilleurs scores d'un même nom de joueur
#   Classement collectif = meilleurs scores de tous les noms qui utilisent le même fichier
# Seules les parties 'Resolu' d'une mission classée (classement différent de false) sont enregistrées.

function Get-ScoreBoard {
    <#
    .SYNOPSIS
        Lit le fichier des scores et retourne un objet par score : Joueur, Mission, Score, Date.
    .DESCRIPTION
        Fichier absent ou vide : rien n'est retourné. Entrée incomplète : ignorée.
        JSON illisible : lève une erreur claire.
    .PARAMETER Fichier
        Chemin du fichier des scores.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Fichier
    )

    if (-not (Test-Path -LiteralPath $Fichier -PathType Leaf)) {
        return
    }
    $texte = Get-Content -LiteralPath $Fichier -Raw -Encoding UTF8
    if ([string]::IsNullOrWhiteSpace($texte)) {
        return
    }

    try {
        $brut = $texte | ConvertFrom-Json -ErrorAction Stop
    }
    catch {
        throw "Get-ScoreBoard : $(Split-Path -Path $Fichier -Leaf) est illisible (JSON invalide)."
    }

    foreach ($entree in @($brut)) {
        if ($null -eq $entree) { continue }
        $champs = @($entree.PSObject.Properties.Name)
        $complet = $true
        foreach ($champ in 'joueur', 'mission', 'score', 'date') {
            if ($champs -notcontains $champ) { $complet = $false }
        }
        if (-not $complet) { continue }

        $score = 0
        if (-not [int]::TryParse([string]$entree.score, [ref]$score)) { continue }

        [pscustomobject]@{
            Joueur  = [string]$entree.joueur
            Mission = [string]$entree.mission
            Score   = $score
            Date    = [string]$entree.date
        }
    }
}

function Add-Score {
    <#
    .SYNOPSIS
        Ajoute un score au fichier et dit s'il bat le record perso et/ou le record collectif de la mission.
    .DESCRIPTION
        Un record est battu quand le score est strictement supérieur au meilleur score précédent, ou quand il
        n'y en a pas encore. Le fichier est réécrit en entier via un fichier temporaire.
        Si le fichier existant est illisible, il est conservé sous le nom <fichier>.corrompu-<date> et un
        nouveau fichier est créé.
        Retourne { Perso ; Collectif ; AncienPerso ; AncienCollectif ; AncienDetenteur }.
    .PARAMETER Fichier
        Chemin du fichier des scores.
    .PARAMETER Joueur
        Nom du joueur.
    .PARAMETER Mission
        Id de la mission.
    .PARAMETER Score
        Score de 0 à 100.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Fichier,
        [Parameter(Mandatory)][string]$Joueur,
        [Parameter(Mandatory)][string]$Mission,
        [Parameter(Mandatory)][int]$Score
    )

    $anciens = @()
    try {
        $anciens = @(Get-ScoreBoard -Fichier $Fichier)
    }
    catch {
        $copie = $Fichier + '.corrompu-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
        Move-Item -LiteralPath $Fichier -Destination $copie -Force
        Write-Warning "Add-Score : fichier des scores illisible, conservé sous $copie ; un nouveau fichier est créé."
        $anciens = @()
    }

    $memeMission = @($anciens | Where-Object { $_.Mission -eq $Mission })
    $meilleurCollectif = $memeMission | Sort-Object Score -Descending | Select-Object -First 1
    $meilleurPerso = $memeMission | Where-Object { $_.Joueur -ieq $Joueur } | Sort-Object Score -Descending | Select-Object -First 1

    $resultat = [pscustomobject]@{
        Perso           = ($null -eq $meilleurPerso) -or ($Score -gt $meilleurPerso.Score)
        Collectif       = ($null -eq $meilleurCollectif) -or ($Score -gt $meilleurCollectif.Score)
        AncienPerso     = if ($meilleurPerso) { $meilleurPerso.Score } else { $null }
        AncienCollectif = if ($meilleurCollectif) { $meilleurCollectif.Score } else { $null }
        AncienDetenteur = if ($meilleurCollectif) { $meilleurCollectif.Joueur } else { $null }
    }

    $tout = @()
    foreach ($s in $anciens) {
        $tout += [pscustomobject]@{ joueur = $s.Joueur; mission = $s.Mission; score = $s.Score; date = $s.Date }
    }
    $tout += [pscustomobject]@{ joueur = $Joueur; mission = $Mission; score = $Score; date = (Get-Date -Format 'yyyy-MM-dd HH:mm') }

    $dossierFichier = Split-Path -Path $Fichier -Parent
    if ($dossierFichier -and -not (Test-Path -LiteralPath $dossierFichier -PathType Container)) {
        New-Item -ItemType Directory -Path $dossierFichier -Force -ErrorAction Stop | Out-Null
    }
    $temporaire = $Fichier + '.tmp'
    Set-Content -LiteralPath $temporaire -Value (ConvertTo-Json -InputObject @($tout) -Depth 3) -Encoding UTF8 -ErrorAction Stop
    Move-Item -LiteralPath $temporaire -Destination $Fichier -Force -ErrorAction Stop

    $resultat
}

function Show-RecordAnimation {
    <#
    .SYNOPSIS
        Petite animation de félicitations quand un record est battu (environ 1,5 seconde).
    .PARAMETER Type
        Collectif (record de tous les joueurs) ou Perso (record personnel).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateSet('Perso', 'Collectif')][string]$Type
    )

    $texte = if ($Type -eq 'Collectif') { 'NOUVEAU RECORD COLLECTIF !' } else { 'NOUVEAU RECORD PERSONNEL !' }
    $couleurs = 'Yellow', 'Magenta', 'Cyan', 'Green'
    $motifs = '*  .  *  .  *  .  *', '.  *  .  *  .  *  .'

    Write-Host ''
    for ($i = 0; $i -lt 12; $i++) {
        $motif = $motifs[$i % 2]
        Write-Host ("`r  {0}  {1}  {0}" -f $motif, $texte) -ForegroundColor $couleurs[$i % $couleurs.Count] -NoNewline
        Start-Sleep -Milliseconds 120
    }
    Write-Host ''
}

function Save-GameScore {
    <#
    .SYNOPSIS
        Enregistre le score d'une partie réussie et annonce les records battus. Ne lève jamais d'erreur.
    .DESCRIPTION
        N'enregistre rien si la partie n'est pas 'Resolu' ou si la mission a "classement": false (tutoriel).
    .PARAMETER Etat
        L'état de la partie terminée.
    .PARAMETER Joueur
        Nom du joueur.
    .PARAMETER Fichier
        Chemin du fichier des scores.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Etat,
        [Parameter(Mandatory)][string]$Joueur,
        [Parameter(Mandatory)][string]$Fichier
    )

    try {
        if ((Get-Verdict -Etat $Etat) -ne 'Resolu') {
            return
        }
        $champs = @($Etat.Mission.PSObject.Properties.Name)
        if (($champs -contains 'classement') -and ($Etat.Mission.classement -eq $false)) {
            Show-Message -Texte 'Mission d''entraînement : le score n''est pas enregistré dans le classement.' -Type Info
            return
        }

        $score = Get-Score -Etat $Etat
        $resultat = Add-Score -Fichier $Fichier -Joueur $Joueur -Mission ([string]$Etat.Mission.id) -Score $score
        Show-Message -Texte "Score enregistré pour $Joueur : $score/100." -Type Info

        if ($resultat.Collectif -or $resultat.Perso) {
            Invoke-GameSound -Type Record
        }
        if ($resultat.Collectif) {
            Show-RecordAnimation -Type Collectif
            if ($null -ne $resultat.AncienCollectif) {
                Show-Message -Texte "Vous battez le record de $($resultat.AncienDetenteur) ($($resultat.AncienCollectif))." -Type Succes
            }
            else {
                Show-Message -Texte 'Premier score de cette mission : vous ouvrez le classement !' -Type Succes
            }
        }
        elseif ($resultat.Perso) {
            Show-RecordAnimation -Type Perso
            if ($null -ne $resultat.AncienPerso) {
                Show-Message -Texte "Votre ancien record était de $($resultat.AncienPerso)." -Type Succes
            }
            else {
                Show-Message -Texte 'Premier score de votre part sur cette mission.' -Type Succes
            }
        }
        else {
            Show-Message -Texte "Record collectif à battre : $($resultat.AncienCollectif) (par $($resultat.AncienDetenteur))." -Type Info
        }
    }
    catch {
        Show-Message -Texte ('Score non enregistré : ' + $_.Exception.Message) -Type Erreur
    }
}

function Show-ScoreBoard {
    <#
    .SYNOPSIS
        Affiche, pour chaque mission, les meilleurs scores de tous les joueurs et le meilleur score du joueur courant.
    .PARAMETER Fichier
        Chemin du fichier des scores.
    .PARAMETER Missions
        La liste retournée par Get-MissionList (pour afficher les titres) ; facultatif.
    .PARAMETER Joueur
        Nom du joueur courant (ses lignes sont marquées) ; facultatif.
    .PARAMETER Top
        Nombre de lignes affichées par mission (5 par défaut).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Fichier,
        [object[]]$Missions = @(),
        [string]$Joueur = '',
        [int]$Top = 5
    )

    try {
        $scores = @(Get-ScoreBoard -Fichier $Fichier)
    }
    catch {
        Show-Message -Texte $_.Exception.Message -Type Erreur
        return
    }

    Write-Host ''
    Write-Host '=== CLASSEMENT ===' -ForegroundColor Cyan
    if ($scores.Count -eq 0) {
        Write-Host 'Aucun score pour le moment : résolvez une mission pour ouvrir le classement.'
        return
    }

    $ids = @($scores | ForEach-Object { $_.Mission } | Select-Object -Unique)
    foreach ($id in $ids) {
        $mission = @($Missions | Where-Object { $_.Id -eq $id }) | Select-Object -First 1
        $titre = if ($mission) { $mission.Titre } else { $id }

        Write-Host ''
        Write-Host $titre -ForegroundColor Cyan
        Write-Host '  Meilleurs scores (collectif)'
        $deLaMission = @($scores | Where-Object { $_.Mission -eq $id } | Sort-Object @{ Expression = 'Score'; Descending = $true }, Date)
        $rang = 0
        foreach ($s in ($deLaMission | Select-Object -First $Top)) {
            $rang++
            $marque = if ($Joueur -and ($s.Joueur -ieq $Joueur)) { '   <- vous' } else { '' }
            Write-Host ('  {0}. {1,-20} {2,3}   {3}{4}' -f $rang, $s.Joueur, $s.Score, $s.Date, $marque)
        }

        if ($Joueur) {
            $perso = $deLaMission | Where-Object { $_.Joueur -ieq $Joueur } | Select-Object -First 1
            if ($perso) {
                Write-Host ('  Votre meilleur score ({0}) : {1}' -f $Joueur, $perso.Score) -ForegroundColor Green
            }
            else {
                Write-Host '  Vous n''avez pas encore de score sur cette mission.'
            }
        }
    }
}
