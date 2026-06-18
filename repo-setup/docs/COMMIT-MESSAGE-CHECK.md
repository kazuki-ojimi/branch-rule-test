# Commit Message Check

`commit-message-check` という status check を main の必須条件に追加する optional ruleset。

## 適用方法

```bash
./apply.sh <owner>/<repo> --profile commit-message-check
```

`../branch-rulesets/commit-message-check.json` を upsert する。同名 Ruleset が無ければ作成、あれば更新（冪等）。

## ねらい

PR の CI で **`fixup!` / `squash!` / `amend!` で始まるコミットが PR に紛れ込むのを落とす** ことで、main に無駄なコミットを残さない運用に揃える。あわせて Conventional Commits 形式 (`<type>(<scope>)?!?: <subject>`) からの逸脱もチェックする。

## 対応 Workflow

`../branch-rulesets/commit-message-check.sample-workflow.yml` を `.github/workflows/commit-message-check.yml` として配置する。`git log` の subject を正規表現で検証する shell スクリプトを `run:` に直接書く構成で、設定ファイルや外部 Action 依存は無い。

検証内容:

- `fixup!` / `squash!` / `amend!` で始まる subject を reject
- Conventional Commits 形式（`<type>(<scope>)?!?: <subject>`、type は build/chore/ci/docs/feat/fix/perf/refactor/revert/style/test）から外れる subject を reject

## 設定値の補足

- `strict_required_status_checks_policy: false` — 最新 main を取り込み直してから再チェックは強制せず、PR ブランチの状態のままで status を判定する
- **チーム開発への変更ポイント**: 必要に応じて `strict_required_status_checks_policy` を `true` に上げ、main 取り込み後の再チェックを要求する
