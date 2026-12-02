# Tests du lot 8 - Assemblage (Pester 5)
# À lancer sur la VM de test, en administrateur (Windows PowerShell 5.1), une fois les lots 1 à 7 intégrés.
# Les parties interactives (Ctrl+C, partie complète au clavier) sont des tests manuels : voir le README.
# Lancer :  Invoke-Pester .\tests\08-Start-EscapeGame.Tests.ps1

BeforeAll {
    . (Join-Path $PSScriptRoot '..\Start-EscapeGame.ps1')

    # Pas de bips ni de pauses pendant les tests.
    $script:EnvEffetsAvant = $env:ESCAPEGAME_SANS_EFFETS
    $env:ESCAPEGAME_SANS_EFFETS = '1'

    # Crée un dossier de missions de test avec une mission d'un seul indice (processus, connexion, événement, fichier caché).
    function New-TestMissionFolder {
        $dossier = Join-Path $env:TEMP ('EscapeGameMissions8-' + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $dossier -Force | Out-Null
        $mission = [ordered]@{
            id         = 'm8'
            titre      = 'Mission de test du lot 8'
            histoire   = 'Histoire de test dans {dossier}'
            denouement = 'Fin de test'
            preuves    = @(
                [ordered]@{ type = 'processus'; nom = 'sys_helper_t8' },
                [ordered]@{ type = 'connexion'; processus = 'sys_helper_t8'; adresse = '127.66.6.10'; port = 4450 },
                [ordered]@{ type = 'evenement'; source = 'NightSyncT8'; id = 4008; message = 'Test lot 8' },
                [ordered]@{ type = 'fichier_cache'; dossier = 'm.test8'; nom = '.note.txt'; contenu = 'MOT8' }
            )
            indices    = @(
                [ordered]@{ enonce = 'Question de test ?'; reponse = 'oui'; aides = @('aide 1', 'aide 2') }
            )
        }
        ConvertTo-Json -InputObject $mission -Depth 6 | Set-Content -LiteralPath (Join-Path $dossier 'm8.json') -Encoding UTF8
        $dossier
    }

    # Fabrique ce que Show-Menu retourne : 'A' = aide, 'Q' = quitter, tout autre texte = une réponse.
    function New-Choix {
        param([string]$Texte)
        switch ($Texte) {
            'A' { [pscustomobject]@{ Action = 'Aide'; Reponse = '' } }
            'Q' { [pscustomobject]@{ Action = 'Quitter'; Reponse = '' } }
            default { [pscustomobject]@{ Action = 'Repondre'; Reponse = $Texte } }
        }
    }

    function Set-Choix {
        param([string[]]$Valeurs)
        $script:Choix = New-Object System.Collections.Queue
        foreach ($v in $Valeurs) { $script:Choix.Enqueue($v) }
    }
}

Describe 'Lot 8 - Start-EscapeGame' {
    BeforeEach {
        Mock Write-Host { }
        Mock Read-PlayerName { 'Testeur' }
        Mock Show-RecordAnimation { }
        $script:Dossier = Join-Path $env:TEMP ('EscapeGameTest8-' + [guid]::NewGuid().ToString('N'))
        $script:Missions = New-TestMissionFolder
        $script:Scores = Join-Path $env:TEMP ('scores8-' + [guid]::NewGuid().ToString('N') + '.json')
    }

    AfterEach {
        try { Remove-Evidence -Dossier $script:Dossier | Out-Null } catch { }
        Remove-Item -LiteralPath $script:Missions -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $script:Scores -Force -ErrorAction SilentlyContinue
    }

    It 'refuse de se lancer hors administrateur, avec un message clair' {
        Mock Test-Administrator { $false }
        { Start-EscapeGame -FichierScores $script:Scores -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions } | Should -Throw '*administrateur*'
        Test-Path -LiteralPath $script:Dossier | Should -BeFalse
    }

    It 'refuse de se lancer hors Windows PowerShell 5.1, avec un message clair' {
        Mock Get-PowerShellVersion { [version]'7.4.0' }
        { Start-EscapeGame -FichierScores $script:Scores -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions } | Should -Throw '*5.1*'
    }

    It 'joue une mission de bout en bout : preuves présentes pendant la partie, absentes après' {
        $script:VuPendant = $false
        Mock Show-Menu {
            $script:VuPendant = [bool](Get-Process -Name 'sys_helper_t8' -ErrorAction SilentlyContinue) -and
                [System.Diagnostics.EventLog]::SourceExists('NightSyncT8') -and
                [bool](Get-Item -LiteralPath (Join-Path $script:Dossier 'profils\m.test8\.note.txt') -Force -ErrorAction SilentlyContinue)
            New-Choix 'oui'
        }
        $etat = Start-EscapeGame -FichierScores $script:Scores -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions -PassThru

        $script:VuPendant | Should -BeTrue
        $etat.IndicesValides | Should -Be 1
        Get-Verdict -Etat $etat | Should -Be 'Resolu'
        Get-Process -Name 'sys_helper_t8' -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
        Test-EvidenceClean -Dossier $script:Dossier -Source 'NightSyncT8' | Should -BeTrue
    }

    It 'sert une aide puis valide la réponse : 1 aide comptée' {
        Set-Choix 'A', 'oui'
        Mock Show-Menu { New-Choix $script:Choix.Dequeue() }
        $etat = Start-EscapeGame -FichierScores $script:Scores -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions -PassThru
        $etat.Aides | Should -Be 1
        Get-Score -Etat $etat | Should -Be 90
    }

    It 'compte une erreur puis valide la réponse' {
        Set-Choix 'faux', 'oui'
        Mock Show-Menu { New-Choix $script:Choix.Dequeue() }
        $etat = Start-EscapeGame -FichierScores $script:Scores -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions -PassThru
        $etat.Erreurs | Should -Be 1
        $etat.IndicesValides | Should -Be 1
    }

    It 'enregistre le score d''une partie réussie au nom du joueur' {
        Mock Show-Menu { New-Choix 'oui' }
        Start-EscapeGame -FichierScores $script:Scores -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions
        $scores = @(Get-ScoreBoard -Fichier $script:Scores)
        $scores.Count | Should -Be 1
        $scores[0].Joueur | Should -Be 'Testeur'
        $scores[0].Mission | Should -Be 'm8'
        $scores[0].Score | Should -Be 100
    }

    It 'n''enregistre rien après un abandon' {
        Mock Show-Menu { New-Choix 'Q' }
        Start-EscapeGame -FichierScores $script:Scores -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions
        Test-Path -LiteralPath $script:Scores | Should -BeFalse
    }

    It '-SansEffets coupe les effets pendant la partie puis rétablit la valeur d''avant' {
        $env:ESCAPEGAME_SANS_EFFETS = $null
        $script:EffetsPendant = $null
        Mock Show-Menu { $script:EffetsPendant = Test-EffectsEnabled; New-Choix 'Q' }
        Start-EscapeGame -SansEffets -FichierScores $script:Scores -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions
        $script:EffetsPendant | Should -BeFalse
        $env:ESCAPEGAME_SANS_EFFETS | Should -BeNullOrEmpty
        $env:ESCAPEGAME_SANS_EFFETS = '1'
    }

    It 'utilise -Joueur sans poser la question' {
        Mock Show-Menu { New-Choix 'Q' }
        Start-EscapeGame -FichierScores $script:Scores -Joueur 'Anthony' -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions
        Should -Invoke Read-PlayerName -Times 0 -Exactly
    }

    It 'l''abandon donne Echec et nettoie quand même' {
        Mock Show-Menu { New-Choix 'Q' }
        $etat = Start-EscapeGame -FichierScores $script:Scores -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions -PassThru
        $etat.Abandon | Should -BeTrue
        Get-Verdict -Etat $etat | Should -Be 'Echec'
        Test-EvidenceClean -Dossier $script:Dossier -Source 'NightSyncT8' | Should -BeTrue
    }

    It 'nettoie tout après une erreur levée au milieu de la partie' {
        Mock Show-Menu { throw 'boom' }
        { Start-EscapeGame -FichierScores $script:Scores -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions } | Should -Throw '*boom*'
        Get-Process -Name 'sys_helper_t8' -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
        Test-EvidenceClean -Dossier $script:Dossier -Source 'NightSyncT8' | Should -BeTrue
    }

    It 'peut être lancé deux fois de suite sans erreur' {
        Mock Show-Menu { New-Choix 'Q' }
        { Start-EscapeGame -FichierScores $script:Scores -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions } | Should -Not -Throw
        { Start-EscapeGame -FichierScores $script:Scores -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions } | Should -Not -Throw
        Test-EvidenceClean -Dossier $script:Dossier -Source 'NightSyncT8' | Should -BeTrue
    }

    It 'lève une erreur claire pour une mission inconnue, sans rien laisser' {
        { Start-EscapeGame -FichierScores $script:Scores -Mission 'inconnue' -Dossier $script:Dossier -CheminMissions $script:Missions } | Should -Throw '*introuvable*'
        Test-EvidenceClean -Dossier $script:Dossier | Should -BeTrue
    }
}

Describe 'Lot 8 - ajout d''une mission' {
    # Entrée : une 2e mission copiée depuis missions\_modele.json, sans toucher au code.
    BeforeEach {
        Mock Write-Host { }
        Mock Read-PlayerName { 'Testeur' }
        Mock Show-RecordAnimation { }
        $script:Scores = Join-Path $env:TEMP ('scores8b-' + [guid]::NewGuid().ToString('N') + '.json')
        $script:Dossier = Join-Path $env:TEMP ('EscapeGameTest8b-' + [guid]::NewGuid().ToString('N'))
        $script:Missions = Join-Path $env:TEMP ('EscapeGameMissions8b-' + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $script:Missions -Force | Out-Null
        $modele = Join-Path $PSScriptRoot '..\missions\_modele.json'
        $texte = (Get-Content -LiteralPath $modele -Raw -Encoding UTF8).Replace('"nouvelle-mission"', '"ma-mission"')
        Set-Content -LiteralPath (Join-Path $script:Missions 'ma-mission.json') -Value $texte -Encoding UTF8
        $script:Reponse = (Get-Content -LiteralPath $modele -Raw -Encoding UTF8 | ConvertFrom-Json).indices[0].reponse
    }

    AfterEach {
        try { Remove-Evidence -Dossier $script:Dossier | Out-Null } catch { }
        Remove-Item -LiteralPath $script:Missions -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $script:Scores -Force -ErrorAction SilentlyContinue
    }

    It 'la mission déposée dans missions\ apparaît dans le choix sans modifier le code' {
        (@(Get-MissionList -Chemin $script:Missions) | ForEach-Object Id) | Should -Contain 'ma-mission'
    }

    It 'la mission est jouable de bout en bout et nettoyée ensuite' {
        Set-Choix 'ma-mission', ''
        Mock Select-Mission { $c = $script:Choix.Dequeue(); if ($c) { $c } else { $null } }
        Mock Wait-ReturnToMenu { }
        Mock Show-Menu { New-Choix $script:Reponse }
        $etat = Start-EscapeGame -FichierScores $script:Scores -Dossier $script:Dossier -CheminMissions $script:Missions -PassThru
        Should -Invoke Select-Mission -Times 2 -Exactly
        Get-Verdict -Etat $etat | Should -Be 'Resolu'
        Test-EvidenceClean -Dossier $script:Dossier | Should -BeTrue
        Get-Process -Name 'nom_du_processus' -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
    }

    It 'après la mission, on revient au menu des missions, puis on peut rejouer ou quitter' {
        Set-Choix 'ma-mission', 'ma-mission', ''
        Mock Select-Mission { $c = $script:Choix.Dequeue(); if ($c) { $c } else { $null } }
        Mock Wait-ReturnToMenu { }
        Mock Show-Menu { New-Choix 'Q' }
        $etats = @(Start-EscapeGame -FichierScores $script:Scores -Dossier $script:Dossier -CheminMissions $script:Missions -PassThru)
        $etats.Count | Should -Be 2
        Should -Invoke Select-Mission -Times 3 -Exactly
        Should -Invoke Wait-ReturnToMenu -Times 2 -Exactly
        Test-Path -LiteralPath $script:Dossier | Should -BeFalse
    }

    It 'avec -Mission, une seule partie puis fin, sans retour au menu' {
        Mock Select-Mission { 'ma-mission' }
        Mock Wait-ReturnToMenu { }
        Mock Show-Menu { New-Choix 'Q' }
        Start-EscapeGame -FichierScores $script:Scores -Mission 'ma-mission' -Dossier $script:Dossier -CheminMissions $script:Missions
        Should -Invoke Select-Mission -Times 0 -Exactly
        Should -Invoke Wait-ReturnToMenu -Times 0 -Exactly
    }

    It 'S dans le menu affiche le classement puis revient au menu, sans poser de preuve' {
        Set-Choix '*scores*', ''
        Mock Select-Mission { $c = $script:Choix.Dequeue(); if ($c) { $c } else { $null } }
        Mock Wait-ReturnToMenu { }
        Mock Show-ScoreBoard { }
        Start-EscapeGame -FichierScores $script:Scores -Dossier $script:Dossier -CheminMissions $script:Missions
        Should -Invoke Show-ScoreBoard -Times 1 -Exactly
        Test-Path -LiteralPath $script:Dossier | Should -BeFalse
    }

    It 'quitter le menu de choix ne pose aucune preuve' {
        Mock Select-Mission { $null }
        Start-EscapeGame -FichierScores $script:Scores -Dossier $script:Dossier -CheminMissions $script:Missions
        Test-Path -LiteralPath $script:Dossier | Should -BeFalse
    }
}

AfterAll {
    $env:ESCAPEGAME_SANS_EFFETS = $script:EnvEffetsAvant
}
