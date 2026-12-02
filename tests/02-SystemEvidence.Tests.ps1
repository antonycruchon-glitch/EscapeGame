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
    # Nettoyage de secours ; try/catch tant que le lot 4 n'est pas écrit.
    try { Remove-Evidence -Dossier $script:Dossier | Out-Null } catch { }
}

Describe 'Lot 2 - Initialize-SystemEvidence' {
    It 'crée un processus visible avec Get-Process' -Skip { }
    It 'crée une connexion dont OwningProcess est le PID du processus' -Skip { }
    It 'inscrit le PID et le chemin au registre' -Skip { }
    It 'ignore un type de preuve inconnu avec un avertissement' -Skip { }
}
