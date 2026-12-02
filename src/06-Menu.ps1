# Lot 6 - Menu et affichage
# Responsable : Steven
# Ce lot affiche et lit la saisie ; il ne modifie jamais l'état de la partie.

function Select-Mission {
    <#
    .SYNOPSIS
        Propose le choix de la mission et retourne l'Id choisi.
    .DESCRIPTION
        Affiche la liste (numéro, titre), lit le choix, redemande en cas de saisie invalide.
        Retourne $null si le joueur choisit de quitter.
    .PARAMETER Missions
        La liste retournée par Get-MissionList (lot 1).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][object[]]$Missions
    )

    throw 'Lot 6 : Select-Mission est à implémenter.'
}

function Show-Story {
    <#
    .SYNOPSIS
        Affiche l'histoire de la mission.
    .PARAMETER Mission
        La mission chargée par Import-Mission.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Mission
    )

    throw 'Lot 6 : Show-Story est à implémenter.'
}

function Show-Menu {
    <#
    .SYNOPSIS
        Affiche l'énoncé de l'indice courant, le temps restant et le menu, puis lit le choix.
    .DESCRIPTION
        Utilise Get-CurrentClue (lot 5) et Get-RemainingTime (lot 7).
        Retourne 'R' (répondre), 'A' (aide) ou 'Q' (quitter) ; redemande en cas de saisie invalide.
    .PARAMETER Etat
        L'état de la partie.
    .OUTPUTS
        [string]
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Etat
    )

    throw 'Lot 6 : Show-Menu est à implémenter.'
}

function Read-PlayerAnswer {
    <#
    .SYNOPSIS
        Demande la réponse au joueur et retourne le texte saisi.
    #>
    [CmdletBinding()]
    param()

    throw 'Lot 6 : Read-PlayerAnswer est à implémenter.'
}

function Show-Message {
    <#
    .SYNOPSIS
        Affiche un message en couleur selon son type.
    .PARAMETER Texte
        Le message.
    .PARAMETER Type
        Info, Succes ou Erreur.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Texte,
        [ValidateSet('Info', 'Succes', 'Erreur')][string]$Type = 'Info'
    )

    throw 'Lot 6 : Show-Message est à implémenter.'
}
