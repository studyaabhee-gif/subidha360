<#
Puts the API and the website on the server, first time and every update.
Run it on Windows from anywhere in the repository:

  .\deploy\deploy.ps1 -Server 203.0.113.10
  .\deploy\deploy.ps1 -Server 203.0.113.10 -Domain subidha360.com

Without -Domain the site is served at <ip>.sslip.io, a free name that always
points to that IP address, so HTTPS works before a domain is bought.

Settings come from your Windows user environment variables: MONGO_URI and
REDIS_URL are required; MONGO_DB, FCM_PROJECT_ID and FCM_CREDENTIALS_FILE are
used when set. Nothing secret is printed. The login secret (JWT_SECRET) is made
on the server the first time and kept across updates.
#>
param(
    [Parameter(Mandatory)][string]$Server,
    [string]$Domain,
    [string]$User = 'root',
    [string]$Key = (Join-Path $HOME '.ssh\subidha360_deploy'),
    # Other web addresses allowed to open live connections, such as the
    # Netlify site: "https://example.netlify.app".
    [string]$WebOrigins = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not $Domain) { $Domain = "$Server.sslip.io" }
$target = "$User@$Server"
$sshArgs = @('-i', $Key, '-o', 'StrictHostKeyChecking=accept-new', '-o', 'BatchMode=yes')

function Get-Setting([string]$name) {
    $v = [Environment]::GetEnvironmentVariable($name, 'Process')
    if (-not $v) { $v = [Environment]::GetEnvironmentVariable($name, 'User') }
    return $v
}

function Format-EnvLine([string]$name, [string]$value) {
    # Single quotes keep values literal, so a "$" in a password survives.
    if ($value.Contains("'")) { throw "$name contains a single quote, which .env files cannot hold" }
    return "$name='$value'"
}

function Write-LfFile([string]$path, [string[]]$lines) {
    $text = ($lines -join "`n") + "`n"
    [IO.File]::WriteAllText($path, $text, [Text.UTF8Encoding]::new($false))
}

foreach ($name in 'MONGO_URI', 'REDIS_URL') {
    if (-not (Get-Setting $name)) { throw "$name is not set in your environment variables" }
}
if (-not (Test-Path $Key)) { throw "No SSH key at $Key. Make one with: ssh-keygen -t ed25519 -f `"$Key`"" }

Write-Host "Deploying to https://$Domain"
$stage = Join-Path ([IO.Path]::GetTempPath()) ("subidha360-deploy-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $stage | Out-Null
try {
    # 1. The website, built to call the API on the same address.
    Write-Host '1/4 Building the website...'
    Push-Location (Join-Path $root 'mobile')
    try {
        flutter build web --release "--dart-define=API_BASE_URL=https://$Domain"
        if ($LASTEXITCODE) { throw 'flutter build web failed' }
    } finally { Pop-Location }
    tar -czf (Join-Path $stage 'web.tgz') -C (Join-Path $root 'mobile\build') web
    if ($LASTEXITCODE) { throw 'packing the website failed' }

    # 2. The code as it is now, including edits to tracked files that are
    #    not committed yet. Files git does not track are left out.
    Write-Host '2/4 Packing the code...'
    $tree = git -C $root stash create
    if (-not $tree) { $tree = 'HEAD' }
    git -C $root archive -o (Join-Path $stage 'src.tar') $tree
    if ($LASTEXITCODE) { throw 'git archive failed' }

    # 3. Settings, written straight to a file and never shown.
    $db = Get-Setting 'MONGO_DB'
    if (-not $db) { $db = 'subidha360' }
    $envLines = @(
        "SITE_DOMAIN=$Domain",
        'APP_ENV=development',
        (Format-EnvLine 'MONGO_URI' (Get-Setting 'MONGO_URI')),
        (Format-EnvLine 'MONGO_DB' $db),
        (Format-EnvLine 'REDIS_URL' (Get-Setting 'REDIS_URL')),
        (Format-EnvLine 'WEB_ORIGINS' $WebOrigins)
    )
    $fcmFile = Get-Setting 'FCM_CREDENTIALS_FILE'
    $fcmProject = Get-Setting 'FCM_PROJECT_ID'
    if ($fcmFile -and $fcmProject -and (Test-Path $fcmFile)) {
        Copy-Item $fcmFile (Join-Path $stage 'firebase-key.json')
        $envLines += (Format-EnvLine 'FCM_PROJECT_ID' $fcmProject)
        $envLines += "FCM_CREDENTIALS_FILE=/secrets/firebase-key.json"
    }
    Write-LfFile (Join-Path $stage 'env') $envLines
    Copy-Item (Join-Path $PSScriptRoot 'server-setup.sh') (Join-Path $stage 'setup.sh')

    # 4. Upload and start.
    Write-Host '3/4 Uploading...'
    ssh @sshArgs $target 'rm -rf /root/subidha360-upload'
    if ($LASTEXITCODE) { throw "cannot reach $target over SSH" }
    scp @sshArgs -r -q $stage "${target}:/root/subidha360-upload"
    if ($LASTEXITCODE) { throw 'upload failed' }
    Write-Host '4/4 Starting on the server (the first time takes a few minutes)...'
    ssh @sshArgs $target "sed -i 's/\r$//' /root/subidha360-upload/setup.sh && bash /root/subidha360-upload/setup.sh"
    if ($LASTEXITCODE) { throw 'server setup failed; see the messages above' }
} finally {
    Remove-Item -Recurse -Force $stage -ErrorAction SilentlyContinue
}

# Caddy needs up to a minute for the HTTPS certificate on the first deploy.
$deadline = (Get-Date).AddMinutes(3)
do {
    try {
        $r = Invoke-WebRequest "https://$Domain/healthz" -TimeoutSec 10
        if ($r.StatusCode -eq 200) {
            Write-Host "Online: https://$Domain"
            exit 0
        }
    } catch { }
    Start-Sleep -Seconds 10
} while ((Get-Date) -lt $deadline)
throw "https://$Domain/healthz did not answer. Check: ssh -i `"$Key`" $target 'cd /opt/subidha360/deploy && docker compose logs --tail 50'"
