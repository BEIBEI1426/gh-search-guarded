---
name: gh-search-guarded
description: 在 GitHub 上找项目、找库、找同类开源实现时使用。只回结构化摘要（仓库名/star/语言/更新时间），绝不把仓库描述、README、issue 正文放进对话，避免外部内容触发服务商审核导致对话断流。触发词：GitHub 上搜、有没有开源项目、找类似的库、awesome、参考实现、搜仓库。
---

# GitHub 搜索（带护栏）

## 为什么

仓库描述、README、issue 正文是不可控外部内容。原样放进上下文，可能触发模型服务商的
输入内容审核（典型报错：`Input text data may contain inappropriate content`），
后果是整段对话之后每条消息都断流，重试无效，只能换新会话。

## 铁律

1. 不要用 `gh search`、`gh api search/...` 直接把结果贴进对话。
2. 需要细节时用 `-Open N` 展开，描述默认仍然省略。
3. 用户要 README / issue 原文时，说明风险，建议落盘成文件让用户自己打开。
4. 搜不到就说搜不到，不要为了凑数去抓网页原文。

## 怎么用

```powershell
pwsh -NoProfile -File "<本技能目录>\scripts\ghrepo-search.ps1" -Query "关键词" -Limit 15
```

参数：

- `-Limit`：条数，默认 15
- `-Sort`：`stars`（默认）/ `forks` / `updated`
- `-MinStars`：过滤低星
- `-Open N`：展开第 N 条（不含描述）
- `-ShowDescription`：只有用户明确要求时才加，只输出 60 字
- `-NoCache`：不落盘

## 中招之后

- 不要重试，重试只会重复同样的历史。
- 换新会话再问，或者把问题改写成不含该内容的描述。
