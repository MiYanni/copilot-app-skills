---
name: nuget-feed-proxy
description: Use whenever a NuGet restore, dotnet build or test, dotnet tool install, pip install, or download from api.nuget.org or PyPI fails, hangs, or hits a TLS handshake error (for example NU1301, "The SSL connection could not be established", or schannel SEC_E_ILLEGAL_MESSAGE 0x80090326) on a Microsoft-managed device, and whenever you need read-only NuGet.org package metadata there, such as whether or when a version was published, which versions exist, or polling until a release appears. Direct access to the public feeds is blocked there by policy. Restore through the approved package feed proxy with local configuration, without committing proxy URLs to shared repositories or disabling TLS checks, and read metadata from www.nuget.org/api/v2 or NuGet search.
---

# Package feeds on Microsoft-managed devices

On Microsoft-managed devices, direct access to `api.nuget.org` and PyPI is blocked by policy. The block shows up as a TLS handshake failure, not as an outage, so retrying, waiting, or clearing caches won't help. Use the approved proxy feeds instead:

| Ecosystem | Approved feed |
|---|---|
| NuGet | `https://packagefeedproxy.microsoft.io/nuget/v3/index.json` |
| PyPI | `https://packagefeedproxy.microsoft.io/pypi/simple` |

Exceptions to the block go through IT's Central Feed Services process. Don't work around the block in other ways. Reading package metadata from `www.nuget.org` is fine (see [Look up package metadata](#look-up-package-metadata)), but restores, installs, and package downloads go through the proxy.

Azure Artifacts feeds such as `https://pkgs.dev.azure.com/dnceng/...` are not blocked and can stay as they are.

## Recognize the symptom

- NuGet: `error NU1301: Unable to load the service index for source https://api.nuget.org/v3/index.json`, with an inner error like `The SSL connection could not be established` or `Authentication failed because the remote party sent a TLS alert`. Restore can also hang on `api.nuget.org`.
- curl on Windows: `schannel: next InitializeSecurityContext failed: SEC_E_ILLEGAL_MESSAGE (0x80090326)`.
- pip: SSL or connection errors for `pypi.org` or `files.pythonhosted.org`.

On managed machines, Intune usually sets up the user-level `%APPDATA%\NuGet\NuGet.Config` with a source (often `azure-default`) that points at the proxy, and disables `nuget.org`. So the failure usually means something bypasses that config:

- A repository `nuget.config` that `<clear/>`s the sources and adds `api.nuget.org`.
- An explicit `--source` or `--add-source https://api.nuget.org/v3/index.json`, for example in `dotnet tool install`.
- Scripts that download from `api.nuget.org` or PyPI directly.
- Docker containers, WSL, remote machines, Helix work items, and CI agents, which don't get the user's config.

## Confirm it

```powershell
curl.exe -sS -o NUL -w "%{http_code}`n" https://api.nuget.org/v3/index.json                         # Fails with the handshake error.
curl.exe -sS -o NUL -w "%{http_code}`n" https://packagefeedproxy.microsoft.io/nuget/v3/index.json   # 200
dotnet nuget list source --configfile "$env:APPDATA\NuGet\NuGet.Config"                            # The proxy source is enabled.
```

Run inside a repository whose `nuget.config` clears the sources, a plain `dotnet nuget list source` shows only the repository's sources. Pass `--configfile` to see the user-level config.

If the proxy doesn't return 200 either, the problem is something else, such as the network or the proxy itself. Report it; don't fall back to insecure options.

For PyPI, the proxy can require Azure Artifacts (Microsoft Entra) authentication: an anonymous request returns 401. Managed machines often already set pip's `index-url` to the proxy machine-wide, in `C:\ProgramData\pip\pip.ini`. Check `pip config list` before changing anything.

## Look up package metadata

Some tasks only need read-only facts about a package on NuGet.org: whether a version is published, when it was published, which versions exist, or polling until a release appears. The `api.nuget.org` endpoints for these (the service index, flat container, and registration) fail with the same handshake error, but the NuGet.org gallery's v2 API on `www.nuget.org` and the NuGet search service aren't blocked and answer straight from NuGet.org:

| Question | Request |
|---|---|
| Is version X published, and when? | `https://www.nuget.org/api/v2/Packages(Id='<id>',Version='<version>')` returns Atom XML with `d:Published`, `d:Listed`, `d:IsLatestVersion`, and `d:IsAbsoluteLatestVersion`, or 404 if the version doesn't exist. |
| What's the newest version? | `https://www.nuget.org/api/v2/FindPackagesById()?id='<id>'&$orderby=Published%20desc&$top=1` |
| Search, or list all versions | `https://azuresearch-usnc.nuget.org/query?q=packageid:<id>&prerelease=true&semVerLevel=2.0.0` returns JSON with a `versions` list. |

The v2 responses are gzip-compressed. `Invoke-RestMethod` decompresses them; with curl, pass `--compressed`.

```powershell
$id = 'Microsoft.NET.Workloads.10.0.100'; $version = '10.115.0'
try {
    $entry = Invoke-RestMethod "https://www.nuget.org/api/v2/Packages(Id='$id',Version='$version')"
    $entry.entry.properties.Published.'#text'   # 2026-11-10T18:59:16.64+00:00
} catch {
    if ($_.Exception.Response.StatusCode -eq 404) { 'Not published yet' } else { throw }
}
```

Use these only to read metadata. Don't download `.nupkg` files from `www.nuget.org` or add it as a package source; restores, installs, and package downloads still go through the proxy.

The proxy can tell you whether a version exists, because its flat container (the `PackageBaseAddress` resource in the proxy's service index, then `<id>/index.json`) lists the NuGet.org versions it knows about. But it's a cache: its `Published` time is when the proxy picked the package up (about an hour after NuGet.org's time in one check), its `IsLatestVersion` flags can be wrong, and it can lag behind NuGet.org. For exact publish times, or to notice a new release promptly, ask NuGet.org as shown above.

## Restore through the proxy without changing the repository

Redirect the restore locally. Don't edit files the repository shares.

- **NuGet:** write a temporary config outside the repository and pass it with `--configfile`. Copy the repository's other sources and settings into it, and replace only `api.nuget.org` with the proxy. Keep the source key the repository uses (often `nuget.org`) so that `packageSourceMapping` keeps working.

  ```powershell
  $config = Join-Path $env:TEMP 'nuget-feed-proxy.config'
  @'
  <?xml version="1.0" encoding="utf-8"?>
  <configuration>
    <packageSources>
      <clear />
      <add key="nuget.org" value="https://packagefeedproxy.microsoft.io/nuget/v3/index.json" />
    </packageSources>
  </configuration>
  '@ | Set-Content -Path $config -Encoding utf8
  dotnet restore --configfile $config
  dotnet build --no-restore
  ```

  `--configfile` replaces the repository's config for that command, so build and test with `--no-restore` after restoring. For `dotnet tool install`, pass `--configfile` or `--add-source` with the proxy instead of `api.nuget.org`.
- **pip:** set `PIP_INDEX_URL=https://packagefeedproxy.microsoft.io/pypi/simple` for the command, or pass `--index-url`.
- **Scripts:** pass the proxy URL through the script's parameters or environment variables for your run, if it supports them. Don't change its committed defaults.
- **Package cache:** set `NUGET_PACKAGES` when you need a separate cache, for example one that you restore on the host and then mount into a container.

## Containers, WSL, and remote machines

The user-level config doesn't reach these, so give them their own config:

- **Docker:** mount the temporary config into the container (for example, `-v "${config}:/root/.nuget/NuGet/NuGet.Config:ro"` for a Linux container running as root) or pass `--configfile`. For pip, pass `-e PIP_INDEX_URL=...`.
- **WSL:** write `~/.nuget/NuGet/NuGet.Config` and `~/.config/pip/pip.conf` inside the distribution.
- **CI agents, Helix, and remote machines:** they need their own feed configuration. Report the problem instead of changing shared pipeline definitions on your own.

The proxy can need authentication or be unreachable from inside these environments. Check before relying on it.

## Don't commit the proxy to shared repositories

Other contributors and GitHub-hosted runners reach `api.nuget.org` directly, and the proxy may be unreachable from there or require Microsoft authentication. So don't add the proxy to a shared repository's `nuget.config`, pip configuration, Dockerfiles, or scripts, and don't remove `nuget.org` from them. If the build only fails because of the managed device's block, the repository doesn't need a fix.

When the user asks for a change to the repository so the build works for others, explain this instead: the failure is specific to their managed machine, other contributors and GitHub-hosted runners reach `api.nuget.org` directly, and so nothing needs to be committed. Change shared files only if the user explicitly asks again after this explanation.

## Never weaken security

Never disable TLS or certificate validation, for example `curl -k`, `--insecure`, pip's `--trusted-host`, `ServerCertificateValidationCallback`, or `NODE_TLS_REJECT_UNAUTHORIZED=0`. Don't switch feeds to HTTP, use unofficial mirrors, or route around the block. If the proxy doesn't work, report it and point to Central Feed Services for exceptions.
