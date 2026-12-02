# Lot 8 - Assemblage et documentation
# Responsable : Anthony
# Une seule commande lance le jeu :  .\Start-EscapeGame.ps1
# Windows PowerShell 5.1 en administrateur, sur une VM de test uniquement.

param(
    [string]$Mission,
    [int]$DureeMaxMinutes = 30,
    [string]$Dossier = (Join-Path $env:ProgramData 'EscapeGame'),
    [string]$CheminMissions = (Join-Path $PSScriptRoot 'missions')
)

# Charge les fichiers des lots (un fichier par lot). Une boucle foreach, pas ForEach-Object :
# le point garde ainsi les fonctions dans la portée du script.
foreach ($fichierLot in Get-ChildItem -Path (Join-Path $PSScriptRoot 'src') -Filter '*.ps1' | Sort-Object Name) {
    . $fichierLot.FullName
}

function Start-EscapeGame {
    <#
    .SYNOPSIS
        Lance une partie d'Escape Game sysadmin.
    .DESCRIPTION
        Ordre prévu :
          1. Vérifier les prérequis (administrateur, Windows PowerShell 5.1).
          2. Choisir la mission (-Mission, sinon Get-MissionList puis Select-Mission), l'importer.
          3. try :
               Initialize-SystemEvidence et Initialize-TraceEvidence ;
               boucle : Show-Menu, puis Read-PlayerAnswer + Test-Answer, ou Get-Hint, ou abandon ;
               la boucle s'arrête quand Get-CurrentClue rend $null, quand Get-RemainingTime est nul
               ou quand le joueur quitte ;
               Show-EndScreen.
          4. finally : Remove-Evidence, quoi qu'il arrive (fin normale, erreur, Ctrl+C).
    .PARAMETER Mission
        Id de la mission ; sans lui, le menu de choix est affiché.
    .PARAMETER DureeMaxMinutes
        Limite de temps de la partie.
    .PARAMETER Dossier
        Dossier de travail du jeu (preuves et registre), supprimé à la fin.
    .PARAMETER CheminMissions
        Dossier des missions.
    #>
    [CmdletBinding()]
    param(
        [string]$Mission,
        [int]$DureeMaxMinutes = 30,
        [string]$Dossier = (Join-Path $env:ProgramData 'EscapeGame'),
        [string]$CheminMissions = (Join-Path $PSScriptRoot 'missions')
    )

    try {
        throw 'Lot 8 : Start-EscapeGame est à implémenter.'
    }
    finally {
        Remove-Evidence -Dossier $Dossier | Out-Null
    }
}

# Lance le jeu sauf si le fichier est chargé avec "." (c'est le cas des tests).
if ($MyInvocation.InvocationName -ne '.') {
    Start-EscapeGame @PSBoundParameters
}
