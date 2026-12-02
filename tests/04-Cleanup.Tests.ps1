# Tests du lot 4 - Nettoyage et registre (Pester 5)
# Ces groupes n'ont besoin que de $TestDrive (deux tests lancent un powershell.exe caché pendant quelques secondes) ;
# le dernier doit tourner sur la VM, en administrateur.
# Lancer :  Invoke-Pester .\tests\04-Cleanup.Tests.ps1

BeforeAll {
    . (Join-Path $PSScriptRoot '..\src\04-Cleanup.ps1')
    . (Join-Path $PSScriptRoot '..\src\02-SystemEvidence.ps1')
    . (Join-Path $PSScriptRoot '..\src\03-TraceEvidence.ps1')
}

Describe 'Lot 4 - Register-Evidence' {
    # Entrée : un dossier de travail neuf dans $TestDrive pour chaque test.
    BeforeEach {
        $script:Dossier = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $script:Fichier = Join-Path $script:Dossier 'registre.json'
    }

    It 'crée le dossier et registre.json avec l''entrée' {
        Register-Evidence -Dossier $script:Dossier -Kind chemin -Data @{ chemin = 'C:\x\profil' }

        Test-Path -LiteralPath $script:Fichier | Should -BeTrue
        $entrees = @(Get-EvidenceRegistry -Dossier $script:Dossier)
        $entrees.Count | Should -Be 1
        $entrees[0].Kind | Should -Be 'chemin'
        $entrees[0].Data.chemin | Should -Be 'C:\x\profil'
    }

    It 'conserve les entrées déjà présentes, dans l''ordre' {
        Register-Evidence -Dossier $script:Dossier -Kind processus -Data @{ pid = 4242; chemin = 'C:\x\sys_helper.exe' }
        Register-Evidence -Dossier $script:Dossier -Kind source_evenement -Data @{ journal = 'Application'; source = 'NightSync' }
        Register-Evidence -Dossier $script:Dossier -Kind chemin -Data @{ chemin = 'C:\x\profil' }

        $entrees = @(Get-EvidenceRegistry -Dossier $script:Dossier)
        $entrees.Count | Should -Be 3
        $entrees[0].Kind | Should -Be 'processus'
        $entrees[1].Kind | Should -Be 'source_evenement'
        $entrees[2].Kind | Should -Be 'chemin'
    }

    It 'garde le PID comme un nombre' {
        Register-Evidence -Dossier $script:Dossier -Kind processus -Data @{ pid = 4242; chemin = 'C:\x\sys_helper.exe' }

        $entrees = @(Get-EvidenceRegistry -Dossier $script:Dossier)
        $entrees[0].Data.pid | Should -Be 4242
        $entrees[0].Data.pid | Should -BeOfType [int]
    }

    It 'garde les accents (UTF-8)' {
        Register-Evidence -Dossier $script:Dossier -Kind chemin -Data @{ chemin = 'C:\x\élève' }

        @(Get-EvidenceRegistry -Dossier $script:Dossier)[0].Data.chemin | Should -Be 'C:\x\élève'
    }

    It 'refuse un Kind inconnu' {
        { Register-Evidence -Dossier $script:Dossier -Kind 'inconnu' -Data @{ chemin = 'C:\x' } } | Should -Throw
    }

    It 'refuse des données auxquelles il manque un champ du genre' {
        { Register-Evidence -Dossier $script:Dossier -Kind processus -Data @{ chemin = 'C:\x\sys_helper.exe' } } | Should -Throw '*pid*'
    }

    It 'ne laisse pas de fichier temporaire' {
        Register-Evidence -Dossier $script:Dossier -Kind chemin -Data @{ chemin = 'C:\x' }

        Test-Path -LiteralPath "$script:Fichier.tmp" | Should -BeFalse
    }

    It 'repart d''un registre neuf, avec un avertissement, si l''ancien est illisible' {
        New-Item -ItemType Directory -Path $script:Dossier | Out-Null
        Set-Content -LiteralPath $script:Fichier -Value 'ceci n''est pas du JSON'

        { Register-Evidence -Dossier $script:Dossier -Kind chemin -Data @{ chemin = 'C:\x' } -WarningAction SilentlyContinue } | Should -Not -Throw
        @(Get-EvidenceRegistry -Dossier $script:Dossier).Count | Should -Be 1
    }
}

