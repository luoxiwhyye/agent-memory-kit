# CHANGELOG

版本节奏：**骨架（`memory-template/`）单独记版本** —— 骨架版本写在 `memory-template/AGENTS.md` 首行的
机器可读标记里（`<!-- memory-skeleton: v1.3 -->`）；初始化到项目后，`init-memory.ps1` 与
`check-memory.ps1` 的第 ⑰ 项会提示「目标骨架 vs 当前模板」的版本差，是否合并由你决定（脚本不自动改记忆）。

## [1.2.0] - 2026-11-24

### 新增（`check-memory.ps1`，13 项 → 17 项）

- **⑭ 体量与分片触发**：knowledge 入口 > 150 行 / 32 KB、`log.md` > 200 行 / 32 KB、分片 > 300 行 → WARN，
  并提示按时间 / 阶段 / 主题拆分。覆盖：`max-knowledge-lines` / `max-log-lines` / `max-shard-lines`。
- **⑮ 分片索引一致性**：入口文件的「## 分片索引」↔ `knowledge/<stem>/` 文件一对一（**只认表格行**）；
  `log` 分片命名必须符合 `memory-shard: log=time|phase`（`YYYY-MM.md` / `phase-<n>-<slug>.md`）。
- **⑯ 重复内容**：同文件 ≥40 字非空行重复、或同名 `##` 小节重复 → WARN（每文件一条，列前 3 例）；
  跳过 `log.md` 与 `log/` 分片。
- **⑰ 骨架版本**：目标无 `memory-skeleton` 标记 / 落后于模板 → WARN（`-Strict` 下仍算失败）。

### 变更（`check-memory.ps1`）

- **② 增加注释块完整性**：`<!--` 未闭合 → FAIL（会吞掉后续正文）；多余 `-->` → WARN；跳过 fenced code。
- **④ 修正 status 新鲜度**：**未来日期不再当作更新时间**（证书到期 / 计划日期曾把过期检查骗成 OK）；
  形态检查增加「`## 已完成 / ## 已闭环` 小节」信号。
- **⑤ 路径前缀可配置**：新增 `memory-check: path-prefixes=assets/,myblog-express/`；默认前缀增加 `assets/`、`lib/`。
- **⑩ 变更史密度扩展**：日期 / 哈希之外，增加 `第N轮 / 批N / 已修 / 已对齐 / 原先 / 曾经 / 已收口` 计数；
  `pitfalls.md` 只计措辞、不计日期与哈希。覆盖：`max-history-words`。
- **⑪ 增加「已闭环 / 已完成」小节**：knowledge 里出现这类小节且有内容 → WARN「明细进 log.md」。
- **① 索引只校验入口文件**：`log/2026-09.md` 这类分片引用不再被当成 AGENTS 索引声明（交给 ⑮）。
- 新增参数：`-MaxKnowledgeLines` / `-MaxLogLines` / `-MaxShardLines` / `-MaxHistoryWords`。

### 骨架（`memory-template/`）

- **v1.3**
  - `AGENTS.md`：首行标记改 v1.3；新增 `<!-- memory-shard: log=time -->` 与「按时间 / 阶段 / 主题分片」说明；
    `log.md` 索引行改为「先读分片索引，再读一个分片」；status 明确「不建已完成小节 / 可按任务拆」。
  - `knowledge/log.md`：新增「## 分片索引」表 + 「## 当前期」，写明 200 行 / 32 KB 的归档触发。
  - `status/ops.md`：新增「阶段关闭 → 明细搬 `knowledge/log/<period>.md`」「多任务拆 `ops-<task>.md`」。
  - 四个规则文件头部补「超过 150 行 → 按主题拆到 `<stem>/`」。
  - **迁移动作（v1.2 → v1.3）**：
    1. `AGENTS.md` 首行标记改 v1.3；加 `<!-- memory-shard: log=time -->`（或 `phase`）与分片说明。
    2. `knowledge/log.md` 加「## 分片索引」表（可为空）。
    3. `log.md` > 200 行：最旧一期搬 `knowledge/log/<period>.md`，索引表加一行，原处删掉。
    4. `status/ops.md` 删 `## 已完成 / ## 已闭环` 小节，明细搬 log；多任务拆 `status/<task>.md`。
    5. 跑 `check-memory.ps1`：⑭⑮⑯⑰ 可能第一次报 WARN，按提示清理即可。

### 升级提示

- **升级后老项目可能新增 WARN**（全是新增项，不改既有 FAIL 语义）：大文件会命中 ⑭⑮，追加式编辑会命中 ⑯，
  `knowledge/` 里的轮次/批次会命中 ⑩，`## 已闭环` 会命中 ⑪，旧骨架会命中 ⑰。
