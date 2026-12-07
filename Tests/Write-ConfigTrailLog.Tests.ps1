BeforeAll {
    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Private\Write-ConfigTrailLog.ps1')
}

Describe 'Write-ConfigTrailLog' {

    BeforeEach {
        # Elke test krijgt een eigen, nog niet bestaande logmap.
        $logDir = Join-Path -Path $TestDrive -ChildPath ([guid]::NewGuid().ToString())
        $expectedFile = Join-Path -Path $logDir -ChildPath ('ConfigTrail_{0}.log' -f (Get-Date -Format 'yyyy-MM-dd'))
    }

    It 'Maakt de logmap en het logbestand van vandaag aan' {
        Write-ConfigTrailLog -Message 'Test' -LogPath $logDir

        Test-Path -Path $expectedFile | Should -BeTrue
    }

    It 'Schrijft tijdstip, niveau en bericht op één regel' {
        Write-ConfigTrailLog -Message 'Snapshot gestart' -Level Warning -LogPath $logDir

        $content = Get-Content -Path $expectedFile
        $content | Should -Match '^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2} \[Warning\] Snapshot gestart$'
    }

    It 'Gebruikt standaard het niveau Info' {
        Write-ConfigTrailLog -Message 'Standaard' -LogPath $logDir

        Get-Content -Path $expectedFile | Should -Match '\[Info\] Standaard$'
    }

    It 'Voegt regels toe in plaats van te overschrijven' {
        Write-ConfigTrailLog -Message 'Eerste' -LogPath $logDir
        Write-ConfigTrailLog -Message 'Tweede' -LogPath $logDir

        $content = Get-Content -Path $expectedFile
        $content.Count | Should -Be 2
    }

    It 'Logt ook als de aanroeper -WhatIf gebruikt' {
        $WhatIfPreference = $true
        Write-ConfigTrailLog -Message 'Tijdens WhatIf' -LogPath $logDir
        $WhatIfPreference = $false

        Test-Path -Path $expectedFile | Should -BeTrue
    }

    It 'Weigert een ongeldig niveau' {
        { Write-ConfigTrailLog -Message 'x' -Level 'Debug' -LogPath $logDir } | Should -Throw
    }

    It 'Geeft een waarschuwing in plaats van te crashen als schrijven mislukt' {
        Mock Add-Content { throw 'Schijf vol' }

        { Write-ConfigTrailLog -Message 'x' -LogPath $logDir -WarningAction SilentlyContinue } | Should -Not -Throw
        Should -Invoke Add-Content -Times 1 -Exactly
    }
}
