# Contributing

Contributions are welcome. Please read this guide before opening a pull request.

## Getting Started

1. Fork the repository and clone your fork.
2. Create a feature branch from `main`:
   ```bash
   git checkout -b feat/your-feature
   ```
3. Make your changes.
4. Push to your fork and open a pull request.

## Code Style

- **Shell scripts**  -  follow the conventions in `copilot-local.sh`:
  - `set -Eeuo pipefail` at the top of every script
  - All log output to stderr; stdout reserved for data (e.g. `--list-models`)
  - Long-form `--flag` options; short forms for common flags only
  - Variables quoted at all use sites
- **Python**  -  Python 3.11+, type hints on all functions, PEP 8, f-strings
- **Markdown**  -  blank lines before and after headings, lists, and code blocks;
  language specified on all fenced code blocks; files end with a single newline

## Commit Messages

Use the [Conventional Commits](https://www.conventionalcommits.org/) format:

```
feat|fix|docs|chore|refactor|test[(scope)]: short description
```

Examples:

```
feat(copilot-local): add LM Studio backend support
fix(searxng-mcp): handle empty result sets without crashing
docs: update README with llama.cpp base-url example
```

## Pull Request Checklist

- [ ] Changes are limited to the stated purpose  -  no unrelated refactoring
- [ ] Shell scripts pass `shellcheck` without errors
- [ ] New flags/options are documented in `usage()` and the README
- [ ] `CHANGELOG.md` updated under `[Unreleased]`
- [ ] No secrets, personal paths, or machine-specific values in tracked files

## Reporting Issues

Please use the GitHub issue tracker. Include:

- Operating system and shell version
- Backend type (Ollama / llama.cpp / LM Studio) and version
- The exact command you ran (redact any API keys)
- Full error output (stderr included)

## Security Issues

Do **not** open a public issue for security vulnerabilities. See [SECURITY.md](SECURITY.md).