- **status 新鲜度可能变严**：以前被未来日期（证书到期等）掩盖的过期 status，现在会如实报 WARN。
- `-Strict` 下骨架版本落后仍算失败；升级后请按「骨架迁移动作」逐项合并。

### 文档

- `README.md`：新增「记忆变大了怎么拆」（读取预算 / 软上限 / 三条硬规则）；检查表 13 → 17；
  门槛示例补 `max-knowledge-lines` / `max-log-lines` / `max-history-words` / `path-prefixes`。
- `TUTORIAL.md`：骨架树补 `log/`、`deploy.md` 标明 `-WithDeploy`；4.5 分片步骤；FAQ Q12；排错 +7 行。
- `skills/memory-hygiene/SKILL.md`：新增「六、分片」（轴 / 软上限 / 流程 / 读取纪律）；检查速览同步 17 项。
- `init-memory.ps1`：完成后的「下一步」多一条「记忆变大后按 log.md 的分片索引拆」。
- 夹具：`good` 0/0/17；`bad` 8/16/5；新增 `big`（0/3/15，只测 ⑭⑮）。

## [1.1.4] - 2026-10-20

### 新增（`check-memory.ps1`）

- **⑤ 扩「仓库路径存在性」**：扫反引号内 `src/ scripts/ pages/ components/ utils/ api/ config/ share-documents/ documents/`
  的 token，**两级基址**（仓库根 → `src/`）+ 候选解析（剥 `()` / `.方法` / 补 `.ts|.js|.vue`）；
  跳过 `log.md`、fenced code、占位符、目录 token、`[已失效]` 与否定语境。缺文件 → WARN。
- **⑩ knowledge 变更史密度**：日期 > 6 或**非豁免**哈希 > 3 → WARN；含「已作废 / 已被 … 取代 / 不再适用」的行不计哈希。
  覆盖：`memory-check: max-dates|max-hashes=N`（**`-Strict` 下覆盖仍算失败**）。
- **⑪ knowledge 待办**：剥掉行内代码后，只认「标题行」或「bullet 行首」的 `待确认/仍待/待办/未定/TODO/FIXME`。
- **⑫ 空壳子文件 / 空小节**：去掉 HTML 注释后无实质内容 → WARN；**硬排除 `memory-template/`**，
  「只剩 `- ` 的 bullet」按空处理。
- **⑬ 备份时效**：`-BackupMaxAgeDays N`（**默认 0 = 关闭**）；>0 时无快照 / 快照过旧且记忆更新过 → WARN。
- **④** 命中「更像日志」时额外打印「该搬去 `log.md` 的段落」（≤8 条），计数语义不变。
- 检查项从 9 项扩到 **13 项**（`Write-Head` 分母同步改为 `/13`）。

### 变更（`init-memory.ps1` / 骨架 v1.2）

- **`deploy.md` 默认不生成**：未上线项目不再有「发布 / 回滚」占位文件；需要时 `-WithDeploy`
  （同时提示在 AGENTS 索引表补一行）。模板 `AGENTS.md` 的 deploy 索引行同步删除。
- `status/ops.md` 模板固定为 **当前下一步 / 阻塞 · 待定 / 环境现状 / 更新时间**。
- `memory-template/knowledge/pitfalls.md`：删掉空小节与填写指引，只留 3 个带真实示例的小节。

### 骨架迁移动作（v1.1 → v1.2）

1. `AGENTS.md`：首行标记改 `v1.2`；索引表删 `deploy.md` 行（不用的子文件连行一起删）。
2. `knowledge/deploy.md`：没上线就删；要保留就照旧（不强制）。
3. `knowledge/pitfalls.md`：删空小节与「填写指引」注释，每个保留小节至少 1 条真实内容。
4. `status/ops.md`：并成「当前下一步 / 阻塞 · 待定 / 环境现状 / 更新时间」，历史搬 `knowledge/log.md`。
5. 跑 `check-memory.ps1 -Path <项目>`：⑩⑪⑫ 可能第一次报 WARN，按提示清理即可（都只是 WARN）。

### 升级提示

- **升级后可能新增 WARN**（全是新增项，不改既有 FAIL 语义）：老项目的 `knowledge/` 里若有日期 /
  提交号 / 待办 / 空壳文件会第一次被点名；`⑬` 默认关闭，不会因「从未备份」告警。

### 文档

- `README.md`：检查表补 ⑤ 路径、⑩⑪⑫、⑬；覆盖示例补 `max-dates` / `max-hashes`。
- `TUTORIAL.md`：排错速查 +3；新增「工作区根必须是仓库根」。
- `skills/memory-hygiene/SKILL.md`：检查项速览更新；补「引用路径也用反引号」与「status 膨胀 → 搬 log 的 3 步」。

