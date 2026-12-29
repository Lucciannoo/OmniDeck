# Build OmniDeck on Windows x64

For the Linux build see [linux.md](linux.md).

Install stable Rust with the MSVC toolchain, Visual Studio Build Tools with **Desktop development with C++**, and the Windows SDK. Use PowerShell from the project root. The GitHub repository contains the app, UI, native code, tests, and packaging scripts.

## Compile from source

```powershell
git clone https://github.com/Lucciannoo/OmniDeck.git
Set-Location OmniDeck
.\restore-tools.ps1 -Download
cargo check --locked --all-targets
.\sestavit.ps1
```

The build produces `OmniDeck.exe`. Compilation works without the optional runtime files. Some tools, tests, and the installer need the files listed in [tools.sha256](../tools.sha256) and [runtime.sha256](../runtime.sha256).

On GitHub, choose **Actions → Windows → Run workflow** to build a portable ZIP on a Windows runner. The manual run attaches the verified package as the **OmniDeck-Windows-x64** artifact.

## Restore runtime files

Use one of these commands. The first downloads the [upstream portable ZIP](https://github.com/noqter/QUANT/releases/tag/v1.26.0), checks its SHA-256 digest and restores only the 13 tools and four runtime DLLs. The upstream executable is never copied. Each file is verified against the repository manifests before anything is copied.

```powershell
.\restore-tools.ps1 -Download
.\restore-tools.ps1 -Archive .\QUANT-1.26.0-Windows-x64.zip
.\restore-tools.ps1 -Installed
```

The archive option also accepts a matching OmniDeck portable ZIP. The installed option checks for OmniDeck, then QUANT, in the current user's Programs directory. A mismatch stops the restore and leaves existing files intact.

## Verify the build

```powershell
.\sestavit.ps1 -Test
.\tools\node.exe --test ui\mcp.test.cjs ui\phone.test.cjs
$check = Start-Process .\OmniDeck.exe -ArgumentList '--check-package' -Wait -PassThru -WindowStyle Hidden
if ($check.ExitCode -ne 0) { throw 'OmniDeck package check failed' }
```

The package check validates the bundled tools without starting capture or changing preferences. The regular tests skip cases that require special hardware or live services.

## Create packages

Restore the runtime before creating the portable ZIP. For the MSI and bootstrapper, also install WiX Toolset 4.0.6 and its matching Bal extension.

```powershell
wix extension add WixToolset.Bal.wixext/4.0.6
.\portable.ps1
.\installer\build.ps1 -Archive .\dist\OmniDeck-1.26.0-Windows-x64.zip
```

Follow the [security checklist](../SECURITY.md) before sharing changes. Use `sestavit.ps1` for release builds so Rust remaps local paths. If the packaging check detects a profile path in OmniDeck.exe, review the build flags and rebuild.

Use a fresh output directory for each build. Both the MSI and the bootstrapper work offline. The bootstrapper embeds the MSI. Each installer uses OmniDeck-specific upgrade identifiers.

The default build opens the private releases page for manual updates. Automated checks require a publicly readable feed with signed assets and a dedicated Ed25519 public key supplied at build time as `OMNIDECK_UPDATE_PUBLIC_KEY` (base64 SPKI DER). Never put private signing material or a GitHub access token in the application.
