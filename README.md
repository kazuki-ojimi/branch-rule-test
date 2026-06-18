# branch-rule-test

GitHub Rulesets / Branch Protection と関連 CI 設定の検証用リポジトリ。

## セットアップ

### pre-commit

ローカルでコミット前にファイル系チェック（trailing whitespace / EOF / YAML / JSON）を走らせる。

```bash
pip install pre-commit
pre-commit install
```

フック定義は [`.pre-commit-config.yaml`](.pre-commit-config.yaml) を参照。

CI 側では `.github/workflows/pre-commit.yml`（ファイル系）と `.github/workflows/commit-message-check.yml`（コミットメッセージ）が PR 時に検証する。

## ドキュメント

- [`RULESETS.md`](RULESETS.md) — GitHub Rulesets パラメータのリファレンス
- [`repo-setup/`](repo-setup/) — GitHub リポジトリ設定 + Ruleset を `gh api` ベースで適用するテンプレート
