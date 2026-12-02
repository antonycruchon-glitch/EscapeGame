# Lot 1 - Missions et données
# Responsable : Anthony
# Contrat : voir la fiche de contrat (format d'une mission, fonctions du lot).
# Rappel : lire les JSON avec Get-Content -Raw -Encoding UTF8, sinon les accents sont abîmés
# sous Windows PowerShell 5.1.

function Get-MissionList {
    <#
    .SYNOPSIS
        Liste les missions disponibles dans le dossier des missions.
    .DESCRIPTION
        Parcourt les fichiers *.json du dossier, sauf ceux dont le nom commence par "_" (le modèle).
        Retourne un objet par mission avec les propriétés Id, Titre et Fichier.
        Un fichier JSON illisible est signalé par Write-Warning puis ignoré.
    .PARAMETER Chemin
        Dossier des missions.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Chemin
    )

    if (-not (Test-Path -LiteralPath $Chemin -PathType Container)) {
        throw "Get-MissionList : le dossier des missions est introuvable : $Chemin"
    }

    $fichiers = Get-ChildItem -LiteralPath $Chemin -Filter '*.json' -File |
        Where-Object { $_.Name -notlike '_*' } |
        Sort-Object Name

    foreach ($fichier in $fichiers) {
        try {
            $mission = Get-Content -LiteralPath $fichier.FullName -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
        }
        catch {
            Write-Warning "Get-MissionList : $($fichier.Name) est illisible, mission ignorée."
            continue
        }

        if ($null -eq $mission) {
            Write-Warning "Get-MissionList : $($fichier.Name) est vide, mission ignorée."
            continue
        }

        $champs = @($mission.PSObject.Properties.Name)
        if (($champs -notcontains 'id') -or ($champs -notcontains 'titre')) {
            Write-Warning "Get-MissionList : $($fichier.Name) n'a pas de champ id ou titre, mission ignorée."
            continue
        }

        [pscustomobject]@{
            Id      = [string]$mission.id
            Titre   = [string]$mission.titre
            Fichier = $fichier.FullName
        }
    }
}

function Import-Mission {
    <#
    .SYNOPSIS
        Charge une mission complète.
    .DESCRIPTION
        Lit le fichier JSON de la mission, vérifie les champs obligatoires (id, titre, histoire,
        denouement, preuves, indices ; pour chaque indice : enonce, reponse, aides), remplace
        {dossier} par le dossier de travail dans tous les textes, puis retourne l'objet mission.
        Si un champ manque, lève une erreur qui nomme le champ et le fichier.
    .PARAMETER Chemin
        Dossier des missions.
    .PARAMETER Id
        Identifiant de la mission (nom du fichier sans .json).
    .PARAMETER Dossier
        Dossier de travail du jeu, qui remplace {dossier}.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Chemin,
        [Parameter(Mandatory)][string]$Id,
        [Parameter(Mandatory)][string]$Dossier
    )

    if ($Id.IndexOfAny([char[]]@('\', '/', ':')) -ge 0) {
        throw "Import-Mission : l'identifiant '$Id' est invalide (les caractères \ / : sont interdits)."
    }

    $fichier = Join-Path $Chemin "$Id.json"
    $nomFichier = "$Id.json"
    if (-not (Test-Path -LiteralPath $fichier -PathType Leaf)) {
        throw "Import-Mission : la mission '$Id' est introuvable ($fichier)."
    }

    # {dossier} est remplacé AVANT la lecture du JSON : les \ du chemin doivent être doublés
    # pour que le JSON reste valide.
    $texte = Get-Content -LiteralPath $fichier -Raw -Encoding UTF8
    $texte = $texte.Replace('{dossier}', $Dossier.Replace('\', '\\'))

    try {
        $mission = $texte | ConvertFrom-Json -ErrorAction Stop
    }
    catch {
        throw "Import-Mission : $nomFichier est illisible (JSON invalide) : $($_.Exception.Message)"
    }

    if ($null -eq $mission) {
        throw "Import-Mission : $nomFichier est vide."
    }

    $champs = @($mission.PSObject.Properties.Name)
    foreach ($champ in 'id', 'titre', 'histoire', 'denouement', 'preuves', 'indices') {
        if ($champs -notcontains $champ) {
            throw "Import-Mission : le champ '$champ' manque dans $nomFichier."
        }
    }

    if ([string]$mission.id -ne $Id) {
        throw "Import-Mission : l'id '$($mission.id)' ne correspond pas au nom du fichier $nomFichier."
    }

    $numero = 0
    foreach ($indice in $mission.indices) {
        $numero++
        $champsIndice = @($indice.PSObject.Properties.Name)
        foreach ($champ in 'enonce', 'reponse', 'aides') {
            if ($champsIndice -notcontains $champ) {
                throw "Import-Mission : le champ '$champ' manque dans l'indice $numero de $nomFichier."
            }
        }
    }
    if ($numero -eq 0) {
        throw "Import-Mission : $nomFichier ne contient aucun indice."
    }

    $mission
}
