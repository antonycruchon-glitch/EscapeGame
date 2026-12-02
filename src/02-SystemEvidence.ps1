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

    throw 'Lot 2 : Initialize-SystemEvidence est à implémenter.'
}
