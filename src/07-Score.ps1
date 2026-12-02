# Lot 7 - Score et fin de partie
# Responsable : Anthony
# Ce lot lit l'état de la partie, il ne le modifie pas.
#   Score   = 100 - 10 x Aides - 5 x Erreurs - pénalité de temps, jamais sous 0
#   Pénalité = minutes entières écoulées au-delà de 20, ou 0
#   Verdict = 'Resolu' si IndicesValides = nombre d'indices ET temps écoulé <= DureeMaxMinutes,
#             sinon 'Echec' (abandon compris)

function Get-RemainingTime {
    <#
    .SYNOPSIS
        Retourne le temps restant (un TimeSpan), jamais négatif.
    .PARAMETER Etat
        L'état de la partie.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Etat
    )

    $ecoule = (Get-Date) - $Etat.Debut
    $restant = [timespan]::FromMinutes($Etat.DureeMaxMinutes) - $ecoule
    if ($restant -lt [timespan]::Zero) {
        return [timespan]::Zero
    }
    $restant
}

function Get-Score {
    <#
    .SYNOPSIS
        Calcule le score de la partie, un entier de 0 à 100.
    .PARAMETER Etat
        L'état de la partie.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Etat
    )

    $minutes = [int][math]::Floor(((Get-Date) - $Etat.Debut).TotalMinutes)
    $penaliteTemps = [math]::Max(0, $minutes - 20)
    $score = 100 - (10 * $Etat.Aides) - (5 * $Etat.Erreurs) - $penaliteTemps
    [int][math]::Max(0, [math]::Min(100, $score))
}

function Get-Verdict {
    <#
    .SYNOPSIS
        Retourne 'Resolu' ou 'Echec'.
    .PARAMETER Etat
        L'état de la partie.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Etat
    )

    $total = @($Etat.Mission.indices).Count
    $ecoule = (Get-Date) - $Etat.Debut
    $dansLeTemps = $ecoule -le [timespan]::FromMinutes($Etat.DureeMaxMinutes)

    if ((-not $Etat.Abandon) -and ($Etat.IndicesValides -ge $total) -and $dansLeTemps) {
        return 'Resolu'
    }
    'Echec'
}

function Get-Rank {
    <#
    .SYNOPSIS
        Retourne le titre gagné selon le score et le verdict.
    .PARAMETER Score
        Score de 0 à 100.
    .PARAMETER Resolu
        $true si la mission est résolue ; sinon le titre reste « Enquêteur en herbe ».
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][int]$Score,
        [bool]$Resolu = $true
    )

    if (-not $Resolu) { return 'Enquêteur en herbe' }
    if ($Score -ge 100) { return 'Légende du SI' }
    if ($Score -ge 90) { return 'Architecte' }
    if ($Score -ge 75) { return 'Administrateur' }
    if ($Score -ge 50) { return 'Technicien' }
    'Stagiaire'
}

function Get-Badge {
    <#
    .SYNOPSIS
        Retourne la liste des succès débloqués (vide si la mission n'est pas résolue).
    .DESCRIPTION
        Sans aide, Sans faute, Éclair (résolue en moins du quart du temps), Score parfait (100/100).
    .PARAMETER Etat
        L'état de la partie.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Etat
    )

    if ((Get-Verdict -Etat $Etat) -ne 'Resolu') {
        return
    }
    if ($Etat.Aides -eq 0) { 'Sans aide' }
    if ($Etat.Erreurs -eq 0) { 'Sans faute' }
    if (((Get-Date) - $Etat.Debut) -le [timespan]::FromMinutes($Etat.DureeMaxMinutes / 4)) { 'Éclair' }
    if ((Get-Score -Etat $Etat) -ge 100) { 'Score parfait' }
}

function Show-EndScreen {
    <#
    .SYNOPSIS
        Affiche le score, le verdict et le dénouement de la mission.
    .PARAMETER Etat
        L'état de la partie.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Etat
    )

    $verdict = Get-Verdict -Etat $Etat
    $score = Get-Score -Etat $Etat
    $total = @($Etat.Mission.indices).Count
    $ecoule = (Get-Date) - $Etat.Debut
    $couleur = if ($verdict -eq 'Resolu') { 'Green' } else { 'Red' }
    $titre = if ($verdict -eq 'Resolu') { 'MISSION RÉSOLUE' } else { 'MISSION ÉCHOUÉE' }

    Write-Host ''
    Write-Host ('=== {0} ===' -f $titre) -ForegroundColor $couleur
    Write-Host ('Score : {0}/100' -f $score) -ForegroundColor $couleur
    Write-Host ('Titre : {0}' -f (Get-Rank -Score $score -Resolu ($verdict -eq 'Resolu'))) -ForegroundColor $couleur
    $badges = @(Get-Badge -Etat $Etat)
    if ($badges.Count -gt 0) {
        Write-Host ('Succès : {0}' -f ($badges -join ' | ')) -ForegroundColor Yellow
    }
    Write-Host ('Salles résolues : {0}/{1}   Aides : {2}   Erreurs : {3}   Temps : {4} min {5:00} s' -f $Etat.IndicesValides, $total, $Etat.Aides, $Etat.Erreurs, [int][math]::Floor($ecoule.TotalMinutes), $ecoule.Seconds)
    Write-Host ''
    Write-Host $Etat.Mission.denouement
    Write-Host ''
}
