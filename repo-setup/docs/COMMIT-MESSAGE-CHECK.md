# Commit Message Check

`commit-message-check` という status check を main の必須条件に追加する optional ruleset。

## 適用方法

```bash
./apply.sh <owner>/<repo> --profile commit-message-check
```

`../branch-rulesets/commit-message-check.json` を upsert する。同名 Ruleset が無ければ作成、あれば更新（冪等）。

## ねらい

PR の CI で **Conventional Commits 以外のコミット（`fixup!` / `squash!` / `amend!` 含む）を落とす** ことで、main に無駄なコミットを残さない運用に揃える。

- `fixup!` / `squash!` / `amend!` で始まるコミットは type-enum 違反として reject される
- Conventional Commits 形式外の subject は header-format / type-empty 等で reject される

## 対応 Workflow

`../branch-rulesets/commit-message-check.sample-workflow.yml` を `.github/workflows/commit-message-check.yml` として配置する。`wagoid/commitlint-github-action` で PR 内の各コミットメッセージを [commitlint](https://commitlint.js.org/) で検証する。

commitlint のルール本体は適用先リポジトリの `.commitlintrc.json` に置く想定（`@commitlint/config-conventional` を継承し、`defaultIgnores: false` で fixup/squash/merge の自動スキップを無効化する）。

## 設定値の補足

- `strict_required_status_checks_policy: false` — 最新 main を取り込み直してから再チェックは強制せず、PR ブランチの状態のままで status を判定する
- **チーム開発への変更ポイント**: 必要に応じて `strict_required_status_checks_policy` を `true` に上げ、main 取り込み後の再チェックを要求する
