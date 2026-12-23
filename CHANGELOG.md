# Changelog

## v0.1.1 - 2026-12-24

- 修：`gh` 写到 stderr 的警告会混进 JSON，导致解析失败。现在把 stderr 单独剥离，
  退出码为 0 时只解析 stdout，有警告就提示一行。
- 修：`-Limit` 超过 100 时静默少返回。GitHub 搜索单页上限就是 100，现在会提示并截断。
- 修：`-Limit 0` 或负数以前会走到"没有结果"，现在直接报参数错误。

## v0.1.0 - 2026-12-24

首个公开版本。

- `scripts/ghrepo-search.ps1`：GitHub 搜索，表格输出，原始 JSON 落盘，默认不输出描述。
- `SKILL.md`：给 AI 客户端的调用规则。
- `tests/render-test.ps1` + `tests/sample-search.json`：离线渲染测试，断言描述 0 泄漏。
- 缓存默认放 `%LOCALAPPDATA%\gh-search-guarded\cache`，并写入 `.gitignore`。
