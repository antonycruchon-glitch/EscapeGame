# Tests du lot 7 - Score et fin de partie (Pester 5)
# Lancer :  Invoke-Pester .\tests\07-Score.Tests.ps1

BeforeAll {
    . (Join-Path $PSScriptRoot '..\src\07-Score.ps1')
    # État de test construit à la main, sans passer par le lot 5 ; Debut décalé dans le passé pour simuler le temps écoulé.
    function New-TestState {
        param([int]$MinutesEcoulees = 0, [int]$Aides = 0, [int]$Erreurs = 0, [int]$IndicesValides = 4, [int]$DureeMaxMinutes = 30)
        [pscustomobject]@{
            Mission         = [pscustomobject]@{ indices = @(1, 2, 3, 4); denouement = 'Fin' }
            IndiceCourant   = $IndicesValides
            IndicesValides  = $IndicesValides
            Aides           = $Aides
            AidesIndice     = 0
            Erreurs         = $Erreurs
            Debut           = (Get-Date).AddMinutes(-$MinutesEcoulees)
            DureeMaxMinutes = $DureeMaxMinutes
            Abandon         = $false
        }
    }
}

Describe 'Lot 7 - Get-Score' {
    It 'donne 100 sans aide, sans erreur, en moins de 10 minutes' -Skip { }
    It 'retire 10 points par aide et 5 par erreur' -Skip { }
    It 'retire 1 point par minute entière au-delà de 10' -Skip { }
    It 'ne descend jamais sous 0' -Skip { }
}

Describe 'Lot 7 - Get-Verdict' {
    It 'retourne Resolu si tous les indices sont validés dans le temps' -Skip { }
    It 'retourne Echec si un indice manque' -Skip { }
    It 'retourne Echec si le temps est dépassé' -Skip { }
    It 'retourne Echec après un abandon' -Skip { }
}

Describe 'Lot 7 - Get-RemainingTime' {
    It 'retourne la durée max moins le temps écoulé' -Skip { }
    It 'ne retourne jamais une durée négative' -Skip { }
}
