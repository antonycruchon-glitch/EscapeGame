# Lot 3 - Preuves traces (journal d'événements et fichier caché)
# Responsable : Steven
# Windows PowerShell 5.1 en administrateur : New-EventLog et Write-EventLog n'existent pas dans PowerShell 7.
# Chaque preuve posée est inscrite au registre avec Register-Evidence (lot 4).

function Initialize-TraceEvidence {
    <#
    .SYNOPSIS
        Pose les preuves de type evenement et fichier_cache de la mission.
    .DESCRIPTION
        Pour chaque preuve "evenement" : créer la source dans le journal Application si elle n'existe
        pas (New-EventLog), écrire l'événement (Write-EventLog), inscrire la source au registre
        (Kind = source_evenement).
        Pour chaque preuve "fichier_cache" : créer {Dossier}\profils\<dossier>\<nom> avec le contenu
        voulu, lui donner l'attribut Hidden, inscrire le chemin du dossier de profil au registre
        (Kind = chemin).
        Un type de preuve inconnu : Write-Warning et on continue.
    .PARAMETER Mission
        La mission chargée par Import-Mission.
    .PARAMETER Dossier
        Dossier de travail du jeu.
    .OUTPUTS
        [bool] $true si toutes les preuves de ces types sont en place.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Mission,
        [Parameter(Mandatory)][string]$Dossier
    )

    throw 'Lot 3 : Initialize-TraceEvidence est à implémenter.'
}
