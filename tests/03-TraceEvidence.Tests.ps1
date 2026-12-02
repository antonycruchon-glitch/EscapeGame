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
    # Nettoyage de secours ; try/catch tant que le lot 4 n'est pas écrit.
    try { Remove-Evidence -Dossier $script:Dossier | Out-Null } catch { }
}

Describe 'Lot 3 - Initialize-TraceEvidence' {
    It 'écrit un événement lisible avec Get-WinEvent (source, id, message)' -Skip { }
    It 'crée un fichier caché visible avec Get-ChildItem -Force mais pas sans -Force' -Skip { }
    It 'le fichier caché contient le texte voulu (Get-Content)' -Skip { }
    It 'inscrit la source et le chemin au registre' -Skip { }
    It 'peut être relancé sans erreur si la source existe déjà' -Skip { }
}
