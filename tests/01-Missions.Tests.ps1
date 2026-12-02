# Tests du lot 1 - Missions et données (Pester 5)
# Lancer :  Invoke-Pester .\tests\01-Missions.Tests.ps1

BeforeDiscovery {
    # Une série de tests par mission livrée dans missions\ (hors fichiers commençant par _).
    $MissionsLivrees = @(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot '..\missions') -Filter '*.json' |
        Where-Object { $_.Name -notlike '_*' } |
        ForEach-Object { @{ Id = $_.BaseName } })
}

BeforeAll {
    . (Join-Path $PSScriptRoot '..\src\01-Missions.ps1')

    # Construit une mission minimale valide ; -Sans retire des champs pour tester les erreurs.
    function New-TestMission {
        param([string]$Id = 'test', [string[]]$Sans = @())
        $mission = [ordered]@{
            id         = $Id
            titre      = 'Mission de test éàç'
            histoire   = 'Dossier : {dossier}'
            denouement = 'Fin'
            preuves    = @()
            indices    = @(
                [ordered]@{ enonce = 'Question 1 {dossier}'; reponse = 'a'; aides = @('aide 1', 'aide 2') }
            )
        }
        foreach ($champ in $Sans) { $mission.Remove($champ) }
        $mission
    }

    # Écrit la mission dans un dossier de test (UTF-8) ; retourne le chemin du fichier.
    function Save-TestMission {
        param([string]$Dossier, [string]$Nom, $Mission)
        New-Item -ItemType Directory -Path $Dossier -Force | Out-Null
        $fichier = Join-Path $Dossier "$Nom.json"
        ConvertTo-Json -InputObject $Mission -Depth 6 | Set-Content -LiteralPath $fichier -Encoding UTF8
        $fichier
    }
}

