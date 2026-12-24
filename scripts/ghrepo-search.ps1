#Requires -Version 5.1
<#
    GitHub 搜索护栏：只回结构化摘要，不回描述原文。

    为什么：仓库描述、README、issue 正文属于不可控外部内容。把它们原样放进
    模型上下文，可能触发服务商的内容审核（例如国内中转返回
    "Input text data may contain inappropriate content"），导致整段对话之后
    每条消息都断流、重试无效。

    本脚本的做法：原始 JSON 落盘保存，屏幕只输出仓库名、star、语言、更新时间。
    默认绝不打印 description / topics / README。

    注意：这不是绕过审核。被判定违规的内容依然会被拦，本脚本只是不把无关的
    大段外部文本塞进上下文。

    用法：
        .\ghrepo-search.ps1 -Query "powershell json" -Limit 15
        .\ghrepo-search.ps1 -Query "xianyu extension" -MinStars 10
        .\ghrepo-search.ps1 -Query "..." -Open 3 -ShowDescription
        .\ghrepo-search.ps1 -FromFile .\sample.json -Limit 5
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$Query,

    [int]$Limit = 15,

    [ValidateSet('stars', 'forks', 'updated', 'help-wanted-issues')]
    [string]$Sort = 'stars',

    [int]$MinStars = 0,

    # 只在用户明确要求看描述时才加
    [switch]$ShowDescription,

    # 展开第 N 条详情（1 起），0 表示不展开
    [int]$Open = 0,

    # 缓存目录，默认 %LOCALAPPDATA%\gh-search-guarded\cache
    [string]$CacheDir,

    # 直接读已保存的搜索结果，用于离线渲染与测试
    [string]$FromFile,

    # 不落盘
    [switch]$NoCache
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
$OutputEncoding = [System.Text.Encoding]::UTF8

function Write-Utf8([string]$Path, [string]$Text) {
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
        $null = New-Item -ItemType Directory -Path $dir -Force
    }
    [System.IO.File]::WriteAllText($Path, $Text, (New-Object System.Text.UTF8Encoding($false)))
}

function Resolve-Gh {
    $cmd = Get-Command gh -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }

    $candidates = @(
        (Join-Path $env:ProgramFiles 'GitHub CLI\gh.exe'),
        (Join-Path ${env:ProgramFiles(x86)} 'GitHub CLI\gh.exe'),
        (Join-Path $env:LOCALAPPDATA 'GitHubCLI\bin\gh.exe')
    ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) }

    if ($candidates) { return @($candidates)[0] }

    $winget = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages'
    if (Test-Path -LiteralPath $winget) {
        $hit = Get-ChildItem -LiteralPath $winget -Recurse -Depth 3 -Filter gh.exe -File -ErrorAction SilentlyContinue |
            Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    return $null
}

if (-not $FromFile -and -not $Query) {
    Write-Host '用法：-Query "关键词" [-Limit 15] [-Sort stars] [-MinStars 0]' -ForegroundColor Yellow
    exit 2
}

if ($Limit -lt 1) {
    Write-Host '-Limit 至少为 1。' -ForegroundColor Yellow
    exit 2
}
if ($Limit -gt 100) {
    Write-Host '-Limit 上限 100（GitHub 搜索单页限制），已按 100 处理。' -ForegroundColor Yellow
    $Limit = 100
}

$sw = [System.Diagnostics.Stopwatch]::StartNew()

