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
    It 'donne 100 sans aide, sans erreur, en moins de 20 minutes' {
        Get-Score -Etat (New-TestState -MinutesEcoulees 2) | Should -Be 100
    }

    It 'retire 10 points par aide et 5 par erreur' {
        Get-Score -Etat (New-TestState -Aides 2 -Erreurs 3) | Should -Be 65
    }

    It 'ne pénalise pas le temps jusqu''à 20 minutes' {
        Get-Score -Etat (New-TestState -MinutesEcoulees 20) | Should -Be 100
    }

    It 'retire 1 point par minute entière au-delà de 20' {
        Get-Score -Etat (New-TestState -MinutesEcoulees 25) | Should -Be 95
    }

    It 'ne descend jamais sous 0' {
        Get-Score -Etat (New-TestState -Aides 10 -Erreurs 10 -MinutesEcoulees 50) | Should -Be 0
    }

    It 'retourne un entier' {
        (Get-Score -Etat (New-TestState)) | Should -BeOfType [int]
    }
}

Describe 'Lot 7 - Get-Verdict' {
    It 'retourne Resolu si tous les indices sont validés dans le temps' {
        Get-Verdict -Etat (New-TestState -MinutesEcoulees 5) | Should -Be 'Resolu'
    }

    It 'retourne Echec si un indice manque' {
        Get-Verdict -Etat (New-TestState -IndicesValides 3) | Should -Be 'Echec'
    }

    It 'retourne Echec si le temps est dépassé' {
        Get-Verdict -Etat (New-TestState -MinutesEcoulees 31) | Should -Be 'Echec'
    }

    It 'retourne Echec après un abandon' {
        $etat = New-TestState -IndicesValides 2
        $etat.Abandon = $true
        Get-Verdict -Etat $etat | Should -Be 'Echec'
    }
}

Describe 'Lot 7 - Get-RemainingTime' {
    It 'retourne la durée max moins le temps écoulé' {
        $restant = Get-RemainingTime -Etat (New-TestState -MinutesEcoulees 10 -DureeMaxMinutes 30)
        $restant | Should -BeOfType [timespan]
        $restant.TotalMinutes | Should -BeGreaterThan 19.9
        $restant.TotalMinutes | Should -BeLessThan 20.1
    }

    It 'ne retourne jamais une durée négative' {
        (Get-RemainingTime -Etat (New-TestState -MinutesEcoulees 45 -DureeMaxMinutes 30)) | Should -Be ([timespan]::Zero)
    }
}

Describe 'Lot 7 - Show-EndScreen' {
    BeforeEach {
        Mock Write-Host { }
    }

    It 'affiche le score et le dénouement' {
        Show-EndScreen -Etat (New-TestState -Aides 1)
        Should -Invoke Write-Host -ParameterFilter { "$Object" -like 'Score : 90/100*' }
        Should -Invoke Write-Host -ParameterFilter { "$Object" -eq 'Fin' }
    }

    It 'affiche en vert une mission résolue et en rouge une mission échouée' {
        Show-EndScreen -Etat (New-TestState)
        Should -Invoke Write-Host -ParameterFilter { $ForegroundColor -eq 'Green' }
        Show-EndScreen -Etat (New-TestState -IndicesValides 1)
        Should -Invoke Write-Host -ParameterFilter { $ForegroundColor -eq 'Red' }
    }

    It 'ne modifie pas l''état' {
        $etat = New-TestState -Aides 1 -Erreurs 2
        Show-EndScreen -Etat $etat
        $etat.Aides | Should -Be 1
        $etat.Erreurs | Should -Be 2
        $etat.IndicesValides | Should -Be 4
    }
}