Describe 'Lot 1 - fichier de la mission V1' {
    BeforeAll {
        $script:Mission = Get-Content (Join-Path $PSScriptRoot '..\missions\fichier-fantome.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    }

    It 'est un JSON valide avec tous les champs obligatoires' {
        foreach ($champ in 'id', 'titre', 'histoire', 'denouement', 'preuves', 'indices') {
            $script:Mission.PSObject.Properties.Name | Should -Contain $champ
        }
    }

    It 'contient 10 indices, chacun avec 2 aides' {
        @($script:Mission.indices).Count | Should -Be 10
        foreach ($indice in $script:Mission.indices) {
            @($indice.aides).Count | Should -Be 2
        }
    }
}

Describe 'Lot 1 - mission Tutoriel' {
    BeforeAll {
        $script:Tuto = Get-Content (Join-Path $PSScriptRoot '..\missions\tutoriel.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    }

    It 'a 3 salles très simples, 2 aides chacune' {
        @($script:Tuto.indices).Count | Should -Be 3
        foreach ($indice in $script:Tuto.indices) { @($indice.aides).Count | Should -Be 2 }
    }

    It 'ne compte pas dans le classement et garde l''ordre des salles' {
        $script:Tuto.classement | Should -BeFalse
        $script:Tuto.ordreAleatoire | Should -BeFalse
        $script:Tuto.ordre | Should -Be 0
    }
}

Describe 'Lot 1 - mission V1 en ordre aléatoire' {
    BeforeAll {
        $script:Mission = Get-Content (Join-Path $PSScriptRoot '..\missions\fichier-fantome.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    }

    It 'demande l''ordre aléatoire' {
        $script:Mission.ordreAleatoire | Should -BeTrue
    }

    It 'a des énoncés indépendants : aucun ne renvoie à une autre salle ou à une réponse précédente' {
        foreach ($indice in $script:Mission.indices) {
            $indice.enonce | Should -Not -Match '(?i)salle \d|indice \d|ce processus|ce compte|précédent'
        }
    }

    It 'a des réponses attendues non vides' {
        foreach ($indice in $script:Mission.indices) {
            @($indice.reponse).Count | Should -BeGreaterThan 0
            foreach ($r in @($indice.reponse)) { "$r".Trim() | Should -Not -BeNullOrEmpty }
        }
    }
}

Describe 'Lot 1 - mission livrée <Id>' -ForEach $MissionsLivrees {
    BeforeAll {
        $script:Dir = Join-Path $PSScriptRoot '..\missions'
        $script:M = Import-Mission -Chemin $script:Dir -Id $Id -Dossier 'C:\Jeu'
    }

    It 'se charge avec Import-Mission et son id est celui du fichier' {
        $script:M.id | Should -Be $Id
    }

    It 'a au moins un indice, chacun avec un énoncé, une réponse et 2 aides' {
        @($script:M.indices).Count | Should -BeGreaterThan 0
        foreach ($indice in $script:M.indices) {
            "$($indice.enonce)".Trim() | Should -Not -BeNullOrEmpty
            @($indice.reponse).Count | Should -BeGreaterThan 0
            @($indice.aides).Count | Should -Be 2
        }
    }

    It 'n''utilise que des types de preuve connus' {
        foreach ($preuve in $script:M.preuves) {
            'processus', 'connexion', 'evenement', 'fichier_cache' | Should -Contain $preuve.type
        }
    }

    It 'a des connexions qui visent un processus de la mission, en boucle locale' {
        $noms = @($script:M.preuves | Where-Object { $_.type -eq 'processus' } | ForEach-Object nom)
        foreach ($c in @($script:M.preuves | Where-Object { $_.type -eq 'connexion' })) {
            $noms | Should -Contain $c.processus
            $c.adresse | Should -BeLike '127.*'
        }
    }

    It 'n''a aucune réponse acceptée qui soit A ou Q (mots réservés du menu)' {
        foreach ($indice in $script:M.indices) {
            foreach ($reponse in @($indice.reponse)) {
                ([string]$reponse).Trim() | Should -Not -BeIn 'A', 'Q', 'a', 'q'
            }
        }
    }

    It 'a des énoncés indépendants quand l''ordre est aléatoire' {
        if ($script:M.PSObject.Properties.Name -contains 'ordreAleatoire' -and $script:M.ordreAleatoire) {
            foreach ($indice in $script:M.indices) {
                $indice.enonce | Should -Not -Match '(?i)salle \d|indice \d|ce processus|ce compte|précédent'
            }
        }
    }

    It 'apparaît dans Get-MissionList' {
        (@(Get-MissionList -Chemin $script:Dir) | ForEach-Object Id) | Should -Contain $Id
    }
}

Describe 'Lot 1 - Get-MissionList' {
    BeforeEach {
        $script:Dossier = Join-Path $TestDrive ([guid]::NewGuid().ToString())
    }

    It 'retourne la mission valide avec Id, Titre et Fichier' {
        $fichier = Save-TestMission -Dossier $script:Dossier -Nom 'a' -Mission (New-TestMission -Id 'a')
        $liste = @(Get-MissionList -Chemin $script:Dossier)
        $liste.Count | Should -Be 1
        $liste[0].Id | Should -Be 'a'
        $liste[0].Titre | Should -Be 'Mission de test éàç'
        $liste[0].Fichier | Should -Be $fichier
    }

    It 'ignore les fichiers dont le nom commence par _' {
        Save-TestMission -Dossier $script:Dossier -Nom 'a' -Mission (New-TestMission -Id 'a') | Out-Null
        Save-TestMission -Dossier $script:Dossier -Nom '_modele' -Mission (New-TestMission -Id '_modele') | Out-Null
        $liste = @(Get-MissionList -Chemin $script:Dossier)
        $liste.Count | Should -Be 1
        $liste[0].Id | Should -Be 'a'
    }

    It 'trie les missions par nom de fichier' {
        Save-TestMission -Dossier $script:Dossier -Nom 'b' -Mission (New-TestMission -Id 'b') | Out-Null
        Save-TestMission -Dossier $script:Dossier -Nom 'a' -Mission (New-TestMission -Id 'a') | Out-Null
        (@(Get-MissionList -Chemin $script:Dossier) | ForEach-Object Id) -join ',' | Should -Be 'a,b'
    }

    It 'ignore un JSON illisible avec un avertissement, sans planter' {
        Save-TestMission -Dossier $script:Dossier -Nom 'a' -Mission (New-TestMission -Id 'a') | Out-Null
        Set-Content -LiteralPath (Join-Path $script:Dossier 'casse.json') -Value '{ ceci n''est pas du json' -Encoding UTF8
        $liste = @(Get-MissionList -Chemin $script:Dossier -WarningVariable avertissements -WarningAction SilentlyContinue)
        $liste.Count | Should -Be 1
        $liste[0].Id | Should -Be 'a'
        @($avertissements).Count | Should -BeGreaterThan 0
        ($avertissements -join ' ') | Should -BeLike '*casse.json*'
    }

    It 'ignore un JSON sans id ni titre avec un avertissement' {
        Save-TestMission -Dossier $script:Dossier -Nom 'sans-id' -Mission (New-TestMission -Id 'x' -Sans 'id') | Out-Null
        $liste = @(Get-MissionList -Chemin $script:Dossier -WarningVariable avertissements -WarningAction SilentlyContinue)
        $liste.Count | Should -Be 0
        @($avertissements).Count | Should -BeGreaterThan 0
    }

    It 'retourne une liste vide pour un dossier sans mission' {
        New-Item -ItemType Directory -Path $script:Dossier -Force | Out-Null
        @(Get-MissionList -Chemin $script:Dossier).Count | Should -Be 0
    }

    It 'lève une erreur si le dossier n''existe pas' {
        { Get-MissionList -Chemin (Join-Path $script:Dossier 'absent') } | Should -Throw '*introuvable*'
    }

    It 'liste la mission V1 livrée avec le projet' {
        $liste = @(Get-MissionList -Chemin (Join-Path $PSScriptRoot '..\missions'))
        ($liste | ForEach-Object Id) | Should -Contain 'fichier-fantome'
        ($liste | ForEach-Object Id) | Should -Not -Contain '_modele'
    }

    It 'propose le tutoriel en premier (champ ordre)' {
        $liste = @(Get-MissionList -Chemin (Join-Path $PSScriptRoot '..\missions'))
        $liste[0].Id | Should -Be 'tutoriel'
    }

    It 'trie par le champ ordre puis par nom de fichier' {
        Save-TestMission -Dossier $script:Dossier -Nom 'a' -Mission (New-TestMission -Id 'a') | Out-Null
        $b = New-TestMission -Id 'b'
        $b['ordre'] = 0
        Save-TestMission -Dossier $script:Dossier -Nom 'b' -Mission $b | Out-Null
        (@(Get-MissionList -Chemin $script:Dossier) | ForEach-Object Id) -join ',' | Should -Be 'b,a'
    }
}

Describe 'Lot 1 - Import-Mission' {
    BeforeAll {
        $script:Missions = Join-Path $PSScriptRoot '..\missions'
    }

    BeforeEach {
        $script:Dossier = Join-Path $TestDrive ([guid]::NewGuid().ToString())
    }

    It 'charge la mission V1 : 4 preuves, 10 indices' {
        $mission = Import-Mission -Chemin $script:Missions -Id 'fichier-fantome' -Dossier 'C:\Jeu'
        $mission.id | Should -Be 'fichier-fantome'
        @($mission.preuves).Count | Should -Be 4
        @($mission.indices).Count | Should -Be 10
    }

    It 'garde les accents' {
        $mission = Import-Mission -Chemin $script:Missions -Id 'fichier-fantome' -Dossier 'C:\Jeu'
        $mission.titre | Should -Be 'Le fichier fantôme'
    }

    It 'remplace {dossier} par le dossier de travail dans histoire, énoncés et aides' {
        $m = New-TestMission -Id 'p'
        $m.indices[0].aides = @('Regardez dans {dossier}\profils')
        Save-TestMission -Dossier $script:Dossier -Nom 'p' -Mission $m | Out-Null
        $mission = Import-Mission -Chemin $script:Dossier -Id 'p' -Dossier 'C:\Jeu'
        $mission.histoire | Should -Be 'Dossier : C:\Jeu'
        $mission.indices[0].enonce | Should -Be 'Question 1 C:\Jeu'
        $mission.indices[0].aides[0] | Should -Be 'Regardez dans C:\Jeu\profils'
        (ConvertTo-Json -InputObject $mission -Depth 6) | Should -Not -BeLike '*{dossier}*'
    }

    It 'lève une erreur qui nomme le champ manquant et le fichier' {
        Save-TestMission -Dossier $script:Dossier -Nom 'm' -Mission (New-TestMission -Id 'm' -Sans 'histoire') | Out-Null
        { Import-Mission -Chemin $script:Dossier -Id 'm' -Dossier 'C:\Jeu' } | Should -Throw "*'histoire'*m.json*"
    }

    It 'lève une erreur qui nomme l''indice et le champ manquants' {
        $m = New-TestMission -Id 'm'
        $m.indices[0].Remove('reponse')
        Save-TestMission -Dossier $script:Dossier -Nom 'm' -Mission $m | Out-Null
        { Import-Mission -Chemin $script:Dossier -Id 'm' -Dossier 'C:\Jeu' } | Should -Throw "*'reponse'*indice 1*"
    }

    It 'lève une erreur si la mission n''a aucun indice' {
        $m = New-TestMission -Id 'm'
        $m.indices = @()
        Save-TestMission -Dossier $script:Dossier -Nom 'm' -Mission $m | Out-Null
        { Import-Mission -Chemin $script:Dossier -Id 'm' -Dossier 'C:\Jeu' } | Should -Throw '*aucun indice*'
    }

    It 'lève une erreur claire si l''Id n''existe pas' {
        New-Item -ItemType Directory -Path $script:Dossier -Force | Out-Null
        { Import-Mission -Chemin $script:Dossier -Id 'nexiste-pas' -Dossier 'C:\Jeu' } | Should -Throw '*introuvable*'
    }

    It 'refuse un Id qui contient un séparateur de chemin' {
        { Import-Mission -Chemin $script:Missions -Id '..\fichier-fantome' -Dossier 'C:\Jeu' } | Should -Throw '*invalide*'
    }

    It 'lève une erreur si l''id du fichier ne correspond pas à son nom' {
        Save-TestMission -Dossier $script:Dossier -Nom 'm' -Mission (New-TestMission -Id 'autre') | Out-Null
        { Import-Mission -Chemin $script:Dossier -Id 'm' -Dossier 'C:\Jeu' } | Should -Throw '*ne correspond pas*'
    }

    It 'lève une erreur claire pour un JSON illisible' {
        New-Item -ItemType Directory -Path $script:Dossier -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $script:Dossier 'casse.json') -Value '{ pas du json' -Encoding UTF8
        { Import-Mission -Chemin $script:Dossier -Id 'casse' -Dossier 'C:\Jeu' } | Should -Throw '*casse.json*illisible*'
    }

    It 'ajouter une mission = ajouter un fichier : elle apparaît dans la liste et se charge' {
        Save-TestMission -Dossier $script:Dossier -Nom 'nouvelle' -Mission (New-TestMission -Id 'nouvelle') | Out-Null
        (@(Get-MissionList -Chemin $script:Dossier) | ForEach-Object Id) | Should -Contain 'nouvelle'
        (Import-Mission -Chemin $script:Dossier -Id 'nouvelle' -Dossier 'C:\Jeu').id | Should -Be 'nouvelle'
    }
}