## [1.1.3] - 2026-09-30

### 新增

- `init-memory.ps1 -IgnoreSkills`：额外把 `.agents/skills/` 写进忽略，并附一行理由注释
  （「仓库级 Skill 有意不入库；要共享就删这行或加 `!` 例外」）。
- `check-memory.ps1 -Strict` 增两条门槛：「存在 `memory-check:` 门槛覆盖」与「骨架版本落后于模板」
  也算失败；门槛覆盖**没写理由**（注释块里只剩 `key=value`）→ WARN。
- 引用**显式失效标注**：行内写 `[已失效]` 的引用只提示、不算失败（词表只作兜底）。

### 变更

- **检查项清单改为单一来源**：`check-memory.ps1` 头部注释是唯一清单，
  `README.md` 与 `memory-hygiene` 改为速览 / 引用（此前一次改动要同步五处）。
- ⑥ 的忽略规则识别接受前导斜杠写法（`/.agents/memory/`）—— kit 自身要用它。
- ⑨ 在 **kit 自身的仓库**里跳过（kit 的文档本来就要解释 `.agents/memory` / `docs/_local` 这些路径）。

### kit 自身（dogfooding）

- kit 开始用它自己的骨架：新增 `AGENTS.md` + `.agents/memory/{knowledge,status}`
  （维护约定 / 验收矩阵 / 进度），`.gitignore` 加 `/AGENTS.md` 与 `/.agents/memory/` ——
  于是 `check-memory.ps1 -Path .` 从「exit 2：没有骨架」变成可体检。

### 文档

- `README.md`：检查表精简为分组速览并指向脚本头部；忽略规则一节补 `-IgnoreSkills`；退出码补 `-Strict` 两条。
- `TUTORIAL.md`：忽略规则一节与命令卡补 `-IgnoreSkills`。

## [1.1.2] - 2026-09-30

### 新增

- `-Backup` 会在 `.agents/memory/.backup/` 下写 `_SKIP_ME.txt`：让**文档镜像 / 同步 / 备份工具**
  自己就能看到「跳过整个 `.backup/`」。起因：消费方的 `refresh_backup.py` 递归镜像
  `.agents/memory/**`，把快照卷进了它的文档镜像。
- `CHANGELOG.md` 的「骨架」节每个版本补 **迁移动作**；`init-memory.ps1` / `check-memory.ps1`
  在提示骨架版本差时，会一并指向这里。

### 文档

- `README.md`：⑧ 一行补 `_SKIP_ME.txt`；「已知取舍」的骨架版本条目指向「迁移动作」。
- `TUTORIAL.md`：排错速查里「骨架版本不同」的处理改为「按 `CHANGELOG.md` 的迁移动作做」。

## [1.1.1] - 2026-09-30

### 新增

- **④ status「形态」检查**：行数 > `-MaxStatusLines`（默认 80，`0` = 关闭）、不同日期 > 3 个、
  ✅ 行占比 > 20%（且文件 ≥ 20 行）任一命中 → WARN「更像日志而不是此刻 → 明细搬 `knowledge/log.md`」。
  门槛可用 `<!-- memory-check: max-status-lines=N -->` 覆盖。
  实测判决分离：`myblog`（267 行 / 9 个日期 / 25% ✅）命中；`ImageSearchTool`（73 行 / 0 ✅）、模板、
  两个夹具全不命中。
- **⑤ 单独报「行号引用」**：`` `file.md:123` `` / `` `file.md:12-15` `` → WARN（行号会漂）。
  格式纪律早就禁用它，现在有了执行器 —— 上线当天就在 `myblog` 的真实记忆里抓到 2 处。

### 修正

- ④ 形态检查的行数统计与 `Get-Content` 口径对齐（`split` 会多算尾部空行，曾把 267 报成 268）。
- 夹具：`good/AGENTS.md` 用 `memory-check: stale-days=99999` 钉死过期阈值（夹具是静态文件，
  免得它自己先"过期"）；`bad/` 增一条行号引用；期望表同步为 **FAIL 8 / WARN 6 / OK 2**。

### 文档

- `README.md`：④⑤ 两行改写 + 门槛覆盖示例加 `max-status-lines`；
- `TUTORIAL.md`：排错速查 +2 行（status 像日志 / 行号引用）；
- `memory-hygiene`：检查项列举补「更像日志（体量 / 日期数 / 已完成占比）」。

## [1.1.0] - 2026-09-29

### 新增

