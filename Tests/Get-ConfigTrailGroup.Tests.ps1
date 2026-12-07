BeforeAll {
    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Exporters\Get-ConfigTrailGroup.ps1')

    # Placeholder voor de Mac, waar de ActiveDirectory-module ontbreekt.
    if (-not (Get-Command -Name 'Get-ADGroup' -ErrorAction SilentlyContinue)) {
        function Get-ADGroup { param($Filter, $Server, $Properties) }
    }
}

Describe 'Get-ConfigTrailGroup' {

    Context 'Als AD groepen teruggeeft' {

        BeforeEach {
            Mock Get-ADGroup {
                [PSCustomObject]@{
                    Name              = 'Sales'
                    SamAccountName    = 'Sales'
                    GroupScope        = 'Global'
                    GroupCategory     = 'Security'
                    DistinguishedName = 'CN=Sales,OU=Groups,DC=configtrail,DC=local'
                    Member            = @()
                }
                [PSCustomObject]@{
                    Name              = 'Domain Admins'
                    SamAccountName    = 'Domain Admins'
                    GroupScope        = 'Global'
                    GroupCategory     = 'Security'
                    DistinguishedName = 'CN=Domain Admins,CN=Users,DC=configtrail,DC=local'
                    Member            = @(
                        'CN=Zoe Peeters,OU=Users,DC=configtrail,DC=local',
                        'CN=Adam Janssens,OU=Users,DC=configtrail,DC=local'
                    )
                }
            }
        }

        It 'Geeft één object per groep terug, gesorteerd op SamAccountName' {
            $result = Get-ConfigTrailGroup -Server 'dc01'
            $result.Count | Should -Be 2
            $result[0].SamAccountName | Should -Be 'Domain Admins'
            $result[1].SamAccountName | Should -Be 'Sales'
        }

        It 'Sorteert de leden van een groep' {
            $result = Get-ConfigTrailGroup -Server 'dc01'
            $result[0].Members[0] | Should -BeLike 'CN=Adam*'
            $result[0].Members[1] | Should -BeLike 'CN=Zoe*'
        }

        It 'Geeft een lege lijst als een groep geen leden heeft' {
            $result = Get-ConfigTrailGroup -Server 'dc01'
            $result[1].Members.Count | Should -Be 0
        }

        It 'Vraagt de eigenschap Member op bij de opgegeven server' {
            Get-ConfigTrailGroup -Server 'dc01'
            Should -Invoke Get-ADGroup -Times 1 -Exactly -ParameterFilter {
                $Server -eq 'dc01' -and $Properties -contains 'Member'
            }
        }
    }

    Context 'Als AD een fout geeft' {

        It 'Gooit een duidelijke fout met de servernaam' {
            Mock Get-ADGroup { throw 'Server onbereikbaar' }
            { Get-ConfigTrailGroup -Server 'dc01' } | Should -Throw -ExpectedMessage '*dc01*'
        }
    }
}
