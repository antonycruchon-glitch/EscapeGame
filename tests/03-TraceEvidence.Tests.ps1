# Tests du lot 3 - Preuves traces (Pester 5)
# À lancer sur la VM de test, en administrateur (Windows PowerShell 5.1).
# Lancer :  Invoke-Pester .\tests\03-TraceEvidence.Tests.ps1

BeforeAll {
    . (Join-Path $PSScriptRoot '..\src\04-Cleanup.ps1')
    . (Join-Path $PSScriptRoot '..\src\03-TraceEvidence.ps1')
    $script:Dossier = Join-Path $env:TEMP 'EscapeGameTest'
    # Mission de test construite à la main, sans passer par le lot 1.
    $script:Mission = [pscustomobject]@{
        preuves = @(
            [pscustomobject]@{ type = 'evenement'; source = 'NightSyncTest'; id = 4001; message = 'Test de preuve' },
            [pscustomobject]@{ type = 'fichier_cache'; dossier = 'm.test'; nom = '.note.txt'; contenu = 'MOTCLE' }
        )
    }
}

AfterAll {
    # Nettoyage de secours.
    try { Remove-Evidence -Dossier $script:Dossier | Out-Null } catch { }
}

Describe 'Lot 3 - Initialize-TraceEvidence' {
    BeforeAll {
        $script:Resultat = Initialize-TraceEvidence -Mission $script:Mission -Dossier $script:Dossier
        $script:Fichier = Join-Path $script:Dossier 'profils\m.test\.note.txt'
    }

    It 'retourne $true quand les preuves sont en place' {
        $script:Resultat | Should -BeTrue
    }

    It 'écrit un événement lisible avec Get-WinEvent (source, id, message)' {
        $e = Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'NightSyncTest'; Id = 4001 } -MaxEvents 1
        $e | Should -Not -BeNullOrEmpty
        $e.ProviderName | Should -Be 'NightSyncTest'
        $e.Id | Should -Be 4001
        $e.Message | Should -BeLike '*Test de preuve*'
    }

    It 'crée un fichier caché visible avec Get-ChildItem -Force mais pas sans -Force' {
        $dossierProfil = Split-Path $script:Fichier
        (Get-ChildItem -LiteralPath $dossierProfil -Force | ForEach-Object Name) | Should -Contain '.note.txt'
        (Get-ChildItem -LiteralPath $dossierProfil | ForEach-Object Name) | Should -Not -Contain '.note.txt'
    }

    It 'le fichier caché contient le texte voulu (Get-Content)' {
        (Get-Content -LiteralPath $script:Fichier -Raw -Encoding UTF8).Trim() | Should -Be 'MOTCLE'
    }

    It 'inscrit la source et le chemin au registre' {
        $entrees = @(Get-EvidenceRegistry -Dossier $script:Dossier)
        ($entrees | Where-Object { $_.Kind -eq 'source_evenement' }).Data.source | Should -Be 'NightSyncTest'
        ($entrees | Where-Object { $_.Kind -eq 'chemin' }).Data.chemin | Should -BeLike '*\profils\m.test'
    }

    It 'peut être relancé sans erreur si la source existe déjà' {
        { Initialize-TraceEvidence -Mission $script:Mission -Dossier $script:Dossier } | Should -Not -Throw
        @(Get-EvidenceRegistry -Dossier $script:Dossier | Where-Object { $_.Kind -eq 'source_evenement' }).Count | Should -Be 1
    }

    It 'ne laisse ni source ni dossier après Remove-Evidence (Test-EvidenceClean)' {
        $resultat = Remove-Evidence -Dossier $script:Dossier
        @($resultat.Erreurs) | Should -BeNullOrEmpty
        Test-EvidenceClean -Dossier $script:Dossier -Source 'NightSyncTest' | Should -BeTrue
    }
}

Describe 'Lot 3 - cas particuliers' {
    BeforeEach {
        $script:Dossier2 = Join-Path $env:TEMP ('EscapeGameTest3-' + [guid]::NewGuid().ToString('N'))
    }
    AfterEach {
        try { Remove-Evidence -Dossier $script:Dossier2 | Out-Null } catch { }
    }

    It 'ignore un type de preuve inconnu avec un avertissement' {
        $mission = [pscustomobject]@{ preuves = @([pscustomobject]@{ type = 'martien' }) }
        $r = Initialize-TraceEvidence -Mission $mission -Dossier $script:Dossier2 -WarningVariable avertissements -WarningAction SilentlyContinue
        @($avertissements).Count | Should -BeGreaterThan 0
        $r | Should -BeTrue
    }

    It 'laisse les types du lot 2 sans message' {
        $mission = [pscustomobject]@{ preuves = @([pscustomobject]@{ type = 'processus'; nom = 'x' }) }
        $r = Initialize-TraceEvidence -Mission $mission -Dossier $script:Dossier2 -WarningVariable avertissements -WarningAction SilentlyContinue
        @($avertissements).Count | Should -Be 0
        $r | Should -BeTrue
    }

    It 'refuse un nom de fichier qui sort du dossier du jeu' {
        $mission = [pscustomobject]@{ preuves = @([pscustomobject]@{ type = 'fichier_cache'; dossier = '..'; nom = 'x.txt'; contenu = 'a' }) }
        { Initialize-TraceEvidence -Mission $mission -Dossier $script:Dossier2 } | Should -Throw '*invalide*'
        $mission = [pscustomobject]@{ preuves = @([pscustomobject]@{ type = 'fichier_cache'; dossier = 'ok'; nom = '..\x.txt'; contenu = 'a' }) }
        { Initialize-TraceEvidence -Mission $mission -Dossier $script:Dossier2 } | Should -Throw '*invalide*'
    }

    It 'refuse un nom de source dangereux' {
        $mission = [pscustomobject]@{ preuves = @([pscustomobject]@{ type = 'evenement'; source = 'a b;c'; id = 1; message = 'm' }) }
        { Initialize-TraceEvidence -Mission $mission -Dossier $script:Dossier2 } | Should -Throw '*invalide*'
    }

    It 'n''inscrit pas au registre une source qui existait déjà' {
        # La source est créée par le test, hors du jeu : le nettoyage ne doit pas la supprimer.
        $source = 'EscapeGamePreexistante'
        if (-not [System.Diagnostics.EventLog]::SourceExists($source)) { New-EventLog -LogName Application -Source $source }
        try {
            $mission = [pscustomobject]@{ preuves = @([pscustomobject]@{ type = 'evenement'; source = $source; id = 4002; message = 'm' }) }
            { Initialize-TraceEvidence -Mission $mission -Dossier $script:Dossier2 } | Should -Not -Throw
            @(Get-EvidenceRegistry -Dossier $script:Dossier2 | Where-Object { $_.Kind -eq 'source_evenement' }).Count | Should -Be 0
        }
        finally {
            Remove-EventLog -Source $source -ErrorAction SilentlyContinue
        }
    }
}
