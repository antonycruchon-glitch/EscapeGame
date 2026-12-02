# Lot 8 - Assemblage et documentation
# Responsable : Anthony
# Une seule commande lance le jeu :  .\Start-EscapeGame.ps1
# Windows PowerShell 5.1 en administrateur, sur une VM de test uniquement.

param(
    [string]$Mission,
    [int]$DureeMaxMinutes = 45,
    [string]$Dossier = (Join-Path $env:ProgramData 'EscapeGame'),
    [string]$CheminMissions = (Join-Path $PSScriptRoot 'missions')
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
    .PARAMETER PassThru
        Retourne l'état final de la partie (utile pour les tests ; rien n'est retourné sinon).
    #>
    [CmdletBinding()]
    param(
        [string]$Mission,
        [int]$DureeMaxMinutes = 45,
        [string]$Dossier = (Join-Path $env:ProgramData 'EscapeGame'),
        [string]$CheminMissions = (Join-Path $PSScriptRoot 'missions'),
        [switch]$PassThru
    )

    # Rien n'est posé tant que les prérequis ne sont pas remplis : pas de nettoyage à faire en cas d'échec ici.
    Test-GamePrerequisite

    $etat = $null
    try {
        $id = $Mission
        if (-not $id) {
            $liste = @(Get-MissionList -Chemin $CheminMissions)
            if ($liste.Count -eq 0) {
                throw "Aucune mission dans $CheminMissions."
            }
            $id = Select-Mission -Missions $liste
            if (-not $id) {
                Show-Message -Texte 'À bientôt.' -Type Info
                return
            }
        }

        $missionChargee = Import-Mission -Chemin $CheminMissions -Id $id -Dossier $Dossier
        Set-ClueOrder -Mission $missionChargee
        $etat = New-GameState -Mission $missionChargee -DureeMaxMinutes $DureeMaxMinutes

        Show-Message -Texte 'Préparation de la machine...' -Type Info
        $systemeOk = Initialize-SystemEvidence -Mission $missionChargee -Dossier $Dossier
        $tracesOk = Initialize-TraceEvidence -Mission $missionChargee -Dossier $Dossier
        if (-not ($systemeOk -and $tracesOk)) {
            throw 'Les preuves de la mission n''ont pas pu être mises en place.'
        }

        Show-Story -Mission $missionChargee
        # Le chronomètre démarre une fois la machine prête et l'histoire affichée.
        $etat.Debut = Get-Date

        while (Get-CurrentClue -Etat $etat) {
            if ((Get-RemainingTime -Etat $etat).TotalSeconds -le 0) {
                Show-Message -Texte 'Temps écoulé !' -Type Erreur
                break
            }

            $choix = Show-Menu -Etat $etat
            if ($choix -eq 'Q') {
                $etat.Abandon = $true
                break
            }
            elseif ($choix -eq 'A') {
                $aide = Get-Hint -Etat $etat
                if ($aide) {
                    Show-Message -Texte "Aide : $aide" -Type Info
                }
                else {
                    Show-Message -Texte 'Il n''y a plus d''aide pour cette salle.' -Type Info
                }
            }
            else {
                $reponse = Read-PlayerAnswer
                if ([string]::IsNullOrWhiteSpace($reponse)) {
                    Show-Message -Texte 'Réponse vide.' -Type Erreur
                }
                elseif (Test-Answer -Etat $etat -Reponse $reponse) {
                    Show-Message -Texte 'Bonne réponse !' -Type Succes
                }
                else {
                    Show-Message -Texte 'Ce n''est pas la bonne réponse.' -Type Erreur
                }
            }
        }

        Show-EndScreen -Etat $etat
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

    if ($PassThru) {
        $etat
    }
}

# Lance le jeu sauf si le fichier est chargé avec "." (c'est le cas des tests).
if ($MyInvocation.InvocationName -ne '.') {
    Start-EscapeGame @PSBoundParameters
}
