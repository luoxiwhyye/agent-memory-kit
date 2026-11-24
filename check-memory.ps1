<#
.SYNOPSIS
    只读校验「AI 记忆体系」（AGENTS.md + .agents/memory/）的结构、新鲜度与忽略规则。

.DESCRIPTION
    把 memory-hygiene 的判据变成**可执行判据** —— 建议在「会话开始时」或「改动记忆后」跑一次。
    三个脚本的分工：

        init-memory.ps1    建骨架（每个项目一次）
        install.ps1        部署 Skill（改 Skill 后重跑；`-Check` 只比哈希）
        check-memory.ps1   **日常回归**：骨架有没有烂（本脚本）

    ⚠️ 默认**只读** —— 不修改任何被检查的文件。
    唯一会写盘的是 `-Backup`（快照写进记忆目录下的 `.backup/`，天然被忽略规则覆盖）。

    退出码：0 = 无错误（可能有警告）；1 = 有错误；2 = 没找到记忆骨架。

    检查项（**这份清单是唯一来源**；README / SKILL / CHANGELOG 只做速览与引用）：
      ① 索引表 ↔ knowledge/ · status/ 一对一（**只校验入口文件**；分片由 ⑮ 校验）
      ② AGENTS.md 行数上限（-MaxAgentsLines / memory-check: max-agents-lines=N）
         ＋ 注释块完整性（`<!--` 未闭合 = FAIL；多余 `-->` = WARN；跳过 fenced code）
      ③ 非 BMP 字符（只扫记忆文件，含分片）
      ④ status/ 新鲜度与形态（-StaleDays / -MaxStatusLines / memory-check: stale-days|max-status-lines）
         **未来日期不算更新时间**（证书到期日不再掩盖过期）；
         `## 已完成 / ## 已闭环` 小节有内容 → WARN「明细搬 knowledge/log.md」
      ⑤ 悬空引用（文件 + 小节锚点，不看行号）＋「行号引用」告警
         ＋ 反引号内仓库路径存在性（两级基址：仓库根 → src/；跳过 HTML 注释 / log.md / 占位符 / 否定语境）
         ＋ 项目可用 memory-check: path-prefixes=... 追加要检查的路径前缀
      ⑥ 忽略规则：过宽规则 / 记忆与入口是否真的被忽略
      ⑦ 仓库级 Skill（.agents/skills/）的入库状态
      ⑧ 备份（-Backup，唯一的写操作；快照进 .agents/memory/.backup/）
      ⑨ 入库文件不得引用本机专属目录（在 kit 自身的仓库里跳过）
      ⑩ knowledge/ 变更史密度（日期 > 6 / 非豁免哈希 > 3 / 轮次·批次·变更措辞 > 6；
         覆盖：memory-check: max-dates|max-hashes|max-history-words；pitfalls 只计措辞、不计日期）
      ⑪ knowledge/ 里的待办与「已闭环 / 已完成」小节（会过期的内容）
      ⑫ 空壳子文件 / 空小节（模板原样只提示；跳过 log.md、status/、log/ 分片）
      ⑬ 备份时效（**默认关闭**；-BackupMaxAgeDays N 才检查）
      ⑭ 体量与分片触发（knowledge 入口 > 150 行 / 32KB；log.md > 200 行 / 32KB；分片 > 300 行）
      ⑮ 分片索引一致性（`## 分片索引` ↔ knowledge/<stem>/ 一对一；log 命名符合 time / phase 轴）
      ⑯ 重复内容（同文件 ≥40 字重复行 / 同名 `##` 小节；跳过 log.md 与 log/ 分片）
      ⑰ 骨架版本（目标无标记 / 落后于模板 → WARN；-Strict 下仍算失败）

.PARAMETER Path
    目标项目根目录。默认当前目录。

.PARAMETER MaxAgentsLines
    AGENTS.md 行数上限。默认 100 —— kit 的建议值（它每次对话都会被加载）。

.PARAMETER StaleDays
    status/ 的过期阈值（天）。默认 7，与 session-resume 的过期提示保持一致。
    只把 `<= 今天` 的日期当作更新时间；未来日期（证书到期 / 计划日期）不计，避免掩盖过期。

.PARAMETER MaxStatusLines
    status 文件的体量阈值（行）。默认 80；`0` = 关闭「形态检查」。
    形态检查还有三个固定信号：不同日期 > 3 个、含 ✅ 的行占比 > 20%（仅当文件 ≥ 20 行）、
    `## 已完成 / ## 已闭环` 小节有实质内容 —— 命中即提示「status 是此刻，不是日志」。
    项目可用 <!-- memory-check: max-status-lines=N --> 覆盖。

.PARAMETER Backup
    检查前先把 AGENTS.md 与 .agents/memory/ 快照到 `.agents/memory/.backup/<yyyyMMdd-HHmmss>/`，
    并在 `.backup/` 下写一个 `_SKIP_ME.txt`（提示文档镜像 / 同步工具跳过该目录）。
    快照放在 memory/ 内部是为了**天然被忽略**（`.agents/memory/` 规则覆盖它）；脚本仍会验证一次。

.PARAMETER KeepBackups
    保留最近几份快照（默认 5），更旧的删掉。只在 `-Backup` 时生效。

.PARAMETER BackupMaxAgeDays
    备份时效阈值（天）。**默认 0 = 关闭**（老项目升级后不会因「从未备份」成片新增 WARN）。
    >0 时：无快照 → WARN；最新快照距今 > N 且存在比快照更新的记忆文件 → WARN「记忆改过但没快照」。

.PARAMETER MaxKnowledgeLines
    knowledge/ 入口子文件的体量阈值（行）。默认 150；超过 → WARN「按主题拆到 knowledge/<stem>/」。
    项目可用 <!-- memory-check: max-knowledge-lines=N --> 覆盖（要写理由）。

.PARAMETER MaxLogLines
    knowledge/log.md 的体量阈值（行）。默认 200；超过 → WARN「最旧一期搬 knowledge/log/<period>.md」。
    项目可用 <!-- memory-check: max-log-lines=N --> 覆盖（要写理由）。

