BeforeAll {
    # Beide functies laden: Invoke-ConfigTrailGit moet bestaan om ze te kunnen mocken.
    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Private\Invoke-ConfigTrailGit.ps1')
    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Private\Save-ConfigTrailCommit.ps1')
}

Describe 'Save-ConfigTrailCommit' {

    BeforeEach {
        # Elke test krijgt een eigen, lege map in TestDrive.
        $repoDir = Join-Path -Path $TestDrive -ChildPath ([guid]::NewGuid().ToString())
        New-Item -Path $repoDir -ItemType Directory | Out-Null
    }

    Context 'Als de repository al bestaat (git gemockt)' {

        BeforeEach {
            # Een lege .git-map, zodat de functie denkt dat de repository al bestaat.
            New-Item -Path (Join-Path -Path $repoDir -ChildPath '.git') -ItemType Directory | Out-Null

            # Standaard: elk git-commando lukt en geeft niets terug.
            Mock Invoke-ConfigTrailGit { [PSCustomObject]@{ ExitCode = 0; Output = @() } }

            # rev-parse geeft een vaste commit-ID terug.
            Mock Invoke-ConfigTrailGit -ParameterFilter { $Argument -contains 'rev-parse' } {
                [PSCustomObject]@{ ExitCode = 0; Output = @('abc1234') }
            }
        }

        It 'Commit niet als er niets veranderd is' {
            $result = Save-ConfigTrailCommit -RepositoryPath $repoDir

            $result.Committed | Should -BeFalse
            $result.CommitId | Should -BeNullOrEmpty
            Should -Invoke Invoke-ConfigTrailGit -ParameterFilter { $Argument -contains 'commit' } -Times 0 -Exactly
        }

        It 'Commit als er bestanden veranderd zijn' {
            Mock Invoke-ConfigTrailGit -ParameterFilter { $Argument -contains 'status' } {
                [PSCustomObject]@{ ExitCode = 0; Output = @(' M users.json', '?? dns.json') }
            }

            $result = Save-ConfigTrailCommit -RepositoryPath $repoDir

            $result.Committed | Should -BeTrue
            $result.CommitId | Should -Be 'abc1234'
            $result.ChangedFiles | Should -Be @('users.json', 'dns.json')
            Should -Invoke Invoke-ConfigTrailGit -ParameterFilter { $Argument -contains 'add' } -Times 1 -Exactly
            Should -Invoke Invoke-ConfigTrailGit -ParameterFilter { $Argument -contains 'commit' } -Times 1 -Exactly
        }

        It 'Gebruikt de opgegeven commitboodschap' {
            Mock Invoke-ConfigTrailGit -ParameterFilter { $Argument -contains 'status' } {
                [PSCustomObject]@{ ExitCode = 0; Output = @(' M users.json') }
            }

            Save-ConfigTrailCommit -RepositoryPath $repoDir -Message 'Mijn boodschap' | Out-Null

            Should -Invoke Invoke-ConfigTrailGit -ParameterFilter { $Argument -contains 'Mijn boodschap' } -Times 1 -Exactly
        }

        It 'Commit niet met -WhatIf, maar toont wel de gewijzigde bestanden' {
            Mock Invoke-ConfigTrailGit -ParameterFilter { $Argument -contains 'status' } {
                [PSCustomObject]@{ ExitCode = 0; Output = @(' M users.json') }
            }

            $result = Save-ConfigTrailCommit -RepositoryPath $repoDir -WhatIf

            $result.Committed | Should -BeFalse
            $result.ChangedFiles | Should -Be @('users.json')
            Should -Invoke Invoke-ConfigTrailGit -ParameterFilter { $Argument -contains 'add' } -Times 0 -Exactly
            Should -Invoke Invoke-ConfigTrailGit -ParameterFilter { $Argument -contains 'commit' } -Times 0 -Exactly
        }

        It 'Gooit een duidelijke fout als git faalt' {
            Mock Invoke-ConfigTrailGit -ParameterFilter { $Argument -contains 'status' } {
                [PSCustomObject]@{ ExitCode = 0; Output = @(' M users.json') }
            }
            Mock Invoke-ConfigTrailGit -ParameterFilter { $Argument -contains 'commit' } { throw 'boem' }

            { Save-ConfigTrailCommit -RepositoryPath $repoDir } |
                Should -Throw -ExpectedMessage '*Commit in*mislukt*boem*'
        }
    }

    Context 'Als de repository nog niet bestaat (git gemockt)' {

        BeforeEach {
            Mock Invoke-ConfigTrailGit { [PSCustomObject]@{ ExitCode = 0; Output = @() } }
        }

        It 'Voert git init uit' {
            Save-ConfigTrailCommit -RepositoryPath $repoDir | Out-Null

            Should -Invoke Invoke-ConfigTrailGit -ParameterFilter { $Argument -contains 'init' } -Times 1 -Exactly
        }

        It 'Voert geen git init uit met -WhatIf' {
            $result = Save-ConfigTrailCommit -RepositoryPath $repoDir -WhatIf

            $result.Committed | Should -BeFalse
            Should -Invoke Invoke-ConfigTrailGit -Times 0 -Exactly
        }
    }

    Context 'Met echte git (van begin tot einde)' {

        It 'Commit de eerste keer en de tweede keer niet meer' {
            Set-Content -Path (Join-Path -Path $repoDir -ChildPath 'users.json') -Value '[]'

            $first = Save-ConfigTrailCommit -RepositoryPath $repoDir
            $second = Save-ConfigTrailCommit -RepositoryPath $repoDir

            $first.Committed | Should -BeTrue
            $first.CommitId | Should -Not -BeNullOrEmpty
            $first.ChangedFiles | Should -Be @('users.json')
            $second.Committed | Should -BeFalse
        }

        It 'Commit opnieuw als een bestand verandert' {
            $file = Join-Path -Path $repoDir -ChildPath 'users.json'
            Set-Content -Path $file -Value '[]'
            Save-ConfigTrailCommit -RepositoryPath $repoDir | Out-Null

            Set-Content -Path $file -Value '[{"SamAccountName":"alice"}]'
            $result = Save-ConfigTrailCommit -RepositoryPath $repoDir

            $result.Committed | Should -BeTrue
            $result.ChangedFiles | Should -Be @('users.json')
        }
    }
}
