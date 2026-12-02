# Lot 8 - Assemblage et documentation
# Responsable : Anthony
# Une seule commande lance le jeu :  .\Start-EscapeGame.ps1
# Windows PowerShell 5.1 en administrateur, sur une VM de test uniquement.

param(
    [string]$Mission,
    [int]$DureeMaxMinutes = 45,
    [string]$Dossier = (Join-Path $env:ProgramData 'EscapeGame'),
    [string]$CheminMissions = (Join-Path $PSScriptRoot 'missions'),
    [string]$Joueur,
    [string]$FichierScores = (Join-Path $PSScriptRoot 'scores.json'),
    [switch]$SansEffets
)

# Charge les fichiers des lots (un fichier par lot). Une boucle foreach, pas ForEach-Object :
# le point garde ainsi les fonctions dans la portée du script.
foreach ($fichierLot in Get-ChildItem -Path (Join-Path $PSScriptRoot 'src') -Filter '*.ps1' | Sort-Object Name) {
    . $fichierLot.FullName
}

function Test-Administrator {
    <#
    .SYNOPSIS
        $true si la session PowerShell tourne en administrateur.
    #>
    [CmdletBinding()]
    param()

    $identite = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    (New-Object System.Security.Principal.WindowsPrincipal($identite)).IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-PowerShellVersion {
    <#
    .SYNOPSIS
        Version de PowerShell en cours (une fonction à part pour pouvoir la simuler dans les tests).
    #>
    [CmdletBinding()]
    param()

    $PSVersionTable.PSVersion
}

function Test-GamePrerequisite {
    <#
    .SYNOPSIS
        Vérifie Windows PowerShell 5.1 et les droits d'administrateur ; lève une erreur claire sinon.
    #>
    [CmdletBinding()]
    param()

    $version = Get-PowerShellVersion
    if (($version.Major -ne 5) -or ($version.Minor -ne 1)) {
        throw "Ce jeu demande Windows PowerShell 5.1 (version détectée : $version). Lancez powershell.exe, pas pwsh.exe."
    }
    if (-not (Test-Administrator)) {
        throw 'Ce jeu demande une session PowerShell lancée en administrateur (clic droit, « Exécuter en tant qu''administrateur »).'
    }
}

function Invoke-GameRound {
    <#
    .SYNOPSIS
        Joue une partie complète d'une mission : mise en place, jeu, écran de fin, nettoyage.
    .DESCRIPTION
        La partie s'arrête quand Get-CurrentClue rend $null, quand le temps est écoulé ou quand le joueur quitte.
        Le nettoyage (Remove-Evidence) se fait toujours, même après une erreur ou Ctrl+C.
        Retourne l'état final de la partie.
    .PARAMETER Id
        Id de la mission à jouer.
    .PARAMETER DureeMaxMinutes
        Limite de temps de la partie.
    .PARAMETER Dossier
        Dossier de travail du jeu.
    .PARAMETER CheminMissions
        Dossier des missions.
    .PARAMETER Joueur
        Nom du joueur pour le classement ; sans nom, aucun score n'est enregistré.
    .PARAMETER FichierScores
        Fichier des scores (voir le lot 9).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Id,
        [int]$DureeMaxMinutes = 45,
        [Parameter(Mandatory)][string]$Dossier,
        [Parameter(Mandatory)][string]$CheminMissions,
        [string]$Joueur,
        [string]$FichierScores
    )

    $etat = $null
    try {
        $missionChargee = Import-Mission -Chemin $CheminMissions -Id $Id -Dossier $Dossier
        Set-ClueOrder -Mission $missionChargee
        $etat = New-GameState -Mission $missionChargee -DureeMaxMinutes $DureeMaxMinutes

        Show-Message -Texte 'Préparation de la machine...' -Type Info
        $systemeOk = Initialize-SystemEvidence -Mission $missionChargee -Dossier $Dossier
        $tracesOk = Initialize-TraceEvidence -Mission $missionChargee -Dossier $Dossier
        if (-not ($systemeOk -and $tracesOk)) {
            throw 'Les preuves de la mission n''ont pas pu être mises en place.'
        }

        Show-Story -Mission $missionChargee -Effets:(Test-EffectsEnabled)
        # Le chronomètre démarre une fois la machine prête et l'histoire affichée.
        $etat.Debut = Get-Date

        while (Get-CurrentClue -Etat $etat) {
            if ((Get-RemainingTime -Etat $etat).TotalSeconds -le 0) {
                Show-Message -Texte 'Temps écoulé !' -Type Erreur
                break
            }

            $choix = Show-Menu -Etat $etat
            if ($choix.Action -eq 'Quitter') {
                $etat.Abandon = $true
                break
            }
            elseif ($choix.Action -eq 'Aide') {
                $aide = Get-Hint -Etat $etat
                if ($aide) {
                    Show-Message -Texte "Aide : $aide" -Type Info
                }
                else {
                    Show-Message -Texte 'Il n''y a plus d''aide pour cette salle.' -Type Info
                }
            }
            elseif (Test-Answer -Etat $etat -Reponse $choix.Reponse) {
                Show-Message -Texte 'Bonne réponse !' -Type Succes
                Invoke-GameSound -Type Succes
            }
            else {
                Show-Message -Texte 'Ce n''est pas la bonne réponse.' -Type Erreur
                Invoke-GameSound -Type Erreur
            }
        }

        Show-EndScreen -Etat $etat
        Invoke-GameSound -Type $(if ((Get-Verdict -Etat $etat) -eq 'Resolu') { 'Victoire' } else { 'Defaite' })
        if ($Joueur -and $FichierScores) {
            Save-GameScore -Etat $etat -Joueur $Joueur -Fichier $FichierScores
        }
    }
    finally {
        # Quoi qu'il arrive : fin normale, abandon, erreur ou Ctrl+C.
        $nettoyage = Remove-Evidence -Dossier $Dossier
        if (@($nettoyage.Erreurs).Count -gt 0) {
            Show-Message -Texte ('Nettoyage incomplet : ' + (@($nettoyage.Erreurs) -join ' | ')) -Type Erreur
        }
        else {
            Show-Message -Texte 'La machine est revenue à son état initial.' -Type Info
        }
    }

    $etat
}

