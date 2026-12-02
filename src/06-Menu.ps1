# Lot 6 - Menu et affichage
# Responsable : Steven
# Ce lot affiche et lit la saisie ; il ne modifie jamais l'état de la partie.

function Select-Mission {
    <#
    .SYNOPSIS
        Propose le choix de la mission et retourne l'Id choisi.
    .DESCRIPTION
        Affiche la liste (numéro, titre), lit le choix, redemande en cas de saisie invalide.
        Retourne $null si le joueur choisit de quitter, et '*scores*' s'il demande à voir le classement
        (ce texte ne peut pas être un Id de mission, les Id n'ont ni * ni espace).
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
        Write-Host '  S. Voir le classement'
        Write-Host '  Q. Quitter'

        $saisie = ([string](Read-Host 'Votre choix')).Trim()
        if ($saisie -eq 'Q') {
            return $null
        }
        if ($saisie -eq 'S') {
            return '*scores*'
        }

        $numero = 0
        if ([int]::TryParse($saisie, [ref]$numero) -and ($numero -ge 1) -and ($numero -le $Missions.Count)) {
            return [string]$Missions[$numero - 1].Id
        }

        Show-Message -Texte "Choix invalide : tapez un numéro de 1 à $($Missions.Count), S pour le classement ou Q pour quitter." -Type Erreur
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
        Affiche le numéro de salle (une salle = un indice du fichier JSON), l'énoncé, le temps restant, puis lit la saisie du joueur.
    .DESCRIPTION
        Utilise Get-CurrentClue (lot 5) et Get-RemainingTime (lot 7).
        Le joueur tape directement sa réponse. Deux mots sont réservés : A (aide) et Q (quitter),
        en majuscules ou minuscules. Une saisie vide est redemandée sans pénalité.
        Retourne un objet { Action ; Reponse } où Action vaut 'Repondre', 'Aide' ou 'Quitter'
        (Reponse contient le texte saisi quand Action vaut 'Repondre').
    .PARAMETER Etat
        L'état de la partie.
    .OUTPUTS
        [pscustomobject]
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
        $saisie = (Read-PlayerAnswer -Invite 'Votre réponse (A = aide, Q = quitter)').Trim()
        if ($saisie -eq '') {
            Show-Message -Texte 'Tapez votre réponse, ou A pour une aide, ou Q pour quitter.' -Type Erreur
        }
        elseif ($saisie -ieq 'A') {
            return [pscustomobject]@{ Action = 'Aide'; Reponse = '' }
        }
        elseif ($saisie -ieq 'Q') {
            return [pscustomobject]@{ Action = 'Quitter'; Reponse = '' }
        }
        else {
            return [pscustomobject]@{ Action = 'Repondre'; Reponse = $saisie }
        }
    }
}

function Read-PlayerAnswer {
    <#
    .SYNOPSIS
        Demande une saisie au joueur et retourne le texte saisi.
    .PARAMETER Invite
        Le texte affiché devant la saisie.
    #>
    [CmdletBinding()]
    param(
        [string]$Invite = 'Votre réponse'
    )

    $saisie = Read-Host $Invite
    if ($null -eq $saisie) {
        return ''
    }
    [string]$saisie
}

function ConvertTo-PlayerName {
    <#
    .SYNOPSIS
        Nettoie un nom de joueur : lettres, chiffres, espaces et _ . - uniquement, 20 caractères au maximum.
    .PARAMETER Nom
        Le texte saisi.
    #>
    [CmdletBinding()]
    param(
        [AllowNull()][AllowEmptyString()][string]$Nom
    )

    $propre = ([regex]::Replace([string]$Nom, '[^\p{L}\p{N} _.-]', '')).Trim()
    if ($propre.Length -gt 20) {
        $propre = $propre.Substring(0, 20).Trim()
    }
    $propre
}

function Read-PlayerName {
    <#
    .SYNOPSIS
        Demande le nom du joueur (pour le classement) et le retourne nettoyé.
    .DESCRIPTION
        Entrée seule = nom de la session Windows. Seuls les lettres, chiffres, espaces et _ . - sont gardés,
        20 caractères au maximum.
    #>
    [CmdletBinding()]
    param()

    $defaut = ConvertTo-PlayerName -Nom $env:USERNAME
    if (-not $defaut) { $defaut = 'Joueur' }
    $nom = ConvertTo-PlayerName -Nom (Read-Host "Votre nom de joueur (Entrée = $defaut)")
    if (-not $nom) { $nom = $defaut }
    $nom
}

function Wait-ReturnToMenu {
    <#
    .SYNOPSIS
        Attend que le joueur appuie sur Entrée avant de revenir au menu des missions.
    #>
    [CmdletBinding()]
    param()

    Write-Host ''
    [void](Read-Host 'Appuyez sur Entrée pour revenir au menu des missions')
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
