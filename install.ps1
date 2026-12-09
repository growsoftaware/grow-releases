# Instalador do Grow para Windows.
#
# Uso (PowerShell):
#   irm https://raw.githubusercontent.com/growsoftaware/grow-releases/main/install.ps1 | iex
#
# Le o manifesto da ultima release (latest.json), baixa o instalador, confere o
# SHA-256, instala para o usuario atual (sem administrador) e abre o app.
#
# Por que por aqui e nao pelo navegador: o navegador marca o arquivo baixado
# como "vindo da internet" e o SmartScreen barra instaladores sem assinatura.
# Um download feito pelo terminal nao leva essa marca.
#
# Compativel com o Windows PowerShell 5.1 (o que vem no Windows 10/11).
# Publicado no repositorio growsoftaware/grow-releases por scripts/publish-release.sh.

& {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'   # a barra do Invoke-WebRequest deixa o download lento

    $manifestUrl = $env:GROW_MANIFEST_URL
    if ([string]::IsNullOrWhiteSpace($manifestUrl)) {
        $manifestUrl = 'https://github.com/growsoftaware/grow-releases/releases/latest/download/latest.json'
    }

    function Write-Step([string]$Message) { Write-Host "==> $Message" -ForegroundColor Green }

    $installer = $null
    try {
        [Net.ServicePointManager]::SecurityProtocol =
            [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

        if (-not [Environment]::Is64BitOperatingSystem) {
            throw 'O Grow precisa de um Windows de 64 bits.'
        }

        Write-Step 'Procurando a última versão do Grow...'
        $manifest = Invoke-RestMethod -Uri $manifestUrl -UseBasicParsing
        $version = [string]$manifest.version
        $url = [string]$manifest.'windows-x86_64-url'
        $sha256 = ([string]$manifest.'windows-x86_64-sha256').ToLowerInvariant()
        if ([string]::IsNullOrWhiteSpace($url) -or $sha256 -notmatch '^[0-9a-f]{64}$') {
            throw 'O manifesto da release não traz o instalador do Windows.'
        }

        $installer = Join-Path ([IO.Path]::GetTempPath()) ("Grow_{0}_x64-setup_{1}.exe" -f $version, [Guid]::NewGuid().ToString('N'))

        Write-Step "Baixando o Grow $version..."
        $curl = Join-Path $env:SystemRoot 'System32\curl.exe'
        if (Test-Path -LiteralPath $curl) {
            & $curl --fail --location --retry 3 --progress-bar --output $installer $url
            if ($LASTEXITCODE -ne 0) { throw "O download falhou (curl saiu com $LASTEXITCODE)." }
        } else {
            Invoke-WebRequest -Uri $url -OutFile $installer -UseBasicParsing
        }

        $actual = (Get-FileHash -LiteralPath $installer -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($actual -ne $sha256) {
            throw 'O arquivo baixado não confere com o SHA-256 da release. Tente de novo.'
        }

        # /P = modo passivo do instalador (NSIS do Tauri): mostra só o progresso,
        # sem perguntas. Instala para o usuário atual; os dados não são tocados.
        Write-Step 'Instalando...'
        $process = Start-Process -FilePath $installer -ArgumentList '/P' -Wait -PassThru
        if ($process.ExitCode -ne 0) {
            throw "O instalador saiu com o código $($process.ExitCode)."
        }

        # O instalador grava onde instalou (entre aspas) e o nome do executável.
        $installDir = $null
        $binary = $null
        $key = Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Grow' -ErrorAction SilentlyContinue
        if ($null -ne $key) {
            if ($key.PSObject.Properties['InstallLocation']) { $installDir = ([string]$key.InstallLocation).Trim('"') }
            if ($key.PSObject.Properties['MainBinaryName']) { $binary = [string]$key.MainBinaryName }
        }
        if ([string]::IsNullOrWhiteSpace($installDir)) { $installDir = Join-Path $env:LOCALAPPDATA 'Grow' }
        if ([string]::IsNullOrWhiteSpace($binary)) { $binary = 'grow.exe' }
        $app = Join-Path $installDir $binary

        if (Test-Path -LiteralPath $app) {
            Write-Step "Grow $version instalado. Abrindo..."
            Start-Process -FilePath $app
        } else {
            Write-Step "Grow $version instalado. Abra pelo menu Iniciar."
        }
    } catch {
        Write-Host "Erro: $($_.Exception.Message)" -ForegroundColor Red
    } finally {
        if ($null -ne $installer -and (Test-Path -LiteralPath $installer)) {
            Remove-Item -LiteralPath $installer -Force -ErrorAction SilentlyContinue
        }
    }
}
