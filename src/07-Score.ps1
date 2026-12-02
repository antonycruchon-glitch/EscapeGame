# Lot 7 - Score et fin de partie
# Responsable : Anthony
# Ce lot lit l'état de la partie, il ne le modifie pas.
#   Score   = 100 - 10 x Aides - 5 x Erreurs - pénalité de temps, jamais sous 0
#   Pénalité = minutes entières écoulées au-delà de 10, ou 0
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

    throw 'Lot 7 : Get-RemainingTime est à implémenter.'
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

    throw 'Lot 7 : Get-Score est à implémenter.'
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

    throw 'Lot 7 : Get-Verdict est à implémenter.'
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

    throw 'Lot 7 : Show-EndScreen est à implémenter.'
}
