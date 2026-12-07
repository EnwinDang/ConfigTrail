BeforeAll {
    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Exporters\Get-ConfigTrailDns.ps1')

    # Placeholder voor de Mac, waar de DnsServer-module ontbreekt.
    if (-not (Get-Command -Name 'Get-DnsServerResourceRecord' -ErrorAction SilentlyContinue)) {
        function Get-DnsServerResourceRecord { param($ZoneName, $ComputerName) }
    }
}

Describe 'Get-ConfigTrailDns' {

    Context 'Als de DNS-server records teruggeeft' {

        BeforeEach {
            Mock Get-DnsServerResourceRecord {
                [PSCustomObject]@{
                    HostName   = 'www'
                    RecordType = 'CNAME'
                    TimeToLive = New-TimeSpan -Hours 1
                    RecordData = [PSCustomObject]@{ HostNameAlias = 'web01.configtrail.local.' }
                }
                [PSCustomObject]@{
                    HostName   = 'web01'
                    RecordType = 'A'
                    TimeToLive = New-TimeSpan -Minutes 20
                    RecordData = [PSCustomObject]@{ IPv4Address = '10.0.0.10' }
                }
                [PSCustomObject]@{
                    HostName   = '@'
                    RecordType = 'MX'
                    TimeToLive = New-TimeSpan -Hours 1
                    RecordData = [PSCustomObject]@{ Preference = 10; MailExchange = 'mail.configtrail.local.' }
                }
                [PSCustomObject]@{
                    HostName   = '@'
                    RecordType = 'SOA'
                    TimeToLive = New-TimeSpan -Hours 1
                    RecordData = [PSCustomObject]@{ SerialNumber = 42 }
                }
            }
        }

        It 'Slaat niet-ondersteunde types zoals SOA over' {
            $result = Get-ConfigTrailDns -Server 'dc01' -ZoneName 'configtrail.local'
            $result.Count | Should -Be 3
            $result.RecordType | Should -Not -Contain 'SOA'
        }

        It 'Zet de gegevens per recordtype om naar tekst' {
            $result = Get-ConfigTrailDns -Server 'dc01' -ZoneName 'configtrail.local'
            ($result | Where-Object RecordType -eq 'A').Data | Should -Be '10.0.0.10'
            ($result | Where-Object RecordType -eq 'CNAME').Data | Should -Be 'web01.configtrail.local.'
            ($result | Where-Object RecordType -eq 'MX').Data | Should -Be '10 mail.configtrail.local.'
        }

        It 'Bewaart de TTL in seconden' {
            $result = Get-ConfigTrailDns -Server 'dc01' -ZoneName 'configtrail.local'
            ($result | Where-Object RecordType -eq 'A').TimeToLive | Should -Be 1200
        }

        It 'Sorteert op zone en hostnaam' {
            $result = Get-ConfigTrailDns -Server 'dc01' -ZoneName 'configtrail.local'
            $result.HostName | Should -Be @('@', 'web01', 'www')
        }

        It 'Vraagt elke zone apart op en zet de zonenaam in het resultaat' {
            $result = Get-ConfigTrailDns -Server 'dc01' -ZoneName 'a.local', 'b.local'
            Should -Invoke Get-DnsServerResourceRecord -Times 2 -Exactly
            Should -Invoke Get-DnsServerResourceRecord -Times 1 -Exactly -ParameterFilter {
                $ZoneName -eq 'b.local' -and $ComputerName -eq 'dc01'
            }
            ($result | Where-Object Zone -eq 'b.local').Count | Should -Be 3
        }
    }

    Context 'Als de DNS-server een fout geeft' {

        It 'Gooit een duidelijke fout met de zonenaam' {
            Mock Get-DnsServerResourceRecord { throw 'Zone bestaat niet' }
            { Get-ConfigTrailDns -Server 'dc01' -ZoneName 'fout.local' } | Should -Throw -ExpectedMessage '*fout.local*'
        }
    }
}
