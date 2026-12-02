# Tests du lot 8 - Assemblage (Pester 5)
# À lancer sur la VM de test, en administrateur (Windows PowerShell 5.1), une fois les lots 1 à 7 intégrés.
# Les parties interactives (Ctrl+C, partie complète au clavier) sont des tests manuels : voir le README.
# Lancer :  Invoke-Pester .\tests\08-Start-EscapeGame.Tests.ps1

BeforeAll {
    . (Join-Path $PSScriptRoot '..\Start-EscapeGame.ps1')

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

    function Set-Choix {
        param([string[]]$Valeurs)
        $script:Choix = New-Object System.Collections.Queue
        foreach ($v in $Valeurs) { $script:Choix.Enqueue($v) }
    }
}

Describe 'Lot 8 - Start-EscapeGame' {
    BeforeEach {
        Mock Write-Host { }
        $script:Dossier = Join-Path $env:TEMP ('EscapeGameTest8-' + [guid]::NewGuid().ToString('N'))
        $script:Missions = New-TestMissionFolder
    }

    AfterEach {
        try { Remove-Evidence -Dossier $script:Dossier | Out-Null } catch { }
        Remove-Item -LiteralPath $script:Missions -Recurse -Force -ErrorAction SilentlyContinue
    }

    It 'refuse de se lancer hors administrateur, avec un message clair' {
        Mock Test-Administrator { $false }
        { Start-EscapeGame -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions } | Should -Throw '*administrateur*'
        Test-Path -LiteralPath $script:Dossier | Should -BeFalse
    }

    It 'refuse de se lancer hors Windows PowerShell 5.1, avec un message clair' {
        Mock Get-PowerShellVersion { [version]'7.4.0' }
        { Start-EscapeGame -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions } | Should -Throw '*5.1*'
    }

    It 'joue une mission de bout en bout : preuves présentes pendant la partie, absentes après' {
        $script:VuPendant = $false
        Mock Show-Menu { 'R' }
        Mock Read-PlayerAnswer {
            $script:VuPendant = [bool](Get-Process -Name 'sys_helper_t8' -ErrorAction SilentlyContinue) -and
                [System.Diagnostics.EventLog]::SourceExists('NightSyncT8') -and
                [bool](Get-Item -LiteralPath (Join-Path $script:Dossier 'profils\m.test8\.note.txt') -Force -ErrorAction SilentlyContinue)
            'oui'
        }
        $etat = Start-EscapeGame -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions -PassThru

        $script:VuPendant | Should -BeTrue
        $etat.IndicesValides | Should -Be 1
        Get-Verdict -Etat $etat | Should -Be 'Resolu'
        Get-Process -Name 'sys_helper_t8' -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
        Test-EvidenceClean -Dossier $script:Dossier -Source 'NightSyncT8' | Should -BeTrue
    }

    It 'sert une aide puis valide la réponse : 1 aide comptée' {
        Set-Choix 'A', 'R'
        Mock Show-Menu { $script:Choix.Dequeue() }
        Mock Read-PlayerAnswer { 'oui' }
        $etat = Start-EscapeGame -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions -PassThru
        $etat.Aides | Should -Be 1
        Get-Score -Etat $etat | Should -Be 90
    }

    It 'compte une erreur puis valide la réponse' {
        Set-Choix 'R', 'R'
        $script:Reponses = New-Object System.Collections.Queue
        'faux', 'oui' | ForEach-Object { $script:Reponses.Enqueue($_) }
        Mock Show-Menu { $script:Choix.Dequeue() }
        Mock Read-PlayerAnswer { $script:Reponses.Dequeue() }
        $etat = Start-EscapeGame -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions -PassThru
        $etat.Erreurs | Should -Be 1
        $etat.IndicesValides | Should -Be 1
    }

    It 'l''abandon donne Echec et nettoie quand même' {
        Mock Show-Menu { 'Q' }
        $etat = Start-EscapeGame -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions -PassThru
        $etat.Abandon | Should -BeTrue
        Get-Verdict -Etat $etat | Should -Be 'Echec'
        Test-EvidenceClean -Dossier $script:Dossier -Source 'NightSyncT8' | Should -BeTrue
    }

    It 'nettoie tout après une erreur levée au milieu de la partie' {
        Mock Show-Menu { throw 'boom' }
        { Start-EscapeGame -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions } | Should -Throw '*boom*'
        Get-Process -Name 'sys_helper_t8' -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
        Test-EvidenceClean -Dossier $script:Dossier -Source 'NightSyncT8' | Should -BeTrue
    }

    It 'peut être lancé deux fois de suite sans erreur' {
        Mock Show-Menu { 'Q' }
        { Start-EscapeGame -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions } | Should -Not -Throw
        { Start-EscapeGame -Mission 'm8' -Dossier $script:Dossier -CheminMissions $script:Missions } | Should -Not -Throw
        Test-EvidenceClean -Dossier $script:Dossier -Source 'NightSyncT8' | Should -BeTrue
    }

    It 'lève une erreur claire pour une mission inconnue, sans rien laisser' {
        { Start-EscapeGame -Mission 'inconnue' -Dossier $script:Dossier -CheminMissions $script:Missions } | Should -Throw '*introuvable*'
        Test-EvidenceClean -Dossier $script:Dossier | Should -BeTrue
    }
}

Describe 'Lot 8 - ajout d''une mission' {
    # Entrée : une 2e mission copiée depuis missions\_modele.json, sans toucher au code.
    BeforeEach {
        Mock Write-Host { }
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
    }

    It 'la mission déposée dans missions\ apparaît dans le choix sans modifier le code' {
        (@(Get-MissionList -Chemin $script:Missions) | ForEach-Object Id) | Should -Contain 'ma-mission'
    }

    It 'la mission est jouable de bout en bout et nettoyée ensuite' {
        Mock Select-Mission { 'ma-mission' }
        Mock Show-Menu { 'R' }
        Mock Read-PlayerAnswer { $script:Reponse }
        $etat = Start-EscapeGame -Dossier $script:Dossier -CheminMissions $script:Missions -PassThru
        Should -Invoke Select-Mission -Times 1 -Exactly
        Get-Verdict -Etat $etat | Should -Be 'Resolu'
        Test-EvidenceClean -Dossier $script:Dossier | Should -BeTrue
        Get-Process -Name 'nom_du_processus' -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
    }

    It 'quitter le menu de choix ne pose aucune preuve' {
        Mock Select-Mission { $null }
        Start-EscapeGame -Dossier $script:Dossier -CheminMissions $script:Missions
        Test-Path -LiteralPath $script:Dossier | Should -BeFalse
    }
}
