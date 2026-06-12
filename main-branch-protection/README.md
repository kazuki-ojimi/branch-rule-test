# Main Branch Protection

main ブランチを保護する Ruleset の設定内容と運用方針。各パラメータの一般的な意味と適用方法は [`../RULESETS.md`](../RULESETS.md) を参照。

## 設定内容

- 対象: `refs/heads/main`
- enforcement: `active`
- Bypass: なし
- 有効ルール: `creation` / `deletion` / `non_fast_forward` / `pull_request` / `required_status_checks`

PR を merge するには以下を満たす必要がある:

- 全てのレビューコメントが Resolve されていること
- merge 方法は merge commit のみ
- `commit-message-check` の status check が成功していること

## 運用方針

**前提: 個人開発**。チーム開発に切り替える際は、以下に記載した変更ポイントに従って値を更新する。

### Approve 数 0

`required_approving_review_count: 0` で運用。`required_review_thread_resolution: true` は Approve 数に関係なく機能するため、コメントが付いたら必ず解決してから merge する運用となる。

- **チーム開発への変更ポイント**: `required_approving_review_count` を必要な人数に上げる

### `require_last_push_approval` は false

Approve 数 0 でも単独で「最新 push 以降の他者 Approve」を要求する仕様のため、自分の PR に自分で Approve できない個人開発では merge ブロックされてしまう。これを避けるため false にしている。

- **チーム開発への変更ポイント**: `true` に変更する（自分の push を自分で承認できないようにする）

### `dismiss_stale_reviews_on_push` は true

Approve 数 0 の間は dismiss 対象が無く実質効かないが、true にしておくことで設定変更を忘れることを防ぐ。

- **チーム開発への変更ポイント**: 変更不要（チームに切り替えた瞬間に自動的に機能する）

### merge 方法を `merge` のみに限定

`allowed_merge_methods: ["merge"]` で merge commit のみ許可。理由:

- マージコミットで PR 境界が `git log` 上に明示される
- PR 内のコミット粒度をそのまま保持できる（squash だと潰される）
- PR 単位の revert がマージコミット 1 つで完結する

squash や rebase を許可しないのは、運用ブレを防ぎ「履歴の見え方を統一する」ため。

### Bypass actor を設定しない

個人リポジトリでも Bypass を設定せず、自分も含めて PR 経由でのみ main を更新する。ルールの一貫性を優先。

### `commit-message-check` を status check 必須に指定

`.github/workflows/commit-message-check.yml` で `wagoid/commitlint-github-action` を実行し、PR 内の各コミットメッセージを [commitlint](https://commitlint.js.org/) で検証する。ルールはリポジトリルートの `.commitlintrc.json` で `@commitlint/config-conventional` を継承し、`defaultIgnores: false` で fixup / squash / merge 等の自動スキップを無効化している。これにより:

- `fixup!` / `squash!` / `amend!` で始まるコミットは type-enum 違反として reject される
- Conventional Commits 形式外の subject は header-format / type-empty 等で reject される

`strict_required_status_checks_policy: false` で運用。最新 main を取り込み直してから再チェックは強制せず、PR ブランチの状態のままで status を判定する。

- **チーム開発への変更ポイント**: 必要に応じて `strict_required_status_checks_policy` を `true` に上げ、main 取り込み後の再チェックを要求する
