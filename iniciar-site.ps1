param(
    [ValidateRange(1, 65535)]
    [int]$Porta = 5080,
    [switch]$EmSegundoPlano
)

$ErrorActionPreference = 'Stop'
$backend = Join-Path $PSScriptRoot 'backend'
$publicado = Join-Path $backend 'Buillon.Api.dll'
$url = "http://localhost:$Porta"

if ($EmSegundoPlano) {
    try {
        $saude = Invoke-RestMethod "$url/api/health" -TimeoutSec 10
        if ($saude.status -eq 'ok') {
            Write-Output "API disponível em $url."
            return
        }
    } catch { }

    $clienteTcp = [Net.Sockets.TcpClient]::new()
    try {
        $clienteTcp.Connect('localhost', $Porta)
        throw "A porta $Porta está ocupada e a API não respondeu com o banco disponível. Confira $url/api/health."
    } catch [Net.Sockets.SocketException] {
        # A porta livre permite iniciar a API do projeto.
    } finally {
        $clienteTcp.Dispose()
    }

    $pastaLogs = Join-Path $backend '.local'
    New-Item -ItemType Directory -Path $pastaLogs -Force | Out-Null
    $log = Join-Path $pastaLogs 'api.log'
    $logErros = Join-Path $pastaLogs 'api-erros.log'
    $argumentos = if (Test-Path -LiteralPath $publicado) {
        @('Buillon.Api.dll', '--urls', $url)
    } else {
        @('run', '--project', 'Buillon.Api.csproj', '--urls', $url)
    }
    $processo = Start-Process -FilePath (Get-Command dotnet -ErrorAction Stop).Source `
        -ArgumentList $argumentos -WorkingDirectory $backend -WindowStyle Hidden `
        -RedirectStandardOutput $log -RedirectStandardError $logErros -PassThru
    $limite = [DateTime]::UtcNow.AddSeconds(60)
    while ([DateTime]::UtcNow -lt $limite) {
        if ($processo.HasExited) { throw "A API encerrou ao iniciar. Confira $log e $logErros." }
        try {
            $saude = Invoke-RestMethod "$url/api/health" -TimeoutSec 5
            if ($saude.status -eq 'ok') {
                Write-Output "API e banco disponíveis em $url."
                return
            }
        } catch { }
        Start-Sleep -Milliseconds 500
    }
    throw "A API não ficou pronta em 60 segundos. Confira $log e $logErros."
}

Push-Location -LiteralPath $backend
try {
    if (Test-Path -LiteralPath $publicado) {
        & dotnet $publicado --urls $url
    } else {
        & dotnet run --project Buillon.Api.csproj --urls $url
    }
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
} finally {
    Pop-Location
}