function Start-EscapeGame {
    <#
    .SYNOPSIS
        Lance l'Escape Game sysadmin.
    .DESCRIPTION
        Ordre prévu :
          1. Vérifier les prérequis (administrateur, Windows PowerShell 5.1).
          2. Avec -Mission : une seule partie de cette mission, puis le script se termine.
             Sans -Mission : menu des missions (Get-MissionList + Select-Mission) ; après chaque partie,
             le joueur revient à ce menu (Wait-ReturnToMenu) et peut jouer une autre mission, voir le classement (S)
             ou quitter (Q). Le nom du joueur est demandé une fois au début (-Joueur pour le passer).
          3. Chaque partie passe par Invoke-GameRound : preuves, jeu, écran de fin, puis nettoyage
             (Remove-Evidence) quoi qu'il arrive.
    .PARAMETER Mission
        Id de la mission ; sans lui, le menu de choix est affiché.
    .PARAMETER DureeMaxMinutes
        Limite de temps de chaque partie.
    .PARAMETER Dossier
        Dossier de travail du jeu (preuves et registre), supprimé à la fin de chaque partie.
    .PARAMETER CheminMissions
        Dossier des missions.
    .PARAMETER Joueur
        Nom du joueur pour le classement ; demandé au démarrage s'il n'est pas donné.
    .PARAMETER FichierScores
        Fichier des scores (scores.json à côté du script par défaut). Un fichier partagé sur le réseau
        donne un classement collectif entre plusieurs machines.
    .PARAMETER SansEffets
        Désactive la machine à écrire, les sons et les pauses d'animation (utile en cas de problème d'affichage).
    .PARAMETER PassThru
        Retourne l'état final de chaque partie jouée (utile pour les tests ; rien n'est retourné sinon).
    #>
    [CmdletBinding()]
    param(
        [string]$Mission,
        [int]$DureeMaxMinutes = 45,
        [string]$Dossier = (Join-Path $env:ProgramData 'EscapeGame'),
        [string]$CheminMissions = (Join-Path $PSScriptRoot 'missions'),
        [string]$Joueur,
        [string]$FichierScores = (Join-Path $PSScriptRoot 'scores.json'),
        [switch]$SansEffets,
        [switch]$PassThru
    )

    # Rien n'est posé tant que les prérequis ne sont pas remplis : pas de nettoyage à faire en cas d'échec ici.
    Test-GamePrerequisite

    $effetsAvant = $env:ESCAPEGAME_SANS_EFFETS
    if ($SansEffets) {
        $env:ESCAPEGAME_SANS_EFFETS = '1'
    }
    try {
        Show-Banner

        if ($Joueur) {
            $Joueur = ConvertTo-PlayerName -Nom $Joueur
        }
        if (-not $Joueur) {
            $Joueur = Read-PlayerName
        }

        if ($Mission) {
            $etat = Invoke-GameRound -Id $Mission -DureeMaxMinutes $DureeMaxMinutes -Dossier $Dossier -CheminMissions $CheminMissions -Joueur $Joueur -FichierScores $FichierScores
            if ($PassThru) { $etat }
            return
        }

        while ($true) {
            $liste = @(Get-MissionList -Chemin $CheminMissions)
            if ($liste.Count -eq 0) {
                throw "Aucune mission dans $CheminMissions."
            }
            $id = Select-Mission -Missions $liste
            if (-not $id) {
                Show-Message -Texte 'À bientôt.' -Type Info
                return
            }

            if ($id -eq '*scores*') {
                Show-ScoreBoard -Fichier $FichierScores -Missions $liste -Joueur $Joueur
                Wait-ReturnToMenu
                continue
            }

            $etat = Invoke-GameRound -Id $id -DureeMaxMinutes $DureeMaxMinutes -Dossier $Dossier -CheminMissions $CheminMissions -Joueur $Joueur -FichierScores $FichierScores
            if ($PassThru) { $etat }
            Wait-ReturnToMenu
        }
    }
    finally {
        $env:ESCAPEGAME_SANS_EFFETS = $effetsAvant
    }
}

# Lance le jeu sauf si le fichier est chargé avec "." (c'est le cas des tests).
if ($MyInvocation.InvocationName -ne '.') {
    Start-EscapeGame @PSBoundParameters
}
