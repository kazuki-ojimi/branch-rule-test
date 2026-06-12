# Rulesets リファレンス

このリポジトリで使用する GitHub Rulesets のパラメータ仕様と運用検討項目をまとめた汎用リファレンス。各 Ruleset の具体的な設定内容と運用方針は、それぞれのディレクトリ配下の `README.md` を参照。

## 適用方法

GitHub Web UI から設定する。

1. リポジトリの **Settings** を開く
2. 左メニュー **Rules > Rulesets** を選択
3. **New ruleset > New branch ruleset** をクリック（既存編集の場合は一覧から対象を選択して **Edit**）
4. **Ruleset Name**: 対応するディレクトリ名と一致させる（例: `Main Branch Protection`）
5. **Enforcement status**: `Active` を選択（無効化したい場合は `Disabled`）
6. **Target branches**: `Include default branch` または `Include by pattern` で対象を指定
7. **Bypass list**: 必要な場合のみ追加
8. **Branch rules**: 各 Ruleset の README.md を参照しつつチェック
9. **Create** で保存

## ルールタイプ

| ルール             | 効果                                                                 |
| ------------------ | -------------------------------------------------------------------- |
| `creation`         | 対象ブランチの新規作成を禁止                                         |
| `deletion`         | 対象ブランチの削除を禁止                                             |
| `non_fast_forward` | force push 禁止（非 fast-forward push をブロック）                   |
| `update`           | ブランチへの一切の更新を禁止（PR merge も含む。bypass actor のみ可） |
| `pull_request`     | PR 経由のみ merge 許可（詳細はサブパラメータ参照）                   |

## `pull_request` サブパラメータ

| パラメータ                          | 効果                                                                                               |
| ----------------------------------- | -------------------------------------------------------------------------------------------------- |
| `required_approving_review_count`   | 必要な Approve 数。0 なら Approve 不要                                                             |
| `required_review_thread_resolution` | レビューコメントの未解決スレッドがあると merge 不可                                                |
| `dismiss_stale_reviews_on_push`     | 新 commit が push されると既存 Approve を dismiss。Approve 0 の間は dismiss 対象が無く実質効かない |
| `require_last_push_approval`        | 最新 push 以降の他者 Approve が必要。**Approve 0 でも単独で Approve 必須化を引き起こす**           |
| `require_code_owner_review`         | CODEOWNERS によるレビュー必須化                                                                    |
| `allowed_merge_methods`             | 許可する merge 方法。`merge` / `squash` / `rebase` から選択（配列）                                |
| `required_reviewers`                | 指定したユーザー・チームからの Approve を必須化                                                    |

### 有効な Approve の条件

`required_approving_review_count` でカウントされる Approve は以下を満たすものに限る。

- リポジトリへの **Write 権限以上** を持つユーザーからの Approve
- かつ **PR Author 自身ではない**（GitHub 仕様で自分の PR には Approve 不可）

外部ユーザーは Approve 送信は可能だが必須数にはカウントされない。

### merge 方法の比較

| 方法     | 履歴                         | コミット粒度 | PR 境界                 | revert              |
| -------- | ---------------------------- | ------------ | ----------------------- | ------------------- |
| `merge`  | 非線形（マージコミット付き） | ✅ 完全保持  | ✅ マージコミット       | マージコミット 1 つ |
| `squash` | 線形（1PR=1コミット）        | ❌ 圧縮      | △ コミット末尾の `(#N)` | 1 コミット          |
| `rebase` | 線形                         | ✅ 保持      | ❌ 境界消失             | 複数コミット個別    |

## 将来導入を検討する項目

CI/CD やデプロイ環境を整えたタイミングで導入候補となる項目。

### Require status checks to pass

- 効果: 指定した GitHub Actions などの CI チェックが成功している PR のみ merge 可能
- 導入条件: テスト / Lint / 型チェック等のワークフローを GitHub Actions に追加した時点
- 設定例: `test`, `lint`, `typecheck` などのジョブ名を必須チェックに指定
- 関連オプション: `strict`（Require branches to be up to date before merging）— 最新の main を取り込んでから再チェック必須化

### Require deployments to succeed

- 効果: 指定した GitHub Environment への最新デプロイが成功状態でないと PR を merge できない
- 導入条件: `staging` などの Environment を定義し、PR ベースでデプロイするワークフローを整備した時点
- 用途例:
  - `staging` で動作確認できた PR のみ main へ merge
  - preview 環境のビルドが通った PR のみ merge 可
- 設定手順:
  1. Settings > Environments で対象環境を作成
  2. Actions ワークフローで `environment: <name>` を指定したデプロイ job を用意
  3. Ruleset で対象 Environment を指定

### Require code scanning results

- 効果: Code Scanning（CodeQL 等）が PR に対して走り、指定した重大度以上のアラートが無いことを merge 条件にする
- 導入条件:
  - リポジトリで Code Scanning を有効化
  - CodeQL workflow または同等のスキャナを GitHub Actions に追加
- 設定項目:
  - `tool`: 対象ツール（CodeQL、または SARIF アップローダー）
  - `security_alerts_threshold`: セキュリティアラートで block する重大度（none / errors / errors_and_warnings / all）
  - `alerts_threshold`: 一般アラートで block する重大度
- 用途: SQL インジェクション・認証回避・XSS 等のセキュリティ脆弱性を merge 前に検出して止める
- 補足: public リポジトリは無料、private は GitHub Advanced Security ライセンスが必要

### Require code quality results

- 効果: 静的解析ツールが指摘した品質問題（複雑度・保守性・重複等）のうち、指定した severity 以上があれば merge を block
- 導入条件:
  - Code Quality 分析を行うツールを CI に組み込む（Code Climate / SonarCloud 等）
  - 解析結果を GitHub にアップロードする連携を整備
- 設定項目: ブロックする severity levels（critical / high / medium / low / note）
- 用途: バグではないが「読みづらい」「複雑すぎる」コードの merge を防ぐ

### Automatically request Copilot code review

- 効果: PR 作成時に自動で Copilot を Reviewer として追加し、コードレビューコメントを残させる
- 性質: **merge ブロック系ではなく自動化補助**。レビューの必須化ではない
- 導入条件:
  - PR Author が Copilot へのアクセス権を持つ（Copilot Pro / Business / Enterprise）
  - Premium requests quota（高機能モデル使用枠）が残っている
- 用途: 個人開発でレビュアーが居ない場合でも、typo・明らかなバグ・改善提案を機械的に受けられる
