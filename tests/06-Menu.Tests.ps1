# Tests du lot 6 - Menu et affichage (Pester 5)
# Les saisies sont simulées avec Mock Read-Host ; l'affichage est vérifié à la main (voir README, tests manuels).
# Lancer :  Invoke-Pester .\tests\06-Menu.Tests.ps1

BeforeAll {
    . (Join-Path $PSScriptRoot '..\src\06-Menu.ps1')
}

Describe 'Lot 6 - Select-Mission' {
    # Entrée : deux missions factices (Id, Titre, Fichier).
    It 'retourne l''Id de la mission dont le joueur tape le numéro' -Skip { }
    It 'redemande après une saisie invalide, sans planter' -Skip { }
    It 'retourne $null si le joueur choisit de quitter' -Skip { }
}

Describe 'Lot 6 - Show-Menu' {
    # Entrée : un état factice ; Get-CurrentClue et Get-RemainingTime sont simulés avec Mock.
    It 'retourne R, A ou Q selon la saisie, en majuscules ou minuscules' -Skip { }
    It 'redemande après une saisie invalide' -Skip { }
}

Describe 'Lot 6 - Read-PlayerAnswer et Show-Message' {
    It 'Read-PlayerAnswer retourne le texte saisi' -Skip { }
    It 'Show-Message refuse un Type inconnu' -Skip { }
}
