# Lot 5 - Vérification des réponses et aides
# Responsable : Anthony
# C'est ce lot qui crée et modifie l'état de la partie ; les lots 6 et 7 le lisent seulement.

function New-GameState {
    <#
    .SYNOPSIS
        Crée l'état d'une nouvelle partie.
    .PARAMETER Mission
        La mission chargée par Import-Mission.
    .PARAMETER DureeMaxMinutes
        Limite de temps de la partie, 45 par défaut.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Mission,
        [int]$DureeMaxMinutes = 45
    )

    [pscustomobject]@{
        Mission         = $Mission
        IndiceCourant   = 0
        IndicesValides  = 0
        Aides           = 0
        AidesIndice     = 0
        Erreurs         = 0
        Debut           = Get-Date
        DureeMaxMinutes = $DureeMaxMinutes
        Abandon         = $false
    }
}

function Set-ClueOrder {
    <#
    .SYNOPSIS
        Mélange les indices d'une mission si elle le demande.
    .DESCRIPTION
        Si la mission contient "ordreAleatoire": true, les indices sont remis dans un ordre aléatoire
        (nouveau tirage à chaque partie). Sinon l'ordre du fichier JSON est conservé. Les énoncés d'une
        mission mélangée doivent donc être indépendants les uns des autres.
    .PARAMETER Mission
        La mission chargée par Import-Mission ; modifiée sur place.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Mission
    )

    $champs = @($Mission.PSObject.Properties.Name)
    if (($champs -contains 'ordreAleatoire') -and ($Mission.ordreAleatoire -eq $true)) {
        $Mission.indices = @($Mission.indices | Sort-Object { Get-Random })
    }
}

function Get-CurrentClue {
    <#
    .SYNOPSIS
        Retourne l'indice en cours, ou $null si tous les indices sont validés.
    .PARAMETER Etat
        L'état de la partie.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Etat
    )

    $indices = @($Etat.Mission.indices)
    if ($Etat.IndiceCourant -ge $indices.Count) {
        return $null
    }
    $indices[$Etat.IndiceCourant]
}

function Test-Answer {
    <#
    .SYNOPSIS
        Compare la réponse du joueur à l'indice en cours et met l'état à jour.
    .DESCRIPTION
        Comparaison sans tenir compte de la casse, des espaces en début et en fin, ni des espaces
        multiples ; "reponse" peut être un texte ou une liste de textes acceptés.
        Bonne réponse : IndicesValides + 1, IndiceCourant + 1, AidesIndice remis à 0, retourne $true.
        Mauvaise réponse : Erreurs + 1, retourne $false.
        Réponse vide ou $null : retourne $false sans pénalité. Ne doit jamais planter.
    .PARAMETER Etat
        L'état de la partie.
    .PARAMETER Reponse
        Le texte saisi par le joueur.
    .OUTPUTS
        [bool]
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Etat,
        [AllowNull()][AllowEmptyString()][string]$Reponse
    )

    $indice = Get-CurrentClue -Etat $Etat
    if (-not $indice) {
        return $false
    }

    # Minuscules, sans espaces autour, espaces multiples réduits à un seul.
    $normaliser = { param($texte) ((([string]$texte).Trim()) -replace '\s+', ' ').ToLowerInvariant() }

    $saisie = & $normaliser $Reponse
    if ($saisie -eq '') {
        return $false
    }

    foreach ($attendue in @($indice.reponse)) {
        if ($saisie -eq (& $normaliser $attendue)) {
            $Etat.IndicesValides = $Etat.IndicesValides + 1
            $Etat.IndiceCourant = $Etat.IndiceCourant + 1
            $Etat.AidesIndice = 0
            return $true
        }
    }

    $Etat.Erreurs = $Etat.Erreurs + 1
    $false
}

function Get-Hint {
    <#
    .SYNOPSIS
        Sert l'aide suivante de l'indice en cours.
    .DESCRIPTION
        Retourne le texte de l'aide numéro AidesIndice et ajoute 1 à Aides et à AidesIndice.
        S'il n'y a plus d'aide, retourne $null sans pénalité.
    .PARAMETER Etat
        L'état de la partie.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Etat
    )

    $indice = Get-CurrentClue -Etat $Etat
    if (-not $indice) {
        return $null
    }

    $aides = @($indice.aides)
    if ($Etat.AidesIndice -ge $aides.Count) {
        return $null
    }

    $texte = [string]$aides[$Etat.AidesIndice]
    $Etat.Aides = $Etat.Aides + 1
    $Etat.AidesIndice = $Etat.AidesIndice + 1
    $texte
}
