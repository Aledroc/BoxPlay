# Requires Node.js with @resvg/resvg-js available in the module search path.
param([string]$Preview = "$env:TEMP/BlackLotus-arsenal.png")
Push-Location "$PSScriptRoot/.."
try {
    node tools/lotus.cjs $Preview
    if ($LASTEXITCODE) { throw 'Weapon rendering failed' }
} finally { Pop-Location }
