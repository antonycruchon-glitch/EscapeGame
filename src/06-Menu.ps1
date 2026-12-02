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

    while ($true) {
        Write-Host ''
        Write-Host 'Missions disponibles :' -ForegroundColor Cyan
        for ($i = 0; $i -lt $Missions.Count; $i++) {
            Write-Host ('  {0}. {1}' -f ($i + 1), $Missions[$i].Titre)
        }
        Write-Host '  Q. Quitter'

        $saisie = ([string](Read-Host 'Votre choix')).Trim()
        if ($saisie -eq 'Q') {
            return $null
        }

        $numero = 0
        if ([int]::TryParse($saisie, [ref]$numero) -and ($numero -ge 1) -and ($numero -le $Missions.Count)) {
            return [string]$Missions[$numero - 1].Id
        }

        Show-Message -Texte "Choix invalide : tapez un numéro de 1 à $($Missions.Count), ou Q pour quitter." -Type Erreur
    }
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

    Write-Host ''
    Write-Host ('=== {0} ===' -f $Mission.titre) -ForegroundColor Cyan
    Write-Host ''
    Write-Host $Mission.histoire
    Write-Host ''
}

function Show-Menu {
    <#
    .SYNOPSIS
        Affiche le numéro de salle (une salle = un indice du fichier JSON), l'énoncé, le temps restant et le menu, puis lit le choix.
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

    $indice = Get-CurrentClue -Etat $Etat
    $restant = [timespan](Get-RemainingTime -Etat $Etat)
    $total = @($Etat.Mission.indices).Count

    Write-Host ''
    Write-Host ('Salle {0}/{1}' -f ($Etat.IndiceCourant + 1), $total) -ForegroundColor Cyan
    if ($indice) {
        Write-Host $indice.enonce
    }
    Write-Host ('Temps restant : {0} min {1:00} s   |   Aides utilisées : {2}' -f [int][math]::Floor($restant.TotalMinutes), $restant.Seconds, $Etat.Aides)

    while ($true) {
        Write-Host 'R = répondre   A = aide   Q = quitter'
        $saisie = ([string](Read-Host 'Votre choix')).Trim().ToUpperInvariant()
        if ($saisie -in 'R', 'A', 'Q') {
            return $saisie
        }
        Show-Message -Texte 'Choix invalide : tapez R, A ou Q.' -Type Erreur
    }
}

function Read-PlayerAnswer {
    <#
    .SYNOPSIS
        Demande la réponse au joueur et retourne le texte saisi.
    #>
    [CmdletBinding()]
    param()

    $saisie = Read-Host 'Votre réponse'
    if ($null -eq $saisie) {
        return ''
    }
    [string]$saisie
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

    $couleurs = @{ Info = 'Cyan'; Succes = 'Green'; Erreur = 'Red' }
    Write-Host $Texte -ForegroundColor $couleurs[$Type]
}
