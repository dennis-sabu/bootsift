#Requires -Version 7.2
# Run in a separate pwsh process. No user PATH edits or automatic downloads.
[CmdletBinding(DefaultParameterSetName='Installed')]
param(
    [Parameter(ParameterSetName='Installed')][string] $Compiler = 'blood',
    [Parameter(ParameterSetName='Archive',Mandatory)][string] $Archive,
    [switch] $Preflight
)
& "$PSScriptRoot/build.ps1" -Probe @PSBoundParameters
