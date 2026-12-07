BeforeAll {
    # De functie die we testen inladen via dot-sourcing.
    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Private\Get-ConfigTrailConfig.ps1')

    # Een geldige configuratie als tekst. We schrijven die in elke test naar TestDrive.
    $validContent = @'
@{
    SnapshotPath            = 'C:\Test\Snapshots'
    LogPath                 = 'C:\Test\Logs'
    SnapshotIntervalMinutes = 30
    Components              = @('Users', 'Groups', 'OUs', 'DNS')
    DomainController        = 'dc01'
    DnsServer               = 'dc01'
    DnsZones                = @('test.local')
    SensitiveGroups         = @('Domain Admins')
}
'@
}

Describe 'Get-ConfigTrailConfig' {

    Context 'Met een geldig configuratiebestand' {

        BeforeEach {
            $configPath = Join-Path -Path $TestDrive -ChildPath 'config.psd1'
            Set-Content -Path $configPath -Value $validContent
        }

        It 'Geeft een PSCustomObject terug' {
            $result = Get-ConfigTrailConfig -Path $configPath
            $result | Should -BeOfType [PSCustomObject]
        }

        It 'Bevat de waarden uit het bestand' {
            $result = Get-ConfigTrailConfig -Path $configPath
            $result.LogPath | Should -Be 'C:\Test\Logs'
            $result.SnapshotIntervalMinutes | Should -Be 30
            $result.DnsZones | Should -Contain 'test.local'
        }

        It 'Voert geen code uit die in het configuratiebestand staat' {
            $markerPath = Join-Path -Path $TestDrive -ChildPath 'marker.txt'
            $maliciousContent = "Set-Content -Path '$markerPath' -Value 'gehackt'`n" + $validContent
            Set-Content -Path $configPath -Value $maliciousContent

            Get-ConfigTrailConfig -Path $configPath

            Test-Path -Path $markerPath | Should -BeFalse
        }
    }

    Context 'Met ongeldige invoer' {

        It 'Gooit een fout als het bestand niet bestaat' {
            $missingPath = Join-Path -Path $TestDrive -ChildPath 'bestaatniet.psd1'
            { Get-ConfigTrailConfig -Path $missingPath } | Should -Throw
        }

        It 'Gooit een fout met de naam van een ontbrekende instelling' {
            $configPath = Join-Path -Path $TestDrive -ChildPath 'zonder-logpath.psd1'
            $contentWithoutLogPath = $validContent -replace "LogPath\s*=.*", ''
            Set-Content -Path $configPath -Value $contentWithoutLogPath

            { Get-ConfigTrailConfig -Path $configPath } | Should -Throw -ExpectedMessage '*LogPath*'
        }
    }

    Context 'Het echte config.psd1 van het project' {

        It 'Is geldig volgens Get-ConfigTrailConfig' {
            $projectConfig = Join-Path -Path $PSScriptRoot -ChildPath '..\config.psd1'
            { Get-ConfigTrailConfig -Path $projectConfig } | Should -Not -Throw
        }
    }
}
