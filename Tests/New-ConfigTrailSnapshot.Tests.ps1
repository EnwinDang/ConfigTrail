BeforeAll {
    # Alle functies laden die New-ConfigTrailSnapshot gebruikt, zodat we ze kunnen mocken.
    $moduleRoot = Split-Path -Path $PSScriptRoot -Parent
    foreach ($folder in @('Private', 'Exporters', 'Public')) {
        $files = Get-ChildItem -Path (Join-Path -Path $moduleRoot -ChildPath $folder) -Filter '*.ps1' -File
        foreach ($file in $files) {
            . $file.FullName
        }
    }
}

Describe 'New-ConfigTrailSnapshot' {

    BeforeEach {
        # Een eigen snapshot- en logmap per test.
        $testRoot = Join-Path -Path $TestDrive -ChildPath ([guid]::NewGuid().ToString())
        $snapshotDir = Join-Path -Path $testRoot -ChildPath 'Snapshots'
        $logDir = Join-Path -Path $testRoot -ChildPath 'Logs'

        $testConfig = [PSCustomObject]@{
            SnapshotPath     = $snapshotDir
            LogPath          = $logDir
            Components       = @('Users', 'Groups', 'OUs', 'DNS')
            DomainController = 'dc01'
            DnsServer        = 'dns01'
            DnsZones         = @('test.local')
        }

        Mock Get-ConfigTrailConfig { $testConfig }
        Mock Write-ConfigTrailLog { }

        # Elke exporter geeft vaste testgegevens terug.
        Mock Get-ConfigTrailUser { [PSCustomObject]@{ SamAccountName = 'alice' }; [PSCustomObject]@{ SamAccountName = 'bob' } }
        Mock Get-ConfigTrailGroup { [PSCustomObject]@{ SamAccountName = 'Domain Admins'; Members = @('alice') } }
        Mock Get-ConfigTrailOU { [PSCustomObject]@{ DistinguishedName = 'OU=Test,DC=test,DC=local' } }
        Mock Get-ConfigTrailDns { [PSCustomObject]@{ Zone = 'test.local'; HostName = 'www'; RecordType = 'A'; Data = '10.0.0.1' } }

        Mock Save-ConfigTrailCommit {
            [PSCustomObject]@{ Committed = $true; CommitId = 'abc1234'; ChangedFiles = @('users.json') }
        }
    }

    It 'Slaat elk onderdeel op als JSON-bestand' {
        New-ConfigTrailSnapshot | Out-Null

        foreach ($name in @('users', 'groups', 'ous', 'dns')) {
            Test-Path -Path (Join-Path -Path $snapshotDir -ChildPath "$name.json") | Should -BeTrue
        }
    }

    It 'Geeft het aantal objecten per onderdeel terug' {
        $result = New-ConfigTrailSnapshot

        $users = $result.Components | Where-Object -Property Component -EQ -Value 'Users'
        $users.Count | Should -Be 2
        $result.Components.Count | Should -Be 4
        $result.Failed.Count | Should -Be 0
    }

    It 'Geeft de exporters de servers uit de configuratie' {
        New-ConfigTrailSnapshot | Out-Null

        Should -Invoke Get-ConfigTrailUser -ParameterFilter { $Server -eq 'dc01' } -Times 1 -Exactly
        Should -Invoke Get-ConfigTrailDns -ParameterFilter { $Server -eq 'dns01' -and $ZoneName -contains 'test.local' } -Times 1 -Exactly
    }

    It 'Doet alleen de onderdelen uit Components' {
        $testConfig.Components = @('Users')

        New-ConfigTrailSnapshot | Out-Null

        Test-Path -Path (Join-Path -Path $snapshotDir -ChildPath 'users.json') | Should -BeTrue
        Test-Path -Path (Join-Path -Path $snapshotDir -ChildPath 'dns.json') | Should -BeFalse
        Should -Invoke Get-ConfigTrailDns -Times 0 -Exactly
    }

    It 'Schrijft [] als een exporter niets teruggeeft' {
        Mock Get-ConfigTrailOU { }

        $result = New-ConfigTrailSnapshot

        $ousFile = Join-Path -Path $snapshotDir -ChildPath 'ous.json'
        (Get-Content -Path $ousFile -Raw).Trim() | Should -Be '[]'
        ($result.Components | Where-Object -Property Component -EQ -Value 'OUs').Count | Should -Be 0
    }

    It 'Commit de snapshotmap en geeft het resultaat terug' {
        $result = New-ConfigTrailSnapshot

        Should -Invoke Save-ConfigTrailCommit -ParameterFilter { $RepositoryPath -eq $snapshotDir } -Times 1 -Exactly
        $result.Committed | Should -BeTrue
        $result.CommitId | Should -Be 'abc1234'
    }

    It 'Geeft -ConfigPath door aan Get-ConfigTrailConfig' {
        $configFile = Join-Path -Path $TestDrive -ChildPath 'mijn-config.psd1'
        Set-Content -Path $configFile -Value '@{}'

        New-ConfigTrailSnapshot -ConfigPath $configFile | Out-Null

        Should -Invoke Get-ConfigTrailConfig -ParameterFilter { $Path -eq $configFile } -Times 1 -Exactly
    }

    Context 'Als een onderdeel faalt' {

        BeforeEach {
            Mock Get-ConfigTrailDns { throw 'DNS-server onbereikbaar' }
        }

        It 'Gaat door met de andere onderdelen' {
            $result = New-ConfigTrailSnapshot -WarningAction SilentlyContinue

            $result.Failed | Should -Be @('DNS')
            $result.Components.Count | Should -Be 3
            Test-Path -Path (Join-Path -Path $snapshotDir -ChildPath 'users.json') | Should -BeTrue
        }

        It 'Laat het oude JSON-bestand van dat onderdeel staan' {
            New-Item -Path $snapshotDir -ItemType Directory | Out-Null
            $dnsFile = Join-Path -Path $snapshotDir -ChildPath 'dns.json'
            Set-Content -Path $dnsFile -Value 'OUDE INHOUD'

            New-ConfigTrailSnapshot -WarningAction SilentlyContinue | Out-Null

            (Get-Content -Path $dnsFile -Raw).Trim() | Should -Be 'OUDE INHOUD'
        }

        It 'Logt een fout' {
            New-ConfigTrailSnapshot -WarningAction SilentlyContinue | Out-Null

            Should -Invoke Write-ConfigTrailLog -ParameterFilter { $Level -eq 'Error' -and $Message -like '*DNS*onbereikbaar*' } -Times 1 -Exactly
        }
    }

    Context 'Als de commit faalt' {

        It 'Logt de fout en gooit ze opnieuw' {
            Mock Save-ConfigTrailCommit { throw 'git kapot' }

            { New-ConfigTrailSnapshot } | Should -Throw -ExpectedMessage '*git kapot*'
            Should -Invoke Write-ConfigTrailLog -ParameterFilter { $Level -eq 'Error' -and $Message -like '*Commit mislukt*' } -Times 1 -Exactly
        }
    }

    Context 'Met -WhatIf' {

        It 'Schrijft geen bestanden en commit niet als de snapshotmap nog niet bestaat' {
            New-ConfigTrailSnapshot -WhatIf | Out-Null

            Test-Path -Path $snapshotDir | Should -BeFalse
            Should -Invoke Save-ConfigTrailCommit -Times 0 -Exactly
        }

        It 'Zet [WhatIf] vooraan de logregels' {
            New-ConfigTrailSnapshot -WhatIf | Out-Null

            Should -Invoke Write-ConfigTrailLog -ParameterFilter { $Message -notlike '`[WhatIf`]*' } -Times 0 -Exactly
            Should -Invoke Write-ConfigTrailLog -ParameterFilter { $Message -like '`[WhatIf`] Snapshot gestart*' } -Times 1 -Exactly
        }
    }
}
