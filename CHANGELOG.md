# Changelog

## v0.1.0 - 2026-12-24

首个公开版本。

- `scripts/ghrepo-search.ps1`：GitHub 搜索，表格输出，原始 JSON 落盘，默认不输出描述。
- `SKILL.md`：给 AI 客户端的调用规则。
- `tests/render-test.ps1` + `tests/sample-search.json`：离线渲染测试，断言描述 0 泄漏。
- 缓存默认放 `%LOCALAPPDATA%\gh-search-guarded\cache`，并写入 `.gitignore`。