if ($FromFile) {
    if (-not (Test-Path -LiteralPath $FromFile)) {
        Write-Host "找不到文件：$FromFile" -ForegroundColor Red
        exit 4
    }
    $rawText = Get-Content -LiteralPath $FromFile -Raw -Encoding UTF8
    $cacheFile = $FromFile
}
else {
    $gh = Resolve-Gh

    # 搜索 API 认证后约 30 次/分钟，多取一些用于 star 过滤
    $perPage = [Math]::Min(100, [Math]::Max($Limit, $Limit * 2))
    $q = [System.Uri]::EscapeDataString($Query)
    $endpoint = "search/repositories?q=$q&sort=$Sort&order=desc&per_page=$perPage"

    if (-not $gh) {
        # 没有 gh CLI 时退回未认证 REST API（约 10 次/分钟），降低首次使用门槛
        Write-Host '未找到 gh CLI，改用未认证 GitHub API（限速约 10 次/分钟）。装 gh 并登录可提高限额：winget install GitHub.cli' -ForegroundColor Yellow
        try {
            $resp = Invoke-RestMethod -Uri "https://api.github.com/$endpoint" -Headers @{ 'User-Agent' = 'gh-search-guarded'; 'Accept' = 'application/vnd.github+json' } -TimeoutSec 30
            $rawText = $resp | ConvertTo-Json -Depth 10
        }
        catch {
            Write-Host ("GitHub API 调用失败：" + $_.Exception.Message) -ForegroundColor Red
            exit 3
        }
    }
    else {
    try {
        $raw = & $gh api $endpoint 2>&1
        $exitCode = $LASTEXITCODE
        # stderr 会混进输出流，必须拆开：否则一条警告就会让 JSON 解析失败
        $errItems = @($raw | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] })
        $outItems = @($raw | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] })

        if ($exitCode -ne 0) {
            Write-Host ("gh 调用失败（退出码 {0}）" -f $exitCode) -ForegroundColor Red
            @($errItems + $outItems) | Select-Object -First 3 | ForEach-Object { Write-Host "  $_" -ForegroundColor DarkGray }
            exit 3
        }
        if ($errItems.Count -gt 0) {
            Write-Host ("（gh 输出了 {0} 行警告，已忽略）" -f $errItems.Count) -ForegroundColor DarkGray
        }
    }
    catch {
        Write-Host ("gh 调用异常：" + $_.Exception.Message) -ForegroundColor Red
        exit 3
    }
    $rawText = $outItems -join "`n"
    }

    if (-not $NoCache) {
        if (-not $CacheDir) {
            $CacheDir = Join-Path $env:LOCALAPPDATA 'gh-search-guarded\cache'
        }
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $safeName = ($Query -replace '[^\w\u4e00-\u9fa5-]+', '_')
        if ($safeName.Length -gt 40) { $safeName = $safeName.Substring(0, 40) }
        $cacheFile = Join-Path $CacheDir "$stamp-$safeName.json"
        Write-Utf8 -Path $cacheFile -Text $rawText
    }
}

$sw.Stop()

try { $data = $rawText | ConvertFrom-Json }
catch {
    Write-Host ("JSON 解析失败：" + $_.Exception.Message) -ForegroundColor Red
    exit 4
}

$items = @($data.items) | Where-Object { $_.stargazers_count -ge $MinStars } | Select-Object -First $Limit

if ($items.Count -eq 0) {
    Write-Host '没有符合条件的结果。' -ForegroundColor Yellow
    if ($cacheFile) { Write-Host ("原始结果：{0}" -f $cacheFile) -ForegroundColor DarkGray }
    exit 0
}

$rows = for ($i = 0; $i -lt $items.Count; $i++) {
    $r = $items[$i]
    $updated = ''
    try { $updated = ([datetime]$r.pushed_at).ToString('yyyy-MM-dd') } catch { }
    [pscustomobject]@{
        '#'      = $i + 1
        仓库     = $r.full_name
        Star     = $r.stargazers_count
        语言     = if ($r.language) { $r.language } else { '-' }
        最后更新 = $updated
        归档     = if ($r.archived) { '是' } else { '否' }
    }
}

$rows | Format-Table -AutoSize -Wrap | Out-String -Width 200 | Write-Host

$tail = "共 {0} 条｜检索 {1:N1}s" -f $items.Count, $sw.Elapsed.TotalSeconds
if ($Query) { $tail = $tail.Insert($tail.IndexOf('｜'), "｜查询「$Query」") }
if ($cacheFile) { $tail += "｜原始 JSON（含描述，别贴进对话）：$cacheFile" }
Write-Host $tail -ForegroundColor DarkGray

if ($Open -gt 0 -and $Open -le $items.Count) {
    $r = $items[$Open - 1]
    $license = if ($r.license -and $r.license.spdx_id) { $r.license.spdx_id } else { '-' }
    $homepage = if ($r.homepage) { $r.homepage } else { '-' }
    $lang = if ($r.language) { $r.language } else { '-' }

    Write-Host ''
    Write-Host ("[{0}] {1}" -f $Open, $r.full_name) -ForegroundColor Cyan
    Write-Host ("  Star {0}｜语言 {1}｜协议 {2}｜主页 {3}" -f $r.stargazers_count, $lang, $license, $homepage)
    if ($r.topics -and $r.topics.Count -gt 0) {
        Write-Host ("  Topics: " + (($r.topics | Select-Object -First 8) -join ', '))
    }
    if ($ShowDescription) {
        Write-Host '  ⚠ 以下是仓库描述原文，可能触发内容审核，谨慎贴入对话：' -ForegroundColor Yellow
        $desc = [string]$r.description
        if ($desc.Length -gt 60) { $desc = $desc.Substring(0, 60) + '…' }
        Write-Host ("  " + $desc)
    }
    else {
        Write-Host '  （描述已省略；需要时加 -ShowDescription）' -ForegroundColor DarkGray
    }
}
