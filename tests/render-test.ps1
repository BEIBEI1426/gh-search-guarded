#Requires -Version 5.1
# 离线渲染测试：不联网、不调 API，验证「只回表格、不回描述」这条硬约束。

$ErrorActionPreference = 'Stop'
$here = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$script = Join-Path (Split-Path -Parent $here) 'scripts\ghrepo-search.ps1'
$sample = Join-Path $here 'sample-search.json'

if (-not (Test-Path -LiteralPath $script)) { throw "找不到脚本：$script" }
if (-not (Test-Path -LiteralPath $sample)) { throw "找不到样例：$sample" }

# Write-Host 走的是信息流，必须用 *>&1 才能全部捕获
$out = & $script -FromFile $sample -Limit 3 -NoCache *>&1 | Out-String

$failures = @()

foreach ($name in @('alpha/example-repo', 'beta/sample-tool', 'gamma/third-lib')) {
    if ($out -notmatch [regex]::Escape($name)) { $failures += "缺少仓库行：$name" }
}

if ($out -match 'DESCRIPTION_SENTINEL') {
    $failures += '描述原文泄漏到了输出里（这是硬约束，必须为空）'
}

if ($out -notmatch 'PowerShell' -or $out -notmatch 'Go') {
    $failures += '语言列渲染不正确'
}

if ($out -notmatch '是' -or $out -notmatch '否') {
    $failures += '归档列渲染不正确'
}

if ($failures.Count -gt 0) {
    Write-Host ($failures -join "`n") -ForegroundColor Red
    Write-Host '--- 实际输出 ---'
    Write-Host $out
    exit 1
}

Write-Host '渲染测试通过：3 行仓库、语言与归档列正常、描述 0 泄漏。'
exit 0