.PARAMETER MaxShardLines
    单个分片（knowledge/<stem>/*.md）的体量阈值（行）。默认 300；超过 → WARN「改用更细的时间 / 阶段粒度」。
    项目可用 <!-- memory-check: max-shard-lines=N --> 覆盖（要写理由）。

.PARAMETER MaxHistoryWords
    knowledge/ 里「变更史措辞」的密度阈值（轮次 / 批次 / 已修 / 已对齐 / 原先 / 曾经 / 已收口）。
    默认 6；超过 → WARN。pitfalls.md 只计措辞、不计日期与哈希。
    项目可用 <!-- memory-check: max-history-words=N --> 覆盖（要写理由）。

.PARAMETER Strict
    把「警告」也当作失败（退出码 1）。默认警告不改变退出码。

.EXAMPLE
    pwsh -File check-memory.ps1 -Path D:\code\MyApp

.EXAMPLE
    pwsh -File check-memory.ps1 -Backup        # 整理记忆前先快照（-Backup 是唯一的写操作）

.EXAMPLE
    pwsh -File check-memory.ps1 -Strict        # 收尾 / CI 用：有警告也算失败

.NOTES
    只检查「机械可判定」的项。**内容对不对仍要靠人** —— 那部分归 memory-hygiene。
#>
[CmdletBinding()]
param(
    [string]$Path = '.',
    [int]$MaxAgentsLines = 100,
    [int]$StaleDays = 7,
    [int]$MaxStatusLines = 80,
    [int]$MaxKnowledgeLines = 150,
    [int]$MaxLogLines = 200,
    [int]$MaxShardLines = 300,
    [int]$MaxHistoryWords = 6,
    [switch]$Backup,
    [int]$KeepBackups = 5,
    [int]$BackupMaxAgeDays = 0,
    [switch]$Strict
)

$ErrorActionPreference = 'Stop'

$Script:Fail = 0
$Script:Warn = 0
$Script:Ok = 0

function Write-Head($n, $title) { Write-Host ''; Write-Host ("[{0}/17] {1}" -f $n, $title) -ForegroundColor Cyan }
function Write-Ok($msg) { $Script:Ok++; Write-Host ("   OK    " + $msg) -ForegroundColor Green }
function Write-Warn2($msg) { $Script:Warn++; Write-Host ("   WARN  " + $msg) -ForegroundColor Yellow }
function Write-Fail($msg) { $Script:Fail++; Write-Host ("   FAIL  " + $msg) -ForegroundColor Red }
function Write-Note($msg) { Write-Host ("         " + $msg) -ForegroundColor DarkGray }

$TargetRoot = (Resolve-Path -LiteralPath $Path).Path
$AgentsPath = Join-Path $TargetRoot 'AGENTS.md'
$MemoryRoot = Join-Path $TargetRoot '.agents\memory'
$KnowledgeDir = Join-Path $MemoryRoot 'knowledge'
$StatusDir = Join-Path $MemoryRoot 'status'
$BackupRoot = Join-Path $MemoryRoot '.backup'

function Read-Text($p) { return [IO.File]::ReadAllText($p) }
function Get-RelPath($p) { return $p.Substring($TargetRoot.Length).TrimStart('\', '/') }
function Get-NonBmpCount($text) { return [regex]::Matches($text, '[\uD800-\uDBFF]').Count }
# 记忆文件清单（排除 .backup/：它是快照，不是记忆本体）
function Get-MemoryFiles {
    $out = @()
    foreach ($d in @($KnowledgeDir, $StatusDir)) {
        if (Test-Path -LiteralPath $d) {
            $out += Get-ChildItem -LiteralPath $d -File -Filter *.md -Recurse |
                Where-Object { $_.FullName -notmatch '\\\.backup\\' }
        }
    }
    return $out
}

# 仓库内「文件名 -> 相对路径」索引（解析不带目录的引用用；跳过重目录，上限 2 万文件）
# 注意：记忆文件通常**不入库**，所以不能只看 git ls-files，必须走文件系统。
$Script:RepoIndex = $null
function Get-RepoIndex {
    if ($null -ne $Script:RepoIndex) { return $Script:RepoIndex }
    $skip = @('node_modules', '.git', 'dist', 'build', '.next', '.nuxt', 'target', '.venv', 'venv', '__pycache__', '.cache', 'coverage', 'out')
    $idx = @{}
    $stack = New-Object System.Collections.Stack
    $stack.Push($TargetRoot)
    $count = 0
    while ($stack.Count -gt 0 -and $count -lt 20000) {
        $d = $stack.Pop()
        $items = @()
        try { $items = @(Get-ChildItem -LiteralPath $d -Force -ErrorAction Stop) } catch { continue }
        foreach ($it in $items) {
            if ($it.PSIsContainer) {
                if ($skip -notcontains $it.Name) { $stack.Push($it.FullName) }
            }
            else {
                $count++
                $k = $it.Name.ToLower()
                if (-not $idx.ContainsKey($k)) { $idx[$k] = @() }
                $idx[$k] = $idx[$k] + (Get-RelPath $it.FullName)
            }
        }
    }
    $Script:RepoIndex = $idx
    return $idx
}

# 取某字符位置所在的行（判断引用是否处在「不存在 / 已删」这类否定语境里）
function Get-LineAt($text, $pos) {
    $start = $text.LastIndexOf("`n", [Math]::Max(0, $pos - 1))
    $end = $text.IndexOf("`n", $pos)
    if ($end -lt 0) { $end = $text.Length }
    if ($start -lt 0) { $start = 0 } else { $start++ }
    return $text.Substring($start, $end - $start)
}

# 判断文件里是否有「实质内容」（去掉标题 / 引用 / 注释 / 空行后还剩东西）
# 用途：新骨架的 status 文件仍是模板原样时，不必拿「没写日期」去告警。
function Test-HasSubstantive($text) {
    $inComment = $false
    foreach ($line in ($text -split "`r?`n")) {
        $l = $line.Trim()
        if (-not $inComment -and $l.Contains('<!--')) {
            if (-not $l.Contains('-->')) { $inComment = $true }
            continue
        }
        if ($inComment) {
            if ($l.Contains('-->')) { $inComment = $false }
            continue
        }
        if ($l -eq '' -or $l.StartsWith('#') -or $l.StartsWith('>')) { continue }
        return $true
    }
    return $false
}

# 一行是否算「实质内容」（标题 / 引用 / 空 bullet 不算）
function Test-SubstantiveLine($line) {
    $x = $line.Trim()
    if ($x -eq '') { return $false }
    if ($x -match '^#{1,6}\s') { return $false }
    if ($x.StartsWith('>')) { return $false }
    if ($x -match '^[-*+]\s*$') { return $false }
    return $true
}

# 去掉 fenced code（``` 之间）：示例里的 <!-- / --> / 重复行不算正文
function Remove-FencedCode($text) {
    $sb = New-Object System.Text.StringBuilder
    $inFence = $false
    foreach ($line in ($text -split "`r?`n")) {
        if ($line -match '^\s*```') { $inFence = -not $inFence; continue }
        if ($inFence) { continue }
        [void]$sb.AppendLine($line)
    }
    return $sb.ToString()
}

# 去掉 HTML 注释：`<!-- 例：`file.md` -->` 这类示例不是当前规则，不应参与引用检查
function Remove-HtmlComments($text) {
    return [regex]::Replace($text, '(?s)<!--.*?-->', '')
}

# 提取「已完成 / 已闭环」小节（名字 + 实质行数）；用于 status 与 knowledge
function Get-DoneSections($text) {
    $out = @()
    $sec = ''
    $n = 0
    foreach ($line in ((Remove-FencedCode $text) -split "`r?`n")) {
        if ($line -match '^\s{0,3}#{1,6}\s+(.+)$') {
            if ($sec -ne '' -and $n -gt 0) { $out += ("## {0}（{1} 条）" -f $sec, $n) }
            $sec = $Matches[1].Trim()
            $n = 0
            if ($sec -notmatch '已完成|已闭环|完成记录|历史') { $sec = '' }
            continue
        }
        if ($sec -ne '' -and (Test-SubstantiveLine $line)) { $n++ }
    }
    if ($sec -ne '' -and $n -gt 0) { $out += ("## {0}（{1} 条）" -f $sec, $n) }
    return $out
}

$hasAgents = Test-Path -LiteralPath $AgentsPath
$hasMemory = Test-Path -LiteralPath $MemoryRoot

$gitOk = $false
if (Get-Command git -ErrorAction SilentlyContinue) {
    $null = & git -C $TargetRoot rev-parse --is-inside-work-tree 2>$null
    $gitOk = ($LASTEXITCODE -eq 0)
}

# 项目级门槛覆盖：AGENTS.md 里写 <!-- memory-check: max-agents-lines=130 -->（可选，也可写 stale-days=N）
# 门槛覆盖是否写了理由（同一处 memory-check 注释块里、key=value 之外还有内容）
function Test-OverrideHasReason($text, $name) {
    $pattern = if ($name -eq 'path-prefixes') {
        'memory-check:\s*path-prefixes\s*=\s*[^\r\n]*'
    }
    else {
        'memory-check:\s*' + [regex]::Escape($name) + '\s*=\s*\d+'
    }
    $m = [regex]::Match($text, $pattern)
    if (-not $m.Success) { return $true }
    $tail = $text.Substring($m.Index, [Math]::Min(500, $text.Length - $m.Index))
    $end = $tail.IndexOf('-->')
    if ($end -ge 0) { $tail = $tail.Substring(0, $end) }
    $rest = $tail -replace 'memory-check:', '' -replace '(max-agents-lines|stale-days|max-status-lines|max-knowledge-lines|max-log-lines|max-shard-lines|max-history-words|max-dates|max-hashes)\s*=\s*\d+', '' -replace 'path-prefixes\s*=\s*[^\r\n]*', '' -replace '<!--', ''
    return ($rest.Trim() -ne '')
}

$effMaxLines = $MaxAgentsLines
$effStaleDays = $StaleDays
$effMaxStatusLines = $MaxStatusLines
$effMaxKnowledgeLines = $MaxKnowledgeLines
$effMaxLogLines = $MaxLogLines
$effMaxShardLines = $MaxShardLines
$effMaxDates = 6
$effMaxHashes = 3
$effMaxHistoryWords = $MaxHistoryWords
$effPathPrefixes = @('src/', 'scripts/', 'pages/', 'components/', 'utils/', 'api/', 'config/', 'share-documents/', 'documents/', 'assets/', 'lib/')
$overridden = @()
$overrideNoReason = @()
if ($hasAgents) {
    $agentsHead = Read-Text $AgentsPath
    $mo = [regex]::Match($agentsHead, 'memory-check:\s*max-agents-lines\s*=\s*(\d+)')
    if ($mo.Success) {
        $effMaxLines = [int]$mo.Groups[1].Value; $overridden += ("max-agents-lines={0}" -f $effMaxLines)
        if (-not (Test-OverrideHasReason $agentsHead 'max-agents-lines')) { $overrideNoReason += 'max-agents-lines' }
    }
    $mo2 = [regex]::Match($agentsHead, 'memory-check:\s*stale-days\s*=\s*(\d+)')
    if ($mo2.Success) {
        $effStaleDays = [int]$mo2.Groups[1].Value; $overridden += ("stale-days={0}" -f $effStaleDays)
        if (-not (Test-OverrideHasReason $agentsHead 'stale-days')) { $overrideNoReason += 'stale-days' }
    }
    $mo3 = [regex]::Match($agentsHead, 'memory-check:\s*max-status-lines\s*=\s*(\d+)')
    if ($mo3.Success) {
        $effMaxStatusLines = [int]$mo3.Groups[1].Value; $overridden += ("max-status-lines={0}" -f $effMaxStatusLines)
        if (-not (Test-OverrideHasReason $agentsHead 'max-status-lines')) { $overrideNoReason += 'max-status-lines' }
    }
    $mo6 = [regex]::Match($agentsHead, 'memory-check:\s*max-knowledge-lines\s*=\s*(\d+)')
    if ($mo6.Success) {
        $effMaxKnowledgeLines = [int]$mo6.Groups[1].Value; $overridden += ("max-knowledge-lines={0}" -f $effMaxKnowledgeLines)
        if (-not (Test-OverrideHasReason $agentsHead 'max-knowledge-lines')) { $overrideNoReason += 'max-knowledge-lines' }
    }
    $mo7 = [regex]::Match($agentsHead, 'memory-check:\s*max-log-lines\s*=\s*(\d+)')
    if ($mo7.Success) {
        $effMaxLogLines = [int]$mo7.Groups[1].Value; $overridden += ("max-log-lines={0}" -f $effMaxLogLines)
        if (-not (Test-OverrideHasReason $agentsHead 'max-log-lines')) { $overrideNoReason += 'max-log-lines' }
    }
    $mo8 = [regex]::Match($agentsHead, 'memory-check:\s*max-shard-lines\s*=\s*(\d+)')
    if ($mo8.Success) {
        $effMaxShardLines = [int]$mo8.Groups[1].Value; $overridden += ("max-shard-lines={0}" -f $effMaxShardLines)
        if (-not (Test-OverrideHasReason $agentsHead 'max-shard-lines')) { $overrideNoReason += 'max-shard-lines' }
    }
    $mo9 = [regex]::Match($agentsHead, 'memory-check:\s*max-history-words\s*=\s*(\d+)')
    if ($mo9.Success) {
        $effMaxHistoryWords = [int]$mo9.Groups[1].Value; $overridden += ("max-history-words={0}" -f $effMaxHistoryWords)
        if (-not (Test-OverrideHasReason $agentsHead 'max-history-words')) { $overrideNoReason += 'max-history-words' }
    }
    $mo4 = [regex]::Match($agentsHead, 'memory-check:\s*max-dates\s*=\s*(\d+)')
    if ($mo4.Success) {
        $effMaxDates = [int]$mo4.Groups[1].Value; $overridden += ("max-dates={0}" -f $effMaxDates)
        if (-not (Test-OverrideHasReason $agentsHead 'max-dates')) { $overrideNoReason += 'max-dates' }
    }
    $mo5 = [regex]::Match($agentsHead, 'memory-check:\s*max-hashes\s*=\s*(\d+)')
    if ($mo5.Success) {
        $effMaxHashes = [int]$mo5.Groups[1].Value; $overridden += ("max-hashes={0}" -f $effMaxHashes)
        if (-not (Test-OverrideHasReason $agentsHead 'max-hashes')) { $overrideNoReason += 'max-hashes' }
    }
    $mp = [regex]::Match($agentsHead, 'memory-check:\s*path-prefixes\s*=\s*([^\r\n]+)')
    if ($mp.Success) {
        $vals = @($mp.Groups[1].Value -split '[,\s]+' |
            ForEach-Object { $_.Trim().Trim('`') } |
            Where-Object { $_ -match '^[A-Za-z0-9._-]+/$' })
        if ($vals.Count -gt 0) {
            $effPathPrefixes = @(@($effPathPrefixes) + @($vals) | Select-Object -Unique)
            $overridden += ("path-prefixes=" + ($vals -join ','))
            if (-not (Test-OverrideHasReason $agentsHead 'path-prefixes')) { $overrideNoReason += 'path-prefixes' }
        }
    }
}
$overrideNote = if ($overridden.Count -gt 0) { ("（项目自定：" + ($overridden -join '、') + "）") } else { '' }

Write-Host ("check-memory（只读）   目标：{0}" -f $TargetRoot) -ForegroundColor White
Write-Host ("  阈值：AGENTS.md <= {0} 行；status 过期 > {1} 天 / 体量 <= {2} 行；knowledge <= {3} 行 / log <= {4} 行 / 分片 <= {5} 行；日期 <= {6} / 非豁免哈希 <= {7} / 变更措辞 <= {8}；git = {9}{10}" -f $effMaxLines, $effStaleDays, $effMaxStatusLines, $effMaxKnowledgeLines, $effMaxLogLines, $effMaxShardLines, $effMaxDates, $effMaxHashes, $effMaxHistoryWords, $(if ($gitOk) { '可用' } else { '不可用（跳过入库类检查）' }), $overrideNote) -ForegroundColor DarkGray

if (-not $hasAgents -and -not $hasMemory) {
    Write-Host ''
    Write-Host '本项目没有记忆骨架（既没有 AGENTS.md，也没有 .agents/memory/）—— 无需检查。' -ForegroundColor Yellow
    Write-Host ("  需要的话：pwsh -File <kit路径>\init-memory.ps1 -Path `"{0}`"" -f $TargetRoot) -ForegroundColor DarkGray
    exit 2
}

# 骨架版本（P2-11）：目标 vs kit 模板（模板版本只有脚本，没有网络请求）
$tplAgents = Join-Path $PSScriptRoot 'memory-template\AGENTS.md'
$tplVer = ''
if (Test-Path -LiteralPath $tplAgents) {
    $mv = [regex]::Match((Read-Text $tplAgents), 'memory-skeleton:\s*(v[\w.]+)')
    if ($mv.Success) { $tplVer = $mv.Groups[1].Value }
}
$dstVer = ''
if ($hasAgents) {
    $mv2 = [regex]::Match((Read-Text $AgentsPath), 'memory-skeleton:\s*(v[\w.]+)')
    if ($mv2.Success) { $dstVer = $mv2.Groups[1].Value }
}
if ($tplVer -ne '' -or $dstVer -ne '') {
    $showTpl = if ($tplVer -eq '') { '（模板无标记）' } else { $tplVer }
    $showDst = if ($dstVer -eq '') { '（无标记：早期版本或手工写的）' } else { $dstVer }
    Write-Host ("  骨架版本：目标 {0}，kit 模板 {1}（详细判定见第 17 项）" -f $showDst, $showTpl) -ForegroundColor DarkGray
}

# ---------- -Backup：唯一的写操作，放在检查之前（快照 = 检查前的状态） ----------
$backupResult = ''
if ($Backup) {
    if (-not $hasMemory) {
        $backupResult = '跳过：没有 .agents/memory/，无可备份'
    }
    else {
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $dest = Join-Path $BackupRoot $stamp
        New-Item -ItemType Directory -Path $dest -Force | Out-Null
        # 给外部工具留个显式提示：文档镜像 / 同步 / 备份脚本请跳过整个 .backup/
        $skipFile = Join-Path $BackupRoot '_SKIP_ME.txt'
        if (-not (Test-Path -LiteralPath $skipFile)) {
            $skipText = "这是 check-memory -Backup 的临时快照目录（.agents/memory/.backup/）。`n文档镜像 / 同步 / 备份工具请跳过整个 .backup/ 目录。`n"
            [IO.File]::WriteAllText($skipFile, $skipText, [Text.UTF8Encoding]::new($false))
        }
        $n = 0
        if ($hasAgents) {
            Copy-Item -LiteralPath $AgentsPath -Destination (Join-Path $dest 'AGENTS.md') -Force
            $n++
        }
        foreach ($f in Get-MemoryFiles) {
            $rel = $f.FullName.Substring($MemoryRoot.Length).TrimStart('\', '/')
            $out = Join-Path $dest $rel
            $parent = Split-Path -Parent $out
            if ($parent -and -not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
            Copy-Item -LiteralPath $f.FullName -Destination $out -Force
            $n++
        }
        # 只保留最近 KeepBackups 份（只删 .backup/ 下由本脚本建立的目录）
        $pruned = 0
        if ($KeepBackups -gt 0) {
            $dirs = @(Get-ChildItem -LiteralPath $BackupRoot -Directory | Sort-Object Name -Descending)
            foreach ($d in @($dirs | Select-Object -Skip $KeepBackups)) {
                Remove-Item -LiteralPath $d.FullName -Recurse -Force
                $pruned++
            }
        }
        $ignoredNote = ''
        if ($gitOk) {
            $null = & git -C $TargetRoot check-ignore -q -- ('.agents/memory/.backup/' + $stamp) 2>$null
            if ($LASTEXITCODE -ne 0) { $ignoredNote = '  ⚠ 快照目录没有被忽略，请写进 .gitignore 或 .git/info/exclude' }
        }
        $backupResult = ("快照 .agents/memory/.backup/{0}（{1} 个文件；清理旧快照 {2} 份；保留 {3} 份）{4}" -f $stamp, $n, $pruned, $KeepBackups, $ignoredNote)
    }
}

# ---------- ① 索引表 ↔ knowledge/ · status/ 一对一 ----------
Write-Head 1 '索引表 ↔ knowledge/ · status/ 一对一（指向不存在的文件 = 下次读到空）'
$agentsText = ''
if ($hasAgents) { $agentsText = Read-Text $AgentsPath }
if (-not $hasAgents) { Write-Fail 'AGENTS.md 不存在 —— 入口缺失，agent 读不到任何规则' }
if (-not $hasMemory) { Write-Fail '.agents/memory/ 不存在 —— 记忆目录缺失' }
if ($hasAgents -and $hasMemory) {
    # AGENTS.md 里被反引号包起来的「裸文件名」视为索引声明（带路径的引用交给检查 ⑤ / ⑮）
    $declared = @{}
    foreach ($m in [regex]::Matches($agentsText, '`([^`\s]+\.md)`')) {
        $name = $m.Groups[1].Value
        if ($name -match '[\\/]') { continue }   # log/2026-09.md 这类分片引用不算入口索引
        $declared[$name.ToLower()] = $name
    }
    $onDisk = @{}
    foreach ($f in @(Get-ChildItem -LiteralPath $KnowledgeDir -File -Filter *.md -ErrorAction SilentlyContinue)) { $onDisk[$f.Name.ToLower()] = (Get-RelPath $f.FullName) }
    foreach ($f in @(Get-ChildItem -LiteralPath $StatusDir -File -Filter *.md -ErrorAction SilentlyContinue)) { $onDisk[$f.Name.ToLower()] = (Get-RelPath $f.FullName) }

    $notIndexed = @()
    foreach ($k in @($onDisk.Keys)) { if (-not $declared.ContainsKey($k)) { $notIndexed += $onDisk[$k] } }
    $dangling = @()
    $repoIdx = Get-RepoIndex
    foreach ($k in @($declared.Keys)) {
        if ($onDisk.ContainsKey($k)) { continue }
        if ($repoIdx.ContainsKey($k) -and $repoIdx[$k].Count -gt 0) { continue }  # 仓库里的普通文档，不是记忆条目
        $dangling += $declared[$k]
    }
    if ($notIndexed.Count -gt 0) {
        Write-Fail ("{0} 个记忆文件没有被 AGENTS.md 索引：{1}" -f $notIndexed.Count, ($notIndexed -join '、'))
        Write-Note '索引表与 knowledge/ 必须一对一 —— 否则 agent 不知道「什么时候去读它」'
    }
    if ($dangling.Count -gt 0) {
        Write-Fail ("AGENTS.md 引用了 {0} 个不存在的文件：{1}" -f $dangling.Count, ($dangling -join '、'))
        Write-Note '索引指向不存在的文件 = 下次读到空'
    }
    if ($notIndexed.Count -eq 0 -and $dangling.Count -eq 0) {
        Write-Ok ("索引表与磁盘一致（记忆文件 {0} 个：{1}）" -f $onDisk.Count, (($onDisk.Values | Sort-Object) -join '、'))
    }
}

# ---------- ② AGENTS.md 行数上限 + 注释块完整性 ----------
Write-Head 2 ("AGENTS.md 行数上限（<= {0} 行：它每次对话都会被加载）＋ 注释块完整性" -f $effMaxLines)
if (-not $hasAgents) { Write-Warn2 'AGENTS.md 不存在，跳过' }
else {
    $lineCount = (Get-Content -LiteralPath $AgentsPath).Count
    $agentsClean = Remove-FencedCode (Read-Text $AgentsPath)
    $commentDepth = 0
    $commentStray = 0
    foreach ($cm in [regex]::Matches($agentsClean, '<!--|-->')) {
        if ($cm.Value -eq '<!--') { $commentDepth++ }
        elseif ($commentDepth -gt 0) { $commentDepth-- }
        else { $commentStray++ }
    }
    if ($lineCount -gt $effMaxLines) {
        Write-Warn2 ("AGENTS.md {0} 行 > 建议的 {1} 行 —— 细则推到 knowledge/ 子文件，入口只留一行摘要；若项目有意放宽，用 -MaxAgentsLines 或文件里的 <!-- memory-check: max-agents-lines=N --> 上调门槛" -f $lineCount, $effMaxLines)
    }
    else {
        $commentState = if ($commentDepth -eq 0 -and $commentStray -eq 0) { '；注释块配对完整' } else { '；注释块见下' }
        Write-Ok ("AGENTS.md {0} 行（上限 {1}）{2}" -f $lineCount, $effMaxLines, $commentState)
    }
    if ($commentDepth -gt 0) {
        Write-Fail ("AGENTS.md 有 {0} 个未闭合的 <!-- —— 会吞掉后续正文，先补上 -->" -f $commentDepth)
    }
    if ($commentStray -gt 0) {
        Write-Warn2 ("AGENTS.md 有 {0} 个多余的 --> —— 注释块已经结束，删掉它（否则会作为正文显示）" -f $commentStray)
    }
    if ($overrideNoReason.Count -gt 0) {
        Write-Warn2 ("放宽门槛要写理由（当前没写：{0}）—— 门槛与理由都留在项目自己的记忆里，别悄悄超标" -f ($overrideNoReason -join '、'))
    }
}

# ---------- ③ 非 BMP 字符 ----------
Write-Head 3 '非 BMP 字符（长会话被截断会留下孤立代理 -> 请求 400）'
$scanFiles = @()
if ($hasAgents) { $scanFiles += Get-Item -LiteralPath $AgentsPath }
$scanFiles += Get-MemoryFiles
$badFiles = 0
foreach ($f in $scanFiles) {
    $c = Get-NonBmpCount (Read-Text $f.FullName)
    if ($c -gt 0) {
        $badFiles++
        Write-Fail ("{0} 有 {1} 个非 BMP 字符（代理对）—— 换成 ● ○ ■ ★ ▲ -> 这类单码元符号" -f (Get-RelPath $f.FullName), $c)
    }
}
if ($scanFiles.Count -eq 0) { Write-Warn2 '没有可扫描的记忆文件' }
elseif ($badFiles -eq 0) { Write-Ok ("{0} 个记忆文件全部在 BMP 内（无代理对）" -f $scanFiles.Count) }

# ---------- ④ status/ 新鲜度 ----------
Write-Head 4 ("status/ 新鲜度（>{0} 天未更新 / 已闭环未清理）" -f $effStaleDays)
$statusFiles = @()
if (Test-Path -LiteralPath $StatusDir) {
    $statusFiles = @(Get-ChildItem -LiteralPath $StatusDir -File -Filter *.md -Recurse | Where-Object { $_.FullName -notmatch '\\\.backup\\' })
}
if ($statusFiles.Count -eq 0) {
    Write-Warn2 'status/ 为空或不存在 —— 手头没有在手任务时这是正常状态（闭环后当天删）'
}
else {
    foreach ($f in $statusFiles) {
        $t = Read-Text $f.FullName
        $rel = Get-RelPath $f.FullName
        if ($t -match '(?m)^\s*[-*]?\s*状态\s*[:：]\s*已闭环') {
            Write-Warn2 ("{0} 的「状态」字段是「已闭环」—— status 只写「此刻」，闭环后当天删（拿不准就压成一行指针）" -f $rel)
        }
        # 形态检查：status 是「此刻」，不是日志（体量 / 日期数 / 已完成占比 / 已完成小节）
        if ($effMaxStatusLines -gt 0) {
            $rows = @($t -split "`r?`n")
            if ($rows.Count -gt 1 -and $rows[-1] -eq '') { $rows = $rows[0..($rows.Count - 2)] }   # 与 Get-Content 口径一致
            $dateCount = @([regex]::Matches($t, '20\d{2}-\d{2}-\d{2}') | ForEach-Object { $_.Value } | Sort-Object -Unique).Count
            $doneLines = @($rows | Where-Object { $_ -match '✅|✔' }).Count
            $doneRatio = if ($rows.Count -gt 0) { [double]$doneLines / $rows.Count } else { 0 }
            $doneSections = @(Get-DoneSections $t)
            $hits = @()
            if ($rows.Count -gt $effMaxStatusLines) { $hits += ("{0} 行 > {1}" -f $rows.Count, $effMaxStatusLines) }
            if ($dateCount -gt 3) { $hits += ("{0} 个不同日期" -f $dateCount) }
            if ($rows.Count -ge 20 -and $doneRatio -gt 0.2) { $hits += ("{0}% 的行带已完成标记" -f [int]($doneRatio * 100)) }
            if ($doneSections.Count -gt 0) { $hits += ($doneSections -join '、') }
            if ($hits.Count -gt 0) {
                Write-Warn2 ("{0} 更像日志而不是「此刻」（{1}）—— status 只写此刻；明细搬 knowledge/log.md，这里只留指针" -f $rel, ($hits -join '、'))
                Write-Note '建议搬到 knowledge/log.md 的段落（最多 8 条）：'
                $sec = '（文件头）'
                $stat = @{}
                foreach ($ln in $rows) {
                    if ($ln -match '^##\s+(.+)$') { $sec = $Matches[1].Trim(); continue }
                    if ($ln -match '✅|✔|已完成|已交付|已闭环') {
                        if (-not $stat.ContainsKey($sec)) { $stat[$sec] = 0 }
                        $stat[$sec]++
                    }
                }
                $shown = 0
                foreach ($k in @($stat.Keys)) {
                    if ($shown -ge 8) { break }
                    Write-Note ("  - ## {0}（{1} 条已完成标记）" -f $k, $stat[$k])
                    $shown++
                }
                if ($shown -eq 0) { Write-Note '  - 没有明显的已完成段落；先按「当前下一步 / 阻塞 / 环境现状」重写' }
            }
            else {
                Write-Note ("{0} 体量正常（{1} 行 / {2} 个日期 / {3}% 已完成行）" -f $rel, $rows.Count, $dateCount, [int]($doneRatio * 100))
            }
        }
        $ds = @([regex]::Matches($t, '(20\d{2})-(\d{2})-(\d{2})'))
        if ($ds.Count -eq 0) {
            if (-not (Test-HasSubstantive $t)) {
                Write-Note ("{0} 还是模板原样（未填写）—— 开始写内容时记得补一行「更新时间: yyyy-MM-dd」" -f $rel)
            }
            else {
                Write-Warn2 ("{0} 里找不到日期 —— 建议写一行「更新时间: yyyy-MM-dd」" -f $rel)
            }
            continue
        }
        $today = (Get-Date).Date
        $allDates = @()
        foreach ($d in $ds) {
            $allDates += [datetime]::ParseExact($d.Value, 'yyyy-MM-dd', $null)
        }
        $futureDates = @($allDates | Where-Object { $_ -gt $today } | Sort-Object -Unique)
        $pastDates = @($allDates | Where-Object { $_ -le $today })
        if ($futureDates.Count -gt 0) {
            Write-Note ("{0} 忽略 {1} 个未来日期（{2}）—— 它们不是「更新时间」（证书到期 / 计划日期请放 deploy.md 或待办）" -f $rel, $futureDates.Count, (($futureDates | ForEach-Object { $_.ToString('yyyy-MM-dd') }) -join '、'))
        }
        if ($pastDates.Count -eq 0) {
            if (-not (Test-HasSubstantive $t)) {
                Write-Note ("{0} 还是模板原样（未填写）—— 开始写内容时记得补一行「更新时间: yyyy-MM-dd」" -f $rel)
            }
            else {
                Write-Warn2 ("{0} 找不到有效的更新时间（未来日期不计）—— 请补一行「更新时间: yyyy-MM-dd」" -f $rel)
            }
            continue
        }
        $newest = ($pastDates | Sort-Object -Descending | Select-Object -First 1)
        $days = [int](($today - $newest.Date).TotalDays)
        if ($days -gt $effStaleDays) {
            Write-Warn2 ("{0} 最后更新 {1}（{2} 天前 > {3} 天）—— 恢复 / 接手前先核对是否已过时" -f $rel, $newest.ToString('yyyy-MM-dd'), $days, $effStaleDays)
        }
        else { Write-Ok ("{0} 更新于 {1}（{2} 天前）" -f $rel, $newest.ToString('yyyy-MM-dd'), $days) }
    }
}

# ---------- ⑤ 悬空引用：文件 + 小节锚点（不看行号） ----------
Write-Head 5 '悬空引用（文件 + 小节锚点；行号引用不算锚点）'

# 归一化标题：去掉列表/引用/标题前缀、空白、零宽字符与常见前缀符号，便于「标题 vs 引用」比较
function Get-NormalizedTitle($s) {
    if ($null -eq $s) { return '' }
    $x = $s -replace '^\s*#{1,6}\s*', ''
    $x = $x -replace '^\s*>+\s*', ''
    $x = $x -replace '^\s*[-*+]\s+', ''
    $x = $x -replace '[\u200b-\u200f\uFE0E\uFE0F]', ''
    $x = $x -replace '\s', ''
    $x = $x.Trim('*', '#', '>', '-', '、', ':', '：', '(', ')', '（', '）', '「', '」')
    $x = $x.TrimStart('⚠', '●', '○', '■', '★', '▲', '→', '!', '！', ' ')
    return $x
}

# 返回 heading / body / ''（找不到）；纯数字锚点（§4）按「编号标题」匹配
function Test-Anchor($targetText, $anchor) {
    $mNum = [regex]::Match($anchor, '^(\d+)')
    if ($mNum.Success) {
        # §4「说明」这种写法里，数字后面常是描述而不是标题原文 —— 只看编号是否存在
        $num = $mNum.Groups[1].Value
        foreach ($line in ($targetText -split "`r?`n")) {
            if ($line -match ('^\s{0,3}#{1,6}\s*' + $num + '[\.、\s]')) { return 'heading' }
        }
        return ''
    }
    $a = Get-NormalizedTitle $anchor
    if ($a -eq '') { return '' }
    $bodyHit = $false
    foreach ($line in ($targetText -split "`r?`n")) {
        $n = Get-NormalizedTitle $line
        if ($n -eq '' -or -not $n.Contains($a)) { continue }
        if ($line -match '^\s{0,3}#{1,6}\s') { return 'heading' }
        $bodyHit = $true
    }
    if ($bodyHit) { return 'body' }
    return ''
}

$refFiles = @()
if ($hasAgents) { $refFiles += Get-Item -LiteralPath $AgentsPath }
$refFiles += Get-MemoryFiles
$refTotal = 0
$refBad = 0
$refBody = 0
$refSkip = 0
$refBodyList = @()
# 反引号里的 .md 路径，后面可选跟 §小节 或「小节标题」
$refPattern = '`([^`\s]+\.md)`\s*(?:§([^\s，。；、,;)）】\]]+)|「([^」\r\n]{1,40})」)?'
foreach ($f in $refFiles) {
    $t = Read-Text $f.FullName
    $tScan = Remove-HtmlComments $t
    $rel = Get-RelPath $f.FullName
    $dir = Split-Path -Parent $f.FullName
    foreach ($m in [regex]::Matches($tScan, $refPattern)) {
        $ref = $m.Groups[1].Value
        # 外部路径 / glob / 占位符：不是可校验的具体文件，跳过（不误报）
        if ($ref -match '^[a-z][a-z0-9+.\-]*://' -or $ref -match '^[~%$]' -or $ref -match '^([A-Za-z]:[\\/]|/)') { continue }
        if ($ref -match '[*?<>{}]') { continue }
        $anchor = ''
        if ($m.Groups[2].Success) { $anchor = $m.Groups[2].Value }
        elseif ($m.Groups[3].Success) { $anchor = $m.Groups[3].Value }
        # 只接受「像小节标题」的锚点：去掉嵌套引号残留、拒绝含标点/斜杠/星号的长句
        $anchor = $anchor -replace '[「」]', ''
        if ($anchor -match '^(\d+)\s*$') { $anchor = $Matches[1] }
        if ($anchor.Length -gt 24) { $anchor = '' }
        if ($anchor -match '[/*()（）:：，。；、\[\]{}]') { $anchor = '' }
        $refTotal++
        $found = ''
        foreach ($b in @($dir, $KnowledgeDir, $StatusDir, $MemoryRoot, $TargetRoot)) {
            if (-not $b) { continue }
            $cand = Join-Path $b $ref
            if (Test-Path -LiteralPath $cand -PathType Leaf) { $found = $cand; break }
        }
        if (-not $found -and ($ref -notmatch '[\\/]')) {
            # 裸文件名：用全仓索引解析（记忆文件不入库，所以不能只看 git ls-files）
            $idx = Get-RepoIndex
            $key = $ref.ToLower()
            if ($idx.ContainsKey($key) -and $idx[$key].Count -gt 0) {
                $pick = $idx[$key] | Sort-Object Length | Select-Object -First 1
                $found = Join-Path $TargetRoot $pick
            }
        }
        if (-not $found) {
            $line = Get-LineAt $tScan $m.Index
            if ($line -match '\[已失效\]|（已失效）|\(已失效\)') {
                $refSkip++
                Write-Note ("{0} -> {1}：行内标注了「已失效」（不计失败；这是首选写法）" -f $rel, ('`' + $ref + '`'))
            }
            elseif ($line -match '不存在|已删|删除|删掉|已移除|不再引用|已废弃|已作废|弃用|已不成立') {
                $refSkip++
                Write-Note ("{0} -> {1}：出现在「否定语境」里（已记录的失效，不计失败）" -f $rel, ('`' + $ref + '`'))
            }
            else {
                $refBad++
                $extra = ''
                if ($anchor -ne '') { $extra = "，锚点「$anchor」无从校验" }
                Write-Fail ("{0} -> 引用了不存在的 {1}{2}" -f $rel, ('`' + $ref + '`'), $extra)
            }
            continue
        }
        if ($anchor -eq '') { continue }
        $verdict = Test-Anchor (Read-Text $found) $anchor
        if ($verdict -eq '') {
            $refBad++
            Write-Fail ("{0} -> {1}「{2}」：目标文件里找不到该小节" -f $rel, ('`' + $ref + '`'), $anchor)
        }
        elseif ($verdict -eq 'body') {
            $refBody++
            $refBodyList += ("{0} -> {1}「{2}」" -f $rel, ('`' + $ref + '`'), $anchor)
        }
    }
}
if ($refBody -gt 0) {
    $shown = @($refBodyList | Select-Object -First 3) -join '；'
    $more = if ($refBody -gt 3) { ' 等' } else { '' }
    Write-Note ("{0} 处锚点只命中正文（不是小节标题；能定位，但指向标题更好）：{1}{2}" -f $refBody, $shown, $more)
}
# 行号引用（格式纪律已禁用「文件:行」）：单独扫、单独报（每个文件一条）
$lineRefTotal = 0
foreach ($f in $refFiles) {
    $t = Remove-HtmlComments (Read-Text $f.FullName)
    $rel = Get-RelPath $f.FullName
    $hits = @([regex]::Matches($t, '`([^`\s]+\.md):\d+(?:-\d+)?`'))
    if ($hits.Count -gt 0) {
        $lineRefTotal += $hits.Count
        $shown = (@($hits | Select-Object -First 3 | ForEach-Object { $_.Value }) -join '、')
        Write-Warn2 ("{0} 有 {1} 处行号引用（{2}）—— 行号会漂；改成「文件.md + 小节标题」或「§编号」" -f $rel, $hits.Count, $shown)
    }
}
$lineRefNote = if ($lineRefTotal -gt 0) { ("；另有 {0} 处行号引用（见上）" -f $lineRefTotal) } else { '' }

# 反引号内的仓库路径存在性（两级基址：仓库根 → src/；占位符 / 否定语境 / 历史文件跳过）
$pathPrefixes = $effPathPrefixes
$kitOnlyPrefixes = @('memory-template/', 'skills/', '_local/')
$srcRelPrefixes = @('pages/', 'components/', 'api/', 'utils/', 'config/')
$isKitRepo = ($TargetRoot -eq $PSScriptRoot)
$pathNeg = '\[已失效\]|不存在|已删|删除|已移除|不再引用|已作废|已废弃|弃用|已不成立'
function Get-PathCandidates($token) {
    $out = New-Object System.Collections.Generic.List[string]
    $out.Add($token)
    $base = $token -replace '\(.*\)$', ''
    if ($base -ne $token) { $out.Add($base) }
    $slash = $base.LastIndexOf('/')
    $dot = $base.LastIndexOf('.')
    if ($dot -gt $slash) {
        $stem = $base.Substring(0, $dot)
        $out.Add($stem)
        foreach ($e in @('.ts', '.js', '.vue')) { $out.Add($stem + $e) }
    }
    foreach ($e in @('.ts', '.js', '.vue')) { $out.Add($base + $e) }
    return $out
}
$pathTotal = 0
$pathBadFiles = @{}
foreach ($f in $refFiles) {
    $t = Remove-HtmlComments (Read-Text $f.FullName)
    $rel = Get-RelPath $f.FullName
    if ($rel -match '\\knowledge\\log\.md$') { continue }
    $inFence = $false
    foreach ($line in ($t -split "`r?`n")) {
        if ($line -match '^\s*```') { $inFence = -not $inFence; continue }
        if ($inFence) { continue }
        if ($line -match $pathNeg) { continue }
        foreach ($m in [regex]::Matches($line, '`([^`\s]+)`')) {
            $tok = $m.Groups[1].Value
            if ($tok -match '\.md$') { continue }
            $pfx = $null
            foreach ($p in ($pathPrefixes + $kitOnlyPrefixes)) { if ($tok.StartsWith($p)) { $pfx = $p; break } }
            if (-not $pfx) { continue }
            if (($kitOnlyPrefixes -contains $pfx) -and -not $isKitRepo) { continue }
            if ($tok -match '[*?<>{}|…=]') { continue }
            if ($tok.EndsWith('/')) { continue }
            $pathTotal++
            $found = $false
            foreach ($cand in (Get-PathCandidates $tok)) {
                if (Test-Path -LiteralPath (Join-Path $TargetRoot $cand)) { $found = $true; break }
                if ($srcRelPrefixes -contains $pfx) {
                    if (Test-Path -LiteralPath (Join-Path (Join-Path $TargetRoot 'src') $cand)) { $found = $true; break }
                }
            }
            if (-not $found) {
                # monorepo / 多子项目布局：按「路径后缀」在仓库里找一次（myblog、IMS 这类项目）
                $idx = Get-RepoIndex
                foreach ($cand in (Get-PathCandidates $tok)) {
                    $leaf = ($cand -split '/')[-1]
                    $key = $leaf.ToLower()
                    if (-not $idx.ContainsKey($key)) { continue }
                    $norm = $cand.Replace('\', '/').ToLower()
                    foreach ($p in @($idx[$key])) {
                        if ($p.Replace('\', '/').ToLower().EndsWith($norm)) { $found = $true; break }
                    }
                    if ($found) { break }
                }
            }
            if (-not $found) {
                if (-not $pathBadFiles.ContainsKey($rel)) { $pathBadFiles[$rel] = @() }
                $pathBadFiles[$rel] += ('`' + $tok + '`')
            }
        }
    }
}
$pathBad = 0
foreach ($k in @($pathBadFiles.Keys)) {
    $items = @($pathBadFiles[$k])
    $pathBad += $items.Count
    Write-Warn2 ("{0}: 引用路径不存在：{1} —— 当前规则里不要提已删路径；历史请进 log.md" -f $k, (($items | Select-Object -First 5) -join '、'))
    if ($items.Count -gt 5) { Write-Note ("  …另有 {0} 处" -f ($items.Count - 5)) }
}

if ($refFiles.Count -eq 0) { Write-Warn2 '没有可扫描的记忆文件' }
elseif ($refTotal -eq 0 -and $pathTotal -eq 0) { Write-Ok ('没有可校验的引用（本项无需校验）' + $lineRefNote) }
elseif ($refBad -eq 0 -and $pathBad -eq 0) { Write-Ok ("{0} 处引用全部可定位、{1} 处仓库路径存在（另有 {2} 处已记录的失效、{3} 处锚点只命中正文）{4}" -f $refTotal, $pathTotal, $refSkip, $refBody, $lineRefNote) }
else { Write-Note ("共扫描 {0} 处引用（另 {1} 处仓库路径）：失败 {2}，已记录的失效 {3}，锚点降级 {4}{5}" -f $refTotal, $pathTotal, ($refBad + $pathBad), $refSkip, $refBody, $lineRefNote) }

# ---------- ⑥ 忽略规则：过宽规则 + 记忆是否真的被忽略 ----------
Write-Head 6 '忽略规则：过宽规则 / 记忆与入口是否真的被忽略'
$OverBroad = @('.agents', '.agents/', '/.agents', '/.agents/')
$ignoreFiles = @()
$giPath = Join-Path $TargetRoot '.gitignore'
if (Test-Path -LiteralPath $giPath) { $ignoreFiles += $giPath }
$exPath = Join-Path $TargetRoot '.git\info\exclude'
if (Test-Path -LiteralPath $exPath) { $ignoreFiles += $exPath }
if ($ignoreFiles.Count -eq 0) {
    Write-Warn2 '既没有 .gitignore 也没有 .git/info/exclude —— 记忆不会被忽略，可能被误提交'
}
else {
    $wide = @()
    $memoryRule = ''
    $agentsRule = ''
    foreach ($file in $ignoreFiles) {
        $ln = 0
        foreach ($line in ([IO.File]::ReadAllText($file) -split "`r?`n")) {
            $ln++
            $v = $line.Trim()
            if ($v -eq '' -or $v.StartsWith('#')) { continue }
            if ($OverBroad -contains $v) { $wide += ("{0}:{1}  {2}" -f (Get-RelPath $file), $ln, $v) }
            if (($v -match '^/?\.agents/memory/?$') -and -not $memoryRule) { $memoryRule = ("{0}:{1}" -f (Get-RelPath $file), $ln) }
            if (($v -match '^/?AGENTS\.md$') -and -not $agentsRule) { $agentsRule = ("{0}:{1}" -f (Get-RelPath $file), $ln) }
        }
    }
    foreach ($w in $wide) {
        Write-Fail ("过宽规则 $w —— 它会连 .agents/skills/ 一起忽略掉，仓库级 Skill 就进不了库")
    }
    if ($wide.Count -gt 0) { Write-Note '改成精确规则：.agents/memory/' }
    if (-not $memoryRule) { Write-Warn2 '没有 .agents/memory/ 忽略规则 —— 记忆可能被误提交（若有意让记忆入库，忽略此条）' }
    if (-not $agentsRule) { Write-Warn2 '没有 AGENTS.md 忽略规则 —— 入口文件可能被误提交' }
    if ($wide.Count -eq 0 -and $memoryRule -and $agentsRule) {
        Write-Ok ("忽略规则精确到位（记忆 {0}；入口 {1}）" -f $memoryRule, $agentsRule)
    }
}

# ---------- ⑦ 仓库级 Skill 的入库状态 ----------
Write-Head 7 '仓库级 Skill（.agents/skills/）的入库状态'
$skillsDir = Join-Path $TargetRoot '.agents\skills'
if (-not (Test-Path -LiteralPath $skillsDir)) {
    Write-Ok '没有 .agents/skills/（本项目不用仓库级 Skill）'
}
elseif (-not $gitOk) {
    Write-Warn2 '不是 git 仓库或找不到 git —— 跳过入库状态检查'
}
else {
    $sFiles = @(Get-ChildItem -LiteralPath $skillsDir -Recurse -File -ErrorAction SilentlyContinue)
    $tracked = @(& git -C $TargetRoot ls-files -- '.agents/skills' 2>$null)
    if ($sFiles.Count -eq 0) { Write-Ok '.agents/skills/ 是空目录' }
    elseif ($tracked.Count -eq 0) {
        $sample = $sFiles[0].FullName.Substring($TargetRoot.Length).TrimStart('\', '/')
        $rule = @(& git -C $TargetRoot check-ignore -v -- $sample 2>$null)
        $ruleText = if ($rule.Count -gt 0 -and $rule[0]) { ($rule -join ' ') } else { '' }
        if ($ruleText -match '\.agents[/\\]skills') {
            # 被「点了名」的规则挡住 → 视为有意（例：第三方 Skill 包不随仓库分发）
            Write-Note ("{0} 个仓库级 Skill 文件被显式规则有意忽略（{1}）—— 若想共享，删掉该规则或加 ! 例外" -f $sFiles.Count, $ruleText)
        }
        else {
            Write-Fail ("{0} 个仓库级 Skill 文件全都没入库（git ls-files .agents/skills 为空）—— 别人 clone 后拿不到它们" -f $sFiles.Count)
            if ($ruleText) { Write-Note ("元凶规则：{0}" -f $ruleText) }
            else { Write-Note '不是被忽略规则挡住 —— 检查是不是漏了 git add' }
        }
    }
    else { Write-Ok ("{0} 个文件在磁盘上，已入库 {1} 个" -f $sFiles.Count, $tracked.Count) }
}

# ---------- ⑧ 备份（唯一写操作，结果来自开头的 -Backup） ----------
Write-Head 8 '备份（-Backup 是本脚本唯一的写操作）'
if (-not $Backup) { Write-Ok '未启用 —— 整理记忆前建议加 -Backup 先落一份快照' }
elseif ($backupResult.StartsWith('跳过')) { Write-Warn2 $backupResult }
else { Write-Ok $backupResult }

# ---------- ⑨ 入库文件不得引用本机文档 ----------
Write-Head 9 '入库文件不得引用本机文档（远程读者看不到本机记忆 / 私有目录）'
if ($TargetRoot -eq $PSScriptRoot) {
    Write-Ok '这是 kit 自身的仓库 —— 跳过（kit 的文档本来就要解释 .agents/memory / docs/_local 这些路径）'
}
elseif (-not $gitOk) { Write-Warn2 '不是 git 仓库或找不到 git —— 跳过' }
else {
    $docs = @(& git -C $TargetRoot ls-files -- '*.md' 2>$null |
        Where-Object { $_ -and $_ -notmatch '(^|/)(node_modules|dist|build|\.git)/' -and $_ -ne 'AGENTS.md' -and $_ -notmatch '^\.agents/' })
    $hits = 0
    $scanned = 0
    foreach ($rel in $docs) {
        $full = Join-Path $TargetRoot $rel
        if (-not (Test-Path -LiteralPath $full)) { continue }
        if ((Get-Item -LiteralPath $full).Length -gt 300KB) { continue }
        $scanned++
        $ln = 0
        foreach ($line in ([IO.File]::ReadAllText($full) -split "`r?`n")) {
            $ln++
            if ($line -match '\.agents/memory|\.agents/skills|\.clineignore|docs/_local/') {
                $hits++
                Write-Warn2 ("{0}:{1} -> {2}" -f $rel, $ln, $line.Trim())
            }
        }
    }
    if ($hits -eq 0) { Write-Ok ("扫描 {0} 个入库 markdown：没有引用本机记忆 / 私有目录 / 本机绝对路径" -f $scanned) }
    else { Write-Note '这些引用对远程读者是死链或隐私泄漏 —— 要么写进入库文档，要么去掉本机专属内容' }
}

# ---------- ⑩ knowledge/ 变更史密度 ----------
Write-Head 10 ("knowledge/ 变更史密度（日期 > {0} / 非豁免哈希 > {1} / 变更措辞 > {2}）" -f $effMaxDates, $effMaxHashes, $effMaxHistoryWords)
$histFiles = @()
if (Test-Path -LiteralPath $KnowledgeDir) {
    $histFiles = @(Get-ChildItem -LiteralPath $KnowledgeDir -File -Filter *.md | Where-Object { $_.Name -ne 'log.md' })
}
$histWarn = 0
foreach ($f in $histFiles) {
    $t = Read-Text $f.FullName
    $rel = Get-RelPath $f.FullName
    $hits = @()
    # pitfalls.md 的日期常是「哪一版工具实测」的环境证据，只对它计措辞、不计日期/哈希
    if ($f.Name -ne 'pitfalls.md') {
        $dateCount = [regex]::Matches($t, '20\d{2}-\d{2}-\d{2}').Count
        $hashCount = 0
        foreach ($ln in ($t -split "`r?`n")) {
            if ($ln -match '已作废|已被|取代|不再适用') { continue }
            $hashCount += [regex]::Matches($ln, '`[0-9a-f]{7,40}`').Count
        }
        if ($dateCount -gt $effMaxDates) { $hits += ("{0} 个日期" -f $dateCount) }
        if ($hashCount -gt $effMaxHashes) { $hits += ("{0} 个提交号" -f $hashCount) }
    }
    $histWords = 0
    foreach ($ln in ($t -split "`r?`n")) {
        # 「已作废 / 已被 … 取代」是推荐写法（留原因），不算变更史措辞
        if ($ln -match '已作废|已被|取代|不再适用') { continue }
        $histWords += [regex]::Matches($ln, '第[一二三四五六七八九十百\d]+轮|批\s*\d+|已修|已对齐|原先|曾经|已收口').Count
    }
    if ($histWords -gt $effMaxHistoryWords) { $hits += ("{0} 处轮次/批次/变更措辞" -f $histWords) }
    if ($hits.Count -gt 0) {
        $histWarn++
        Write-Warn2 ("{0} 写进了变更史（{1}）—— knowledge 只写当前规则；演进过程与提交号进 log.md" -f $rel, ($hits -join '、'))
    }
}
if ($histFiles.Count -eq 0) { Write-Note 'knowledge/ 为空，跳过' }
elseif ($histWarn -eq 0) { Write-Ok ("{0} 个 knowledge 文件都没有变更史堆积（日期 <= {1}、非豁免哈希 <= {2}、变更措辞 <= {3}）" -f $histFiles.Count, $effMaxDates, $effMaxHashes, $effMaxHistoryWords) }

# ---------- ⑪ knowledge/ 里的待办 / 已闭环小节 ----------
Write-Head 11 'knowledge/ 里的待办 / 已闭环小节（会过期的内容）'
$todoHits = 0
$doneHits = 0
foreach ($f in $histFiles) {
    $rel = Get-RelPath $f.FullName
    $t = Read-Text $f.FullName
    $ln = 0
    foreach ($line in ($t -split "`r?`n")) {
        $ln++
        $s = $line -replace '`[^`]*`', ''
        if ($s -match '^\s{0,3}#{1,6}\s*.*(待确认|仍待|未定|TODO|FIXME)' -or $s -match '^\s*[-*+]\s+(待确认|仍待|待办|未定|TODO|FIXME)') {
            $todoHits++
            Write-Warn2 ("{0}:{1} 像待办（{2}）—— 会过期的内容归 status/ 或项目文档" -f $rel, $ln, $line.Trim())
        }
    }
    foreach ($d in @(Get-DoneSections $t)) {
        $doneHits++
        Write-Warn2 ("{0} 有 {1} —— 已完成明细进 log.md，knowledge 只留当前规则" -f $rel, $d)
    }
}
if ($histFiles.Count -gt 0 -and $todoHits -eq 0 -and $doneHits -eq 0) { Write-Ok 'knowledge/ 里没有待办式内容 / 已闭环小节' }

# ---------- ⑫ 空壳子文件 / 空小节 ----------
Write-Head 12 '空壳子文件 / 空小节'
$shellFiles = @()
if (Test-Path -LiteralPath $KnowledgeDir) {
    $shellFiles = @(Get-ChildItem -LiteralPath $KnowledgeDir -File -Filter *.md | Where-Object { $_.Name -ne 'log.md' })
}
$shellHits = 0
$shellNotes = 0
foreach ($f in $shellFiles) {
    $rel = Get-RelPath $f.FullName
    $raw = (Read-Text $f.FullName)
    $isTemplate = $raw -match '填写指引'
    $clean = [regex]::Replace($raw, '(?s)<!--.*?-->', '')
    $rows = @($clean -split "`r?`n")
    $substantive = @($rows | Where-Object { Test-SubstantiveLine $_ }).Count
    if ($substantive -eq 0) {
        if ($isTemplate) {
            $shellNotes++
            Write-Note ("{0} 还是模板原样（未填写）—— 开始写内容或删文件 + 删索引行" -f $rel)
        }
        else {
            $shellHits++
            Write-Warn2 ("{0} 去掉注释后没有实质内容 —— 未启用的子文件：删文件 + 删 AGENTS 索引行" -f $rel)
        }
        continue
    }
    $sec = ''
    $secLines = 0
    foreach ($ln in $rows) {
        if ($ln -match '^\s{0,3}##\s+(.+)$') {
            if ($sec -ne '' -and $secLines -eq 0) {
                if ($isTemplate) {
                    $shellNotes++
                    Write-Note ("{0} 的「## {1}」还是模板原样（未填写）" -f $rel, $sec)
                }
                else {
                    $shellHits++
                    Write-Warn2 ("{0} 的「## {1}」是空小节 —— 删掉或补内容" -f $rel, $sec)
                }
            }
            $sec = $Matches[1].Trim(); $secLines = 0
            continue
        }
        if ($sec -ne '' -and (Test-SubstantiveLine $ln)) { $secLines++ }
    }
    if ($sec -ne '' -and $secLines -eq 0) {
        if ($isTemplate) {
            $shellNotes++
            Write-Note ("{0} 的「## {1}」还是模板原样（未填写）" -f $rel, $sec)
        }
        else {
            $shellHits++
            Write-Warn2 ("{0} 的「## {1}」是空小节 —— 删掉或补内容" -f $rel, $sec)
        }
    }
}
if ($shellFiles.Count -gt 0 -and $shellHits -eq 0 -and $shellNotes -eq 0) { Write-Ok ("{0} 个 knowledge 文件都有实质内容、无空小节" -f $shellFiles.Count) }

# ---------- ⑬ 备份时效（默认关闭） ----------
Write-Head 13 '备份时效（默认关闭；-BackupMaxAgeDays N 开启）'
if ($BackupMaxAgeDays -le 0) {
    Write-Ok '未启用 —— 默认不因「从未备份」告警；需要时加 -BackupMaxAgeDays N'
}
elseif (-not (Test-Path -LiteralPath $BackupRoot)) {
    Write-Warn2 '从未备份 —— 建议先跑一次 -Backup（记忆不入库时这是唯一的历史）'
}
else {
    $dirs = @(Get-ChildItem -LiteralPath $BackupRoot -Directory | Sort-Object Name -Descending)
    if ($dirs.Count -eq 0) {
        Write-Warn2 '从未备份 —— 建议先跑一次 -Backup（记忆不入库时这是唯一的历史）'
    }
    else {
        $latest = $dirs[0]
        $snapTime = $latest.CreationTime
        try { $snapTime = [datetime]::ParseExact($latest.Name, 'yyyyMMdd-HHmmss', $null) } catch { }
        $age = [int](((Get-Date) - $snapTime).TotalDays)
        $newer = @(Get-MemoryFiles | Where-Object { $_.LastWriteTime -gt $snapTime })
        if ($age -gt $BackupMaxAgeDays -and $newer.Count -gt 0) {
            Write-Warn2 ("最新快照 {0}（{1} 天前 > {2}），且有 {3} 个记忆文件比它新 —— 记忆改过但没快照" -f $latest.Name, $age, $BackupMaxAgeDays, $newer.Count)
        }
        else { Write-Ok ("最新快照 {0}（{1} 天前），记忆没有比快照更新" -f $latest.Name, $age) }
    }
}

# ---------- ⑭ 体量与分片触发 ----------
Write-Head 14 ("体量与分片触发（knowledge <= {0} 行 / log <= {1} 行 / 分片 <= {2} 行）" -f $effMaxKnowledgeLines, $effMaxLogLines, $effMaxShardLines)
$entryKnowledge = @()
if (Test-Path -LiteralPath $KnowledgeDir) {
    $entryKnowledge = @(Get-ChildItem -LiteralPath $KnowledgeDir -File -Filter *.md)
}
$sizeHits = 0
foreach ($f in $entryKnowledge) {
    $rows = @(Get-Content -LiteralPath $f.FullName)
    $bytes = (Get-Item -LiteralPath $f.FullName).Length
    $limit = if ($f.Name -eq 'log.md') { $effMaxLogLines } else { $effMaxKnowledgeLines }
    $hits = @()
    if ($rows.Count -gt $limit) { $hits += ("{0} 行 > {1}" -f $rows.Count, $limit) }
    if ($bytes -gt 32768) { $hits += ("{0} KB > 32 KB" -f [int]($bytes / 1024)) }
    if ($hits.Count -gt 0) {
        $sizeHits++
        $stem = [IO.Path]::GetFileNameWithoutExtension($f.Name)
        $how = if ($f.Name -eq 'log.md') {
            '把最旧一期搬到 knowledge/log/<period>.md，并在 log.md 的「## 分片索引」加一行'
        }
        else {
            ("按主题拆到 knowledge/{0}/，原文件只留索引" -f $stem)
        }
        Write-Warn2 ("{0} 体量过大（{1}）—— {2}" -f (Get-RelPath $f.FullName), ($hits -join '、'), $how)
    }
}
foreach ($d in @(Get-ChildItem -LiteralPath $KnowledgeDir -Directory -ErrorAction SilentlyContinue)) {
    foreach ($f in @(Get-ChildItem -LiteralPath $d.FullName -File -Filter *.md -ErrorAction SilentlyContinue)) {
        $rows = @(Get-Content -LiteralPath $f.FullName)
        if ($rows.Count -gt $effMaxShardLines) {
            $sizeHits++
            Write-Warn2 ("{0} 分片过大（{1} 行 > {2}）—— 改用更细的时间 / 阶段粒度" -f (Get-RelPath $f.FullName), $rows.Count, $effMaxShardLines)
        }
    }
}
if ($entryKnowledge.Count -eq 0) { Write-Note 'knowledge/ 为空，跳过' }
elseif ($sizeHits -eq 0) { Write-Ok ("{0} 个 knowledge 入口及其分片都没有超过软上限" -f $entryKnowledge.Count) }

# ---------- ⑮ 分片索引一致性 ----------
Write-Head 15 '分片索引一致性（「## 分片索引」↔ knowledge/<stem>/）'
$shardHits = 0
$shardChecked = 0
$shardAxis = 'time'
if ($hasAgents) {
    $ma = [regex]::Match($agentsText, 'memory-shard:\s*log\s*=\s*(time|phase)')
    if ($ma.Success) { $shardAxis = $ma.Groups[1].Value }
}
foreach ($entry in $entryKnowledge) {
    $stem = [IO.Path]::GetFileNameWithoutExtension($entry.Name)
    $shardDir = Join-Path $KnowledgeDir $stem
    $t = Read-Text $entry.FullName
    $inSec = $false
    $secText = ''
    foreach ($line in ($t -split "`r?`n")) {
        if ($line -match '^\s{0,3}#{1,6}\s+(.+)$') {
            $inSec = ($Matches[1].Trim() -match '分片索引')
            continue
        }
        if ($inSec) { $secText += $line + "`n" }
    }
    $refs = @()
    $secText = [regex]::Replace($secText, '(?s)<!--.*?-->', '')   # 模板里的示例行不算真实分片
    # 只认「分片索引」表里的行：说明文字里提到的分片路径不算「已登记」
    $indexText = (@($secText -split "`r?`n") | Where-Object { $_ -match '^\s*\|' }) -join "`n"
    foreach ($rm in [regex]::Matches($indexText, '`([^`\s]+\.md)`')) {
        $refs += $rm.Groups[1].Value.Replace('\', '/')
    }
    $dirExists = Test-Path -LiteralPath $shardDir -PathType Container
    if (-not $dirExists -and $refs.Count -eq 0) { continue }
    $shardChecked++
    if (-not $dirExists -and $refs.Count -gt 0) {
        $shardHits++
        Write-Warn2 ("{0} 的「## 分片索引」引用了分片，但目录 knowledge/{1}/ 不存在" -f $entry.Name, $stem)
        continue
    }
    if ($dirExists -and $refs.Count -eq 0) {
        $shardHits++
        Write-Warn2 ("knowledge/{0}/ 存在，但 {1} 没有「## 分片索引」小节 —— 分片必须从入口可发现" -f $stem, $entry.Name)
    }
    foreach ($r in $refs) {
        $full = Join-Path $KnowledgeDir $r
        if (-not (Test-Path -LiteralPath $full -PathType Leaf)) {
            $shardHits++
            Write-Warn2 ("{0} 的分片索引指向不存在的 {1}" -f $entry.Name, ('`' + $r + '`'))
        }
    }
    $files = @(Get-ChildItem -LiteralPath $shardDir -File -Filter *.md -ErrorAction SilentlyContinue)
    foreach ($f in $files) {
        $want = ($stem + '/' + $f.Name)
        if ($refs -notcontains $want) {
            $shardHits++
            Write-Warn2 ("knowledge/{0} 没有被 {1} 的「## 分片索引」收录" -f $want, $entry.Name)
        }
        if ($stem -eq 'log') {
            $okName = if ($shardAxis -eq 'phase') {
                $f.Name -match '^phase-\d+-[a-z0-9-]+\.md$'
            }
            else {
                $f.Name -match '^\d{4}-\d{2}(-[a-z0-9]+)?\.md$'
            }
            if (-not $okName) {
                $shardHits++
                Write-Warn2 ("{0} 命名不符合 axis={1}（时间轴用 YYYY-MM.md；阶段轴用 phase-N-slug.md）" -f (Get-RelPath $f.FullName), $shardAxis)
            }
        }
    }
}
if ($shardChecked -eq 0) { Write-Ok '未启用分片（没有 knowledge/<stem>/ 目录，也没有「## 分片索引」）' }
elseif ($shardHits -eq 0) { Write-Ok ("{0} 个入口的分片索引与分片文件一致（axis={1}）" -f $shardChecked, $shardAxis) }

# ---------- ⑯ 重复内容 ----------
Write-Head 16 '重复内容（同文件 ≥40 字重复行 / 同名二级标题）'
$dupFiles = @(Get-MemoryFiles | Where-Object {
        $_.FullName -notmatch '\\knowledge\\log\.md$' -and $_.FullName -notmatch '\\knowledge\\log\\'
    })
$dupWarn = 0
foreach ($f in $dupFiles) {
    $rel = Get-RelPath $f.FullName
    $clean = Remove-FencedCode (Read-Text $f.FullName)
    $norm = @()
    $heads = @()
    foreach ($ln in ($clean -split "`r?`n")) {
        $x = $ln.Trim()
        if ($x -match '^#{2,6}\s+(.+)$') {
            $heads += (($Matches[1].Trim()) -replace '\s+', ' ')
            continue
        }
        if ($x -match '^[-*+]\s+') { $x = $x -replace '^[-*+]\s+', '' }
        $x = $x -replace '\s+', ' '
        if ($x.Length -ge 40 -and $x -notmatch '^[-|: ]+$') { $norm += $x }
    }
    $dupLines = @($norm | Group-Object | Where-Object { $_.Count -gt 1 })
    $dupHeads = @($heads | Group-Object | Where-Object { $_.Count -gt 1 })
    if ($dupLines.Count -gt 0 -or $dupHeads.Count -gt 0) {
        $dupWarn++
        $parts = @()
        if ($dupLines.Count -gt 0) {
            $redundant = ($dupLines | ForEach-Object { $_.Count - 1 } | Measure-Object -Sum).Sum
            $parts += ("{0} 组重复长行（{1} 行冗余）" -f $dupLines.Count, $redundant)
        }
        if ($dupHeads.Count -gt 0) { $parts += ("{0} 个同名小节" -f $dupHeads.Count) }
        Write-Warn2 ("{0} 有重复内容（{1}）—— 合并成一处，写最终态；历史进 log.md" -f $rel, ($parts -join '、'))
        foreach ($g in @($dupLines | Sort-Object Count -Descending | Select-Object -First 3)) {
            Write-Note ("  x{0}  {1}" -f $g.Count, $g.Name.Substring(0, [Math]::Min(80, $g.Name.Length)))
        }
    }
}
if ($dupFiles.Count -eq 0) { Write-Note '没有可扫描的记忆文件' }
elseif ($dupWarn -eq 0) { Write-Ok ("{0} 个记忆文件没有重复长行 / 同名小节" -f $dupFiles.Count) }

# ---------- ⑰ 骨架版本 ----------
Write-Head 17 '骨架版本（目标 AGENTS.md vs kit 模板）'
if ($tplVer -eq '') {
    Write-Warn2 'kit 模板没有 memory-skeleton 标记 —— 无法比较版本'
}
elseif (-not $hasAgents) {
    Write-Warn2 'AGENTS.md 不存在，跳过'
}
elseif ($dstVer -eq '') {
    Write-Warn2 ("AGENTS.md 没有 memory-skeleton 标记（当前模板 {0}）—— 迁移动作见 CHANGELOG.md 的「骨架」节" -f $tplVer)
}
elseif ($dstVer -ne $tplVer) {
    Write-Warn2 ("骨架版本不同：目标 {0}，模板 {1} —— 按 CHANGELOG.md 的「骨架」节迁移动作手工合并" -f $dstVer, $tplVer)
}
else { Write-Ok ("骨架版本一致（{0}）" -f $dstVer) }

# ---------- 额外门槛（仅 -Strict）：把「有意放宽」与「版本落后」也算失败 ----------
if ($Strict) {
    Write-Host ''
    Write-Host '[严] 额外门槛（-Strict）' -ForegroundColor Cyan
    if ($overridden.Count -gt 0) {
        Write-Fail ("项目覆盖了 {0} 项门槛：{1} —— 请复核理由仍成立" -f $overridden.Count, ($overridden -join '、'))
    }
    if ($dstVer -and $tplVer -and $dstVer -ne $tplVer) {
        Write-Fail ("骨架版本落后：目标 {0} vs 模板 {1}（迁移动作见 CHANGELOG.md 的「骨架」节）" -f $dstVer, $tplVer)
    }
    if ($overridden.Count -eq 0 -and $dstVer -and $tplVer -and $dstVer -eq $tplVer) {
        Write-Ok '没有门槛覆盖，骨架版本与模板一致'
    }
}

# ---------- 汇总 ----------
Write-Host ''
Write-Host ('==== 汇总：FAIL {0} / WARN {1} / OK {2} ====' -f $Script:Fail, $Script:Warn, $Script:Ok) -ForegroundColor White
if ($Script:Fail -gt 0) {
    Write-Host '结论：记忆骨架有需要修的问题（见上面的 FAIL）。' -ForegroundColor Red
}
elseif ($Script:Warn -gt 0) {
    Write-Host '结论：没有硬错误；警告项建议看一眼（要严格模式加 -Strict）。' -ForegroundColor Yellow
}
else {
    Write-Host '结论：全部通过。' -ForegroundColor Green
}
Write-Host '说明：本脚本只做「机械可判定」的检查；内容对不对仍归 memory-hygiene。' -ForegroundColor DarkGray

if ($Script:Fail -gt 0) { exit 1 }
if ($Strict -and $Script:Warn -gt 0) { exit 1 }
exit 0
