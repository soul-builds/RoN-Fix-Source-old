<#
.SYNOPSIS
  Builds a RoN-Fix release for the one-click setup and the updater:
    proxy\build\CrossplayNetLib.dll   loader (loader.c)
    proxy\build\ronfix-core.dll       fixes (netproxy.c)
    proxy\build\ronfix-update.dll     updater (update.c)
    proxy\build\dssl.dll              sound stand-in (sndproxy.c)
    dist\release-<n>\                 RoN-Fix-Setup.exe + every file the updater fetches + manifest.txt(.sig)
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\build-setup.ps1 -Release 7 -Name 0.7
  powershell -ExecutionPolicy Bypass -File tools\build-setup.ps1 -Release 7 -Name 0.7 -NoSign
.NOTES
  The release folder's files are what goes up as the assets of a GitHub release on soul-builds/RoN-Fix-Releases
  (tools\publish-release.ps1). The loader asks for releases/latest/download/manifest.txt, so the newest
  release on GitHub is the one players get.
#>
param([Parameter(Mandatory)][int]$Release, [Parameter(Mandatory)][ValidatePattern('^[0-9A-Za-z._-]{1,30}$')][string]$Name, [switch]$NoSign)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$llvm = if ($env:LLVM_MINGW) { $env:LLVM_MINGW } else { Join-Path $env:USERPROFILE 'Tools\llvm-mingw' }  # CI sets LLVM_MINGW
$bin = Join-Path $llvm 'bin'
$cc = "$bin\i686-w64-mingw32-clang.exe"; $rc = "$bin\i686-w64-mingw32-windres.exe"
$proxy = Join-Path $root 'proxy'; $build = Join-Path $proxy 'build'; $setup = Join-Path $root 'setup'
New-Item -ItemType Directory -Force $build | Out-Null

function Invoke-Cc { & $cc @args; if ($LASTEXITCODE) { throw "compile failed: $args" } }
$dll = @('-O2', '-Wall', '-shared', '-nostdlib', '-Wl,--entry,_DllMain@12', '-Wl,--no-insert-timestamp')  # reproducible: same source, same file
Invoke-Cc @dll -o "$build\CrossplayNetLib.dll" "$proxy\loader.c" "$proxy\loader.def" -lkernel32 -luser32 -lbcrypt
Invoke-Cc @dll -o "$build\ronfix-core.dll" "$proxy\netproxy.c" "$proxy\core.def" -lkernel32 -luser32 -lbcrypt
Invoke-Cc @dll -o "$build\ronfix-update.dll" "$proxy\update.c" "$proxy\update.def" -lkernel32 -luser32 -lbcrypt
Invoke-Cc @dll -o "$build\dssl.dll" "$proxy\sndproxy.c" "$proxy\sndproxy.def" -lkernel32 -luser32  # sound stand-in, built from source

Set-Content -Encoding ascii "$setup\version.h" @("#define RONFIX_RELEASE $Release", "#define RONFIX_NAME L`"$Name`"")
Push-Location $setup
try {
	& $rc -O coff -o setup.res setup.rc; if ($LASTEXITCODE) { throw 'windres failed' }
} finally { Pop-Location }
$out = Join-Path $root "dist\release-$Release"
if (Test-Path $out) { Remove-Item -Recurse -Force $out }
New-Item -ItemType Directory -Force $out | Out-Null
Invoke-Cc -O2 -Wall -municode -mwindows '-Wl,--no-insert-timestamp' -o "$out\RoN-Fix-Setup.exe" "$setup\setup.c" "$setup\setup.res" -lcomctl32 -lole32 -luuid -lshell32 -limagehlp -ladvapi32 -lbcrypt -lurlmon

# what the updater fetches: target in the game folder -> asset name in the release
$files = [ordered]@{
	'ronfix-core.dll'     = "$build\ronfix-core.dll"
	'ronfix-update.dll'   = "$build\ronfix-update.dll"
	'dssl.dll'            = "$build\dssl.dll"
	'ronfix\RoN-Fix.exe'  = "$out\RoN-Fix-Setup.exe"
	'CrossplayNetLib.dll' = "$build\CrossplayNetLib.dll"
}
$lines = @('ronfix-manifest 1', "version $Release", "name $Name", 'game 6674863f bb4000')
foreach ($t in $files.Keys) {
	$src = $files[$t]
	$asset = if ($t -eq 'ronfix\RoN-Fix.exe') { 'RoN-Fix-Setup.exe' } else { Split-Path $t -Leaf }
	if ($src -ne "$out\$asset") { Copy-Item $src "$out\$asset" }
	$h = (Get-FileHash "$out\$asset" -Algorithm SHA256).Hash.ToLowerInvariant()
	$lines += "file $t $asset $h $((Get-Item "$out\$asset").Length)"
}
# LF only, no BOM: the signature covers these exact bytes
[IO.File]::WriteAllText("$out\manifest.txt", (($lines -join "`n") + "`n"), (New-Object Text.UTF8Encoding $false))
if (-not $NoSign) { & powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\sign-manifest.ps1" "$out\manifest.txt"; if ($LASTEXITCODE) { throw 'signing failed' } }
Get-ChildItem $out | ForEach-Object { "{0,-22} {1,9:N0} bytes" -f $_.Name, $_.Length }
