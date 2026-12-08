BeforeAll {
    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Private\Save-ConfigTrailJson.ps1')
}

Describe 'Save-ConfigTrailJson' {

    BeforeEach {
        # Elke test krijgt een eigen, nog niet bestaande snapshotmap.
        $snapshotDir = Join-Path -Path $TestDrive -ChildPath ([guid]::NewGuid().ToString())
        $expectedFile = Join-Path -Path $snapshotDir -ChildPath 'users.json'

        $twoUsers = @(
            [PSCustomObject]@{ SamAccountName = 'alice'; Enabled = $true }
            [PSCustomObject]@{ SamAccountName = 'bob'; Enabled = $false }
        )
    }

    It 'Maakt de snapshotmap en het bestand aan' {
        Save-ConfigTrailJson -Path $snapshotDir -Name users -InputObject $twoUsers

        Test-Path -Path $expectedFile | Should -BeTrue
    }

    It 'Schrijft de gegevens zodat ze terug te lezen zijn' {
        Save-ConfigTrailJson -Path $snapshotDir -Name users -InputObject $twoUsers

        $readBack = Get-Content -Path $expectedFile -Raw | ConvertFrom-Json
        $readBack.Count | Should -Be 2
        $readBack[0].SamAccountName | Should -Be 'alice'
        $readBack[1].Enabled | Should -BeFalse
    }

    It 'Schrijft ook bij één object een JSON-array' {
        $oneUser = @([PSCustomObject]@{ SamAccountName = 'alice' })

        Save-ConfigTrailJson -Path $snapshotDir -Name users -InputObject $oneUser

        (Get-Content -Path $expectedFile -Raw).Trim() | Should -Match '^\['
    }

    It 'Schrijft [] als er geen objecten zijn' {
        Save-ConfigTrailJson -Path $snapshotDir -Name users -InputObject @()

        (Get-Content -Path $expectedFile -Raw).Trim() | Should -Be '[]'
    }

    It 'Bewaart geneste gegevens zoals groepsleden' {
        $group = @([PSCustomObject]@{ SamAccountName = 'Domain Admins'; Members = @('alice', 'bob') })

        Save-ConfigTrailJson -Path $snapshotDir -Name groups -InputObject $group

        $file = Join-Path -Path $snapshotDir -ChildPath 'groups.json'
        $readBack = Get-Content -Path $file -Raw | ConvertFrom-Json
        $readBack[0].Members | Should -Be @('alice', 'bob')
    }

    It 'Geeft een object terug met naam, pad en aantal' {
        $result = Save-ConfigTrailJson -Path $snapshotDir -Name users -InputObject $twoUsers

        $result.Name | Should -Be 'users'
        $result.Path | Should -Be $expectedFile
        $result.Count | Should -Be 2
    }

    It 'Schrijft niets met -WhatIf' {
        Save-ConfigTrailJson -Path $snapshotDir -Name users -InputObject $twoUsers -WhatIf

        Test-Path -Path $snapshotDir | Should -BeFalse
    }

    It 'Weigert een onbekende naam' {
        { Save-ConfigTrailJson -Path $snapshotDir -Name 'computers' -InputObject $twoUsers } | Should -Throw
    }

    It 'Gooit een duidelijke fout als schrijven mislukt' {
        Mock Set-Content { throw 'Toegang geweigerd' }

        { Save-ConfigTrailJson -Path $snapshotDir -Name users -InputObject $twoUsers } |
            Should -Throw -ExpectedMessage '*users.json*Toegang geweigerd*'
    }
}