- **`check-memory.ps1`**：只读回归脚本（第三个脚本），9 项机械检查 —— ① 索引表 ↔ `knowledge/` 一对一；
  ② `AGENTS.md` 行数上限；③ 非 BMP 字符；④ `status/` 新鲜度与「已闭环」未清理；⑤ 悬空引用
  （**文件 + 小节锚点，不看行号**）；⑥ 忽略规则过宽 / 记忆是否真的被忽略；⑦ 仓库级 Skill 是否静默未入库；
  ⑧ `-Backup` 快照（唯一的写操作，写进 `.agents/memory/.backup/`）；⑨ 入库文件不得引用本机专属目录。
  退出码 `0` 无错误 / `1` 有错误（`-Strict` 时警告也算）/ `2` 没找到骨架。
- **`install.ps1 -Check`**：只读比对运行时副本与源的 SHA256，有漂移以退出码 1 结束。
- **`init-memory.ps1 -IgnoreTarget gitignore|exclude|none`**：忽略规则可写进 `.git/info/exclude`
  （本机专用、永不入库）或不写任何规则。
- `CHANGELOG.md`（本文件）+ 骨架版本标记 `memory-skeleton: v1.1`。
- **项目级门槛覆盖**：`AGENTS.md` 里写 `<!-- memory-check: max-agents-lines=130 -->` 或
  `<!-- memory-check: stale-days=14 -->`，`check-memory.ps1` 会按项目自定的阈值检查
  （命令行 `-MaxAgentsLines` / `-StaleDays` 仍可临时覆盖）。用于「入口确实需要更长」这类**有意放宽**，
  门槛与理由都留在项目自己的记忆里，而不是悄悄超标。
- `_local/` 本机私有区（`.gitignore` 已忽略）：kit 自身的评审稿 / 草稿 / 一次性材料。

### 变更

- `memory-hygiene`：新增「会话开始 / 改完记忆先跑 `check-memory`」；「跨会话任务状态 vs 项目内 `status/`」
  的分工判据；「引用写小节锚点、不写行号」；明确机械检查归脚本、本技能只管「内容对不对」。
- `init-memory.ps1`：过宽规则检查现在同时看 `.gitignore` 与 `.git/info/exclude`；若目标已有骨架，
  提示版本差。
- 三个 `.ps1` 带 **UTF-8 BOM** —— Windows PowerShell 5.1 与 PowerShell 7 都能跑；
  **写出来的内容文件仍然是「无 BOM」UTF-8**。
- 文档：`README.md` / `TUTORIAL.md` 补三个脚本分工与 `check-memory` 用法；命名统一为
  「用户级 Skill 目录（`~/.agents/skills/`）」与「项目级记忆目录（`<repo>/.agents/memory/`）」。
- `check-memory.ps1` 四处误报/噪声修正（消费者实测发现）：
  ④ 的「已闭环」只看**状态字段**（`状态: 已闭环`），不再把正文里提到该词的引用当状态；
  ⑤ 「否定语境」扩充到「删除 / 删掉 / 弃用」等记录性失效（例：「**删除** `旧文件.md`」不再算悬空引用）；
  ⑤ 「锚点只命中正文」不再逐条刷屏，改为一行汇总（最多列 3 个例子）；
  ⑦ 若 `.agents/skills/` 是被**点了名的**规则忽略（例 `.agents/skills/`），算「有意忽略」只提示，
  不再报 FAIL（裸 `.agents` 那种过宽规则仍由 ⑥ + ⑦ 报错）。

### 骨架（`memory-template/`）

- **v1.1**（当前）
  - 变更：首行加机器可读版本标记 `<!-- memory-skeleton: v1.1 -->`；维护提示补「引用写小节标题、
    不写行号」与「标记行不要删」。
  - **迁移动作（v1.0 → v1.1）**：① 在 `AGENTS.md` 首行加 `<!-- memory-skeleton: v1.1 -->`；
    ② 顺手在维护提示里补那两条；③ 子文件与目录结构**不用动**。
- **v1.0**
  - 变更：`AGENTS.md` + `.agents/memory/{knowledge,status}`。
  - **迁移动作（更早的扁平结构 → v1.0）**：把项目根的 `knowledge/`、`status/` 移进 `.agents/memory/`，
    见 `TUTORIAL.md` FAQ Q11。

## [1.0.0] - 2026-09-24

### 新增

- 骨架模板 `memory-template/`（`AGENTS.md` + `knowledge×6` + `status×1`）。
- `memory-hygiene` Skill：分层判据（「会不会过期」三问 + 反向判据）/ 格式纪律 / 生命周期 /
  五种腐烂自查表。
- `install.ps1`（镜像部署 + 标记文件来源保护 + `-Prune`）、`init-memory.ps1`
  （绝不覆盖 + `-Force` 先备份；含模板布局守卫）。
- `README.md`（为什么这样设计）、`TUTORIAL.md`（从零到日常 + 排错速查 + FAQ）。
