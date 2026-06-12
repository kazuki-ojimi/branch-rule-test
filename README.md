# branch-rule-test

GitHub Rulesets / Branch Protection と関連 CI 設定の検証用リポジトリ。

## セットアップ

### pre-commit

ローカルでコミット前にファイル系チェック（trailing whitespace / EOF / YAML / JSON）と commit message の Conventional Commits 検証を走らせる。

```bash
pip install pre-commit
pre-commit install                            # pre-commit stage hook
pre-commit install --hook-type commit-msg     # commit-msg stage hook (commitlint用)
```

フック定義は [`.pre-commit-config.yaml`](.pre-commit-config.yaml)、commitlint ルールは [`.commitlintrc.json`](.commitlintrc.json) を参照。

CI 側では `.github/workflows/pre-commit.yml`（ファイル系）と `.github/workflows/commit-message-check.yml`（commitlint）が同じ設定を再利用して PR 時に検証する。

## ドキュメント

- [`RULESETS.md`](RULESETS.md) — GitHub Rulesets パラメータのリファレンス
- [`main-branch-protection/`](main-branch-protection/) — main ブランチ保護 Ruleset の設定と運用方針