Describe 'Lot 4 - Remove-Evidence avec des preuves factices' {
    # Entrée : un registre qui pointe vers des fichiers créés dans $TestDrive.
    BeforeAll {
        $script:PowerShellExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    }

    BeforeEach {
        $script:Dossier = Join-Path $TestDrive ([guid]::NewGuid().ToString())
    }

    It 'supprime les chemins du registre puis le dossier de travail' {
        $profil = Join-Path $script:Dossier 'profils\m.durand'
        New-Item -ItemType Directory -Path $profil -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $profil '.note.txt') -Value 'PHOENIX'
        Register-Evidence -Dossier $script:Dossier -Kind chemin -Data @{ chemin = $profil }

        $resultat = Remove-Evidence -Dossier $script:Dossier

        Test-Path -LiteralPath $profil | Should -BeFalse
        Test-Path -LiteralPath $script:Dossier | Should -BeFalse
        $resultat.Supprimes | Should -BeGreaterOrEqual 1
        @($resultat.Erreurs).Count | Should -Be 0
    }

    It 'ne lève pas d''erreur si le registre est absent ou vide' {
        { Remove-Evidence -Dossier $script:Dossier } | Should -Not -Throw
        New-Item -ItemType Directory -Path $script:Dossier -Force | Out-Null
        { Remove-Evidence -Dossier $script:Dossier } | Should -Not -Throw
        Test-Path -LiteralPath $script:Dossier | Should -BeFalse
    }

    It 'ne lève pas d''erreur quand on l''appelle deux fois de suite' {
        $dossierPreuve = Join-Path $script:Dossier 'preuve'
        New-Item -ItemType Directory -Path $dossierPreuve -Force | Out-Null
        Register-Evidence -Dossier $script:Dossier -Kind chemin -Data @{ chemin = $dossierPreuve }

        $premier = Remove-Evidence -Dossier $script:Dossier
        $deuxieme = Remove-Evidence -Dossier $script:Dossier
        @($premier.Erreurs).Count | Should -Be 0
        @($deuxieme.Erreurs).Count | Should -Be 0
    }

    It 'n''arrête pas un processus dont le PID ne porte plus le chemin enregistré' {
        $p = Start-Process -FilePath $script:PowerShellExe -ArgumentList '-NoProfile', '-Command', 'Start-Sleep 60' -WindowStyle Hidden -PassThru
        try {
            Start-Sleep -Milliseconds 500
            Register-Evidence -Dossier $script:Dossier -Kind processus -Data @{ pid = $p.Id; chemin = 'C:\autre\programme.exe' }

            Remove-Evidence -Dossier $script:Dossier | Out-Null

            Get-Process -Id $p.Id -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        }
        finally {
            Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
        }
    }

    It 'arrête un processus qui porte le chemin enregistré' {
        $p = Start-Process -FilePath $script:PowerShellExe -ArgumentList '-NoProfile', '-Command', 'Start-Sleep 60' -WindowStyle Hidden -PassThru
        try {
            Start-Sleep -Milliseconds 500
            $chemin = (Get-Process -Id $p.Id).Path
            Register-Evidence -Dossier $script:Dossier -Kind processus -Data @{ pid = $p.Id; chemin = $chemin }

            $resultat = Remove-Evidence -Dossier $script:Dossier

            Get-Process -Id $p.Id -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
            $resultat.Supprimes | Should -BeGreaterOrEqual 1
        }
        finally {
            Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
        }
    }

    It 'arrête le processus avant de supprimer ses fichiers, même si le chemin est inscrit en premier' {
        $bin = Join-Path $script:Dossier 'bin'
        New-Item -ItemType Directory -Path $bin -Force | Out-Null
        $exe = Join-Path $bin 'verrou.exe'
        Copy-Item -LiteralPath $script:PowerShellExe -Destination $exe
        $p = Start-Process -FilePath $exe -ArgumentList '-NoProfile', '-Command', 'Start-Sleep 60' -WindowStyle Hidden -PassThru
        try {
            Start-Sleep -Milliseconds 500
            Register-Evidence -Dossier $script:Dossier -Kind chemin -Data @{ chemin = $bin }
            Register-Evidence -Dossier $script:Dossier -Kind processus -Data @{ pid = $p.Id; chemin = (Get-Process -Id $p.Id).Path }

            $resultat = Remove-Evidence -Dossier $script:Dossier

            @($resultat.Erreurs).Count | Should -Be 0
            Test-Path -LiteralPath $script:Dossier | Should -BeFalse
        }
        finally {
            Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
        }
    }

    It 'ferme un Bloc-notes qui a le fichier caché ouvert, puis supprime tout' {
        $profil = Join-Path $script:Dossier 'profils\m.test'
        New-Item -ItemType Directory -Path $profil -Force | Out-Null
        $fichier = Join-Path $profil '.note.txt'
        Set-Content -LiteralPath $fichier -Value 'PHOENIX'
        Register-Evidence -Dossier $script:Dossier -Kind chemin -Data @{ chemin = $profil }

        Start-Process -FilePath 'notepad.exe' -ArgumentList "`"$fichier`"" | Out-Null
        $fenetre = $null
        for ($i = 0; ($i -lt 20) -and (-not $fenetre); $i++) {
            Start-Sleep -Milliseconds 500
            $fenetre = Get-Process -Name 'notepad' -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like '*.note.txt*' } | Select-Object -First 1
        }
        if (-not $fenetre) {
            Set-ItResult -Skipped -Because 'aucune fenêtre Bloc-notes visible (session non interactive)'
            return
        }

        try {
            $resultat = Remove-Evidence -Dossier $script:Dossier

            @($resultat.Erreurs) | Should -BeNullOrEmpty
            Test-Path -LiteralPath $script:Dossier | Should -BeFalse
            Get-Process -Id $fenetre.Id -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
        }
        finally {
            Stop-Process -Id $fenetre.Id -Force -ErrorAction SilentlyContinue
        }
    }

    It 'ne touche pas à une source d''événements qui n''existe pas' {
        Register-Evidence -Dossier $script:Dossier -Kind source_evenement -Data @{ journal = 'Application'; source = 'EscapeGameSourceInexistante' }
        $resultat = Remove-Evidence -Dossier $script:Dossier
        @($resultat.Erreurs).Count | Should -Be 0
        Test-Path -LiteralPath $script:Dossier | Should -BeFalse
    }

    It 'signale un genre de preuve inconnu et garde le dossier pour une nouvelle tentative' {
        New-Item -ItemType Directory -Path $script:Dossier -Force | Out-Null
        $registre = ConvertTo-Json -InputObject @([pscustomobject]@{ Kind = 'inconnu'; Data = [pscustomobject]@{} }) -Depth 5
        Set-Content -LiteralPath (Join-Path $script:Dossier 'registre.json') -Value $registre -Encoding UTF8

        $resultat = Remove-Evidence -Dossier $script:Dossier

        @($resultat.Erreurs).Count | Should -BeGreaterThan 0
        Test-Path -LiteralPath (Join-Path $script:Dossier 'registre.json') | Should -BeTrue
    }

    It 'garde le dossier si registre.json est illisible' {
        New-Item -ItemType Directory -Path $script:Dossier -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $script:Dossier 'registre.json') -Value '{ pas du json' -Encoding UTF8

        $resultat = Remove-Evidence -Dossier $script:Dossier

        @($resultat.Erreurs).Count | Should -BeGreaterThan 0
        Test-Path -LiteralPath $script:Dossier | Should -BeTrue
    }

    It 'ne supprime pas un dossier qui n''a pas de registre.json et qui contient autre chose' {
        New-Item -ItemType Directory -Path $script:Dossier -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $script:Dossier 'perso.txt') -Value 'a ne pas perdre'

        $resultat = Remove-Evidence -Dossier $script:Dossier

        @($resultat.Erreurs).Count | Should -Be 1
        Test-Path -LiteralPath (Join-Path $script:Dossier 'perso.txt') | Should -BeTrue
    }
}

Describe 'Lot 4 - Test-EvidenceClean' {
    BeforeEach {
        $script:Dossier = Join-Path $TestDrive ([guid]::NewGuid().ToString())
    }

    It 'retourne $true quand le dossier de travail n''existe pas' {
        Test-EvidenceClean -Dossier $script:Dossier | Should -BeTrue
    }

    It 'retourne $false tant que le dossier de travail existe' {
        New-Item -ItemType Directory -Path $script:Dossier -Force | Out-Null
        Test-EvidenceClean -Dossier $script:Dossier | Should -BeFalse
    }

    It 'retourne $true avec une source d''événements qui n''existe pas' {
        Test-EvidenceClean -Dossier $script:Dossier -Source 'EscapeGameSourceInexistante' | Should -BeTrue
    }

    It 'retourne $true après Remove-Evidence' {
        Register-Evidence -Dossier $script:Dossier -Kind chemin -Data @{ chemin = (Join-Path $script:Dossier 'x') }
        Remove-Evidence -Dossier $script:Dossier | Out-Null
        Test-EvidenceClean -Dossier $script:Dossier | Should -BeTrue
    }
}

Describe 'Lot 4 - Remove-Evidence avec les vraies preuves (VM, administrateur)' {
    # Entrée : preuves posées par les lots 2 et 3 avec une mission de test.
    BeforeAll {
        $script:DossierVm = Join-Path $env:TEMP ('EscapeGameTest4vm-' + [guid]::NewGuid().ToString('N'))
        $script:MissionVm = [pscustomobject]@{
            preuves = @(
                [pscustomobject]@{ type = 'processus'; nom = 'sys_helper_t4' },
                [pscustomobject]@{ type = 'connexion'; processus = 'sys_helper_t4'; adresse = '127.66.6.9'; port = 4448 },
                [pscustomobject]@{ type = 'evenement'; source = 'NightSyncT4'; id = 4004; message = 'Test lot 4' },
                [pscustomobject]@{ type = 'fichier_cache'; dossier = 'm.t4'; nom = '.note.txt'; contenu = 'T4' }
            )
        }
    }

    AfterAll {
        try { Remove-Evidence -Dossier $script:DossierVm | Out-Null } catch { }
    }

    It 'ne laisse aucun processus, source d''événements ni fichier (Test-EvidenceClean)' {
        Initialize-SystemEvidence -Mission $script:MissionVm -Dossier $script:DossierVm | Should -BeTrue
        Initialize-TraceEvidence -Mission $script:MissionVm -Dossier $script:DossierVm | Should -BeTrue
        Get-Process -Name 'sys_helper_t4' -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
        Test-EvidenceClean -Dossier $script:DossierVm -Source 'NightSyncT4' | Should -BeFalse

        $resultat = Remove-Evidence -Dossier $script:DossierVm

        @($resultat.Erreurs) | Should -BeNullOrEmpty
        Get-Process -Name 'sys_helper_t4' -ErrorAction SilentlyContinue | Should -BeNullOrEmpty
        Test-EvidenceClean -Dossier $script:DossierVm -Source 'NightSyncT4' | Should -BeTrue
    }
}
