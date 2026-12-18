# Building Control Deck

## Package the tested module

Zip the **contents** of `module/`, so `module.prop` and `webroot/` are at the ZIP root. Do not add a wrapping folder.

From PowerShell 7 in the repository root:

```powershell
$src = (Resolve-Path ./module).Path
$zip = Join-Path (Get-Location) 'REDMAGIC-Control-Deck-local.zip'
[IO.Compression.ZipFile]::CreateFromDirectory($src, $zip, [IO.Compression.CompressionLevel]::Optimal, $false)
Get-FileHash -Algorithm SHA256 $zip
```

The checked-in `module/game-catalog.jar` preserves the exact DEX included in v0.5.6. When packaging, do not add runtime files copied off a phone.

## Rebuild only the game helper

The helper's Java in `source/GameCatalog.java` includes the catalog rebuilt from the earlier bundled DEX, plus local icon retrieval. The rebuild is not claimed to be byte-for-byte identical to it. It lists launcher app labels and Android's game flag for the owner profile; it does not launch apps, modify phone settings, or control the fan.

Use a JDK 17+ and Android SDK Build Tools (tested with 37.0.0). In PowerShell, set `ANDROID_HOME` to your SDK directory, then:

```powershell
New-Item -ItemType Directory -Path ./out -Force | Out-Null
javac --release 8 -d ./out ./source/GameCatalog.java
& "$env:ANDROID_HOME/build-tools/37.0.0/d8.bat" --min-api 26 --output ./out/game-catalog.jar ./out/GameCatalog.class
```

The result in `out/` is separate from the tested release. Test Android label lookup and the package-ID fallback on your ROM before substituting the JAR. Shell scripts should keep LF line endings.

For the optional ROM side, see [FAN-BRIDGE.md](docs/FAN-BRIDGE.md). The KernelSU module ZIP does not install a patched ROM or signed system app.
