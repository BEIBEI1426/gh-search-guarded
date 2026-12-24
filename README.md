# gh-search-guarded

**一句话**：在 GitHub 上搜项目，只把仓库名、star、语言、更新时间交给 AI，原始 JSON 留在本地。

## 它解决什么问题

用国内中转（阿里云百炼、各类国产网关）跑 Codex / Claude Code 的人，迟早会碰到这个：

1. 让 AI 去 GitHub 搜一个项目；
2. 搜索结果里的仓库描述带着某些内容；
3. 下一轮请求被服务商内容审核拦下，报 `Input text data may contain inappropriate content`；
4. 之后这个对话**每条消息都断**，重试没用，只能换新会话。

因为 Agent 每轮都会把整段历史重发给模型，一条脏内容进过一次上下文，就会一直被重发。

本工具的做法很朴素：搜索在本地跑，原始 JSON 落盘，屏幕上只出现结构化表格。
模型看到的是

```
# 仓库                          Star 语言       最后更新   归档
1 iawia002/lux                  31912 Go         2026-03-29 否
2 nilaoda/BBDown                13802 C#         2026-05-14 是
```

而不是一段几百字的仓库简介。

## 它不是什么

**它不绕过任何审核。** 被判定违规的内容照样会被拦，本工具没有修改请求、没有替换关键词、
没有伪造上下文。它做的事情只有一件：不把无关的大段外部文本塞进上下文。

如果你要找的是"让模型无视规则"的方案，这个工具帮不上，也不打算帮。

## 快速开始

需要：Windows + PowerShell 5.1 以上。推荐装 [GitHub CLI](https://cli.github.com/) 并 `gh auth login`（搜索限额约 30 次/分钟）；没装 gh 也能跑，会自动退回未认证 GitHub API（约 10 次/分钟）。

（仓库里的 `.ps1` 全部保存为 UTF-8 with BOM，否则 Windows PowerShell 5.1 会把中文读成乱码并报语法错。）

```powershell
git clone https://github.com/BEIBEI1426/gh-search-guarded.git
cd gh-search-guarded
pwsh -NoProfile -File .\scripts\ghrepo-search.ps1 -Query "powershell json" -Limit 10
```

看某一条的详情（不含描述）：

```powershell
pwsh -NoProfile -File .\scripts\ghrepo-search.ps1 -Query "powershell json" -Open 2
```

## 参数

| 参数 | 说明 | 默认 |
| --- | --- | --- |
| `-Query` | 搜索关键词 | 必填（用 `-FromFile` 时可不填） |
| `-Limit` | 返回条数 | 15 |
| `-Sort` | `stars` / `forks` / `updated` / `help-wanted-issues` | `stars` |
| `-MinStars` | 过滤低星仓库 | 0 |
| `-Open N` | 展开第 N 条详情（不含描述） | 0 |
| `-ShowDescription` | 展开时显示 60 字描述（有风险） | 关 |
| `-CacheDir` | 原始 JSON 保存位置 | `%LOCALAPPDATA%\gh-search-guarded\cache` |
| `-NoCache` | 不落盘 | 关 |
| `-FromFile` | 直接渲染已保存的 JSON（离线/测试用） | 空 |

## 缓存与隐私

- 原始 JSON（含仓库描述）默认存到 `%LOCALAPPDATA%\gh-search-guarded\cache`，不在仓库目录里。
- `cache/` 已写进 `.gitignore`，但仍然**不要**手动把缓存文件提交或发给别人。
- 脚本不读取、不保存任何凭据；认证完全交给 `gh` 自己管理。

## 作为 AI 技能使用

把 `SKILL.md` 和 `scripts/` 放进 AI 客户端的技能目录，例如
`~/.codex/skills/gh-search-guarded/`。之后在对话里说"去 GitHub 上找找有没有类似的项目"，
模型会按 `SKILL.md` 的规则调用脚本，而不是直接跑 `gh search`。

再稳一点：在全局规则（如 `~/.codex/AGENTS.md`）里加一句"GitHub 找项目一律走
gh-search-guarded 技能，禁止把仓库描述贴进对话"。

## 测试

```powershell
pwsh -NoProfile -File .\tests\render-test.ps1
```

离线跑，不联网。它断言三件事：仓库行存在、语言与归档列正确、描述原文 0 泄漏。

## English

Search GitHub without poisoning your context. The script keeps the raw JSON on disk
(in `%LOCALAPPDATA%`) and prints only a table: repo, stars, language, last push, archived.
Descriptions, READMEs and issue bodies never reach the model unless you explicitly ask
with `-ShowDescription`. It does not bypass any moderation; it just stops feeding
unrelated third-party text into the conversation.

## License

MIT
