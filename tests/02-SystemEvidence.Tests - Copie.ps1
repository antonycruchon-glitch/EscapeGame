# Tests du lot 2 - Preuves système (Pester 5)
# À lancer sur la VM de test, en administrateur (Windows PowerShell 5.1).
# Lancer :  Invoke-Pester .\tests\02-SystemEvidence.Tests.ps1

BeforeAll {
    . (Join-Path $PSScriptRoot '..\src\04-Cleanup.ps1')
    . (Join-Path $PSScriptRoot '..\src\02-SystemEvidence.ps1')
    $script:Dossier = Join-Path $env:TEMP 'EscapeGameTest'
    # Mission de test construite à la main, sans passer par le lot 1.
    $script:Mission = [pscustomobject]@{
        preuves = @(
            [pscustomobject]@{ type = 'processus'; nom = 'sys_helper_test' },
            [pscustomobject]@{ type = 'connexion'; processus = 'sys_helper_test'; adresse = '127.66.6.7'; port = 4445 }
        )
    }
}

AfterAll {
    # Nettoyage de secours.
    try { Remove-Evidence -Dossier $script:Dossier | Out-Null } catch { }
}

Describe 'Lot 2 - Initialize-SystemEvidence' {
    BeforeAll {
        $script:Resultat = Initialize-SystemEvidence -Mission $script:Mission -Dossier $script:Dossier
    }

    It 'retourne $true quand les preuves sont en place' {
        $script:Resultat | Should -BeTrue
    }

    It 'crée un processus visible avec Get-Process' {
        $p = Get-Process -Name 'sys_helper_test' -ErrorAction SilentlyContinue
        $p | Should -Not -BeNullOrEmpty
        $p.Path | Should -BeLike '*\bin\sys_helper_test.exe'
    }

    It 'crée une connexion dont OwningProcess est le PID du processus' {
        $p = Get-Process -Name 'sys_helper_test'
        $c = Get-NetTCPConnection -RemoteAddress '127.66.6.7' -RemotePort 4445 -State Established -ErrorAction SilentlyContinue |
            Where-Object { $_.OwningProcess -eq $p.Id }
        $c | Should -Not -BeNullOrEmpty
    }

    It 'inscrit le PID et le chemin au registre' {
        $p = Get-Process -Name 'sys_helper_test'
        $entree = @(Get-EvidenceRegistry -Dossier $script:Dossier) | Where-Object { $_.Kind -eq 'processus' }
        $entree | Should -Not -BeNullOrEmpty
        $entree.Data.pid | Should -Be $p.Id
        $entree.Data.chemin | Should -Be $p.Path
    }

    It 'ne laisse rien après Remove-Evidence (Test-EvidenceClean)' {
        $resultat = Remove-Evidence -Dossier $script:Dossier
        @($resultat.Erreurs) | Should -BeNullOrEmpty
        Get-Process -Name 'sys_helper_test' -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
        Test-EvidenceClean -Dossier $script:Dossier | Should -BeTrue
    }
}

Describe 'Lot 2 - cas particuliers' {
    BeforeEach {
        $script:Dossier2 = Join-Path $env:TEMP ('EscapeGameTest2-' + [guid]::NewGuid().ToString('N'))
    }
    AfterEach {
        try { Remove-Evidence -Dossier $script:Dossier2 | Out-Null } catch { }
    }

    It 'ignore un type de preuve inconnu avec un avertissement' {
        $mission = [pscustomobject]@{ preuves = @([pscustomobject]@{ type = 'martien' }) }
        $r = Initialize-SystemEvidence -Mission $mission -Dossier $script:Dossier2 -WarningVariable avertissements -WarningAction SilentlyContinue
        @($avertissements).Count | Should -BeGreaterThan 0
        $r | Should -BeTrue
    }

    It 'laisse les types du lot 3 sans message' {
        $mission = [pscustomobject]@{ preuves = @([pscustomobject]@{ type = 'evenement'; source = 'x'; id = 1; message = 'm' }) }
        $r = Initialize-SystemEvidence -Mission $mission -Dossier $script:Dossier2 -WarningVariable avertissements -WarningAction SilentlyContinue
        @($avertissements).Count | Should -Be 0
        $r | Should -BeTrue
    }

    It 'refuse une adresse qui n''est pas de boucle locale' {
        $mission = [pscustomobject]@{ preuves = @(
            [pscustomobject]@{ type = 'processus'; nom = 'sys_helper_test2' },
            [pscustomobject]@{ type = 'connexion'; processus = 'sys_helper_test2'; adresse = '8.8.8.8'; port = 4446 }
        ) }
        { Initialize-SystemEvidence -Mission $mission -Dossier $script:Dossier2 } | Should -Throw '*boucle locale*'
        Get-Process -Name 'sys_helper_test2' -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
    }

    It 'refuse un nom de processus avec des caractères dangereux' {
        $mission = [pscustomobject]@{ preuves = @([pscustomobject]@{ type = 'processus'; nom = 'a b;c' }) }
        { Initialize-SystemEvidence -Mission $mission -Dossier $script:Dossier2 } | Should -Throw '*invalide*'
    }

    It 'refuse une connexion qui vise un processus absent de la mission' {
        $mission = [pscustomobject]@{ preuves = @([pscustomobject]@{ type = 'connexion'; processus = 'fantome'; adresse = '127.66.6.8'; port = 4447 }) }
        { Initialize-SystemEvidence -Mission $mission -Dossier $script:Dossier2 } | Should -Throw '*absent*'
    }

    It 'pose un processus seul, sans connexion' {
        $mission = [pscustomobject]@{ preuves = @([pscustomobject]@{ type = 'processus'; nom = 'sys_helper_test3' }) }
        Initialize-SystemEvidence -Mission $mission -Dossier $script:Dossier2 | Should -BeTrue
        Get-Process -Name 'sys_helper_test3' -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
    }
}
