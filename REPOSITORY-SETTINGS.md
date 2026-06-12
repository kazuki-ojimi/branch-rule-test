# Repository Settings リファレンス

このリポジトリで設定する GitHub リポジトリの一般設定をまとめたリファレンス。**個人開発を前提**に推奨値を示す。チーム開発に切り替える際の変更ポイントも併記する。

Rulesets による branch protection は [`RULESETS.md`](./RULESETS.md) を参照。

## 適用方法

GitHub Web UI から設定する。

1. リポジトリの **Settings** を開く
2. 左メニューから対象セクション（General / Actions / Advanced Security など）を選択
3. 本ドキュメントの推奨値に従って各項目を設定

セクションの並びは左メニューの実際の順序に揃えてある。

## Settings > General

`Settings > General` ページには複数のサブセクションが含まれる。上から順に列挙する。

### General（top）

| 項目                | 推奨・備考                                          |
| ------------------- | --------------------------------------------------- |
| Template repository | ❌ OFF。雛形として他リポジトリ生成に使う場合のみ ON |

### Default branch

| 項目           | 推奨   | 備考                                                                                                  |
| -------------- | ------ | ----------------------------------------------------------------------------------------------------- |
| Default branch | `main` | 変更すると Ruleset の `refs/heads/main` 指定が無効化される。変更時は Ruleset の `target` も追従させる |

### Releases

| 項目                        | 推奨   | 効果                                                                                              |
| --------------------------- | ------ | ------------------------------------------------------------------------------------------------- |
| Enable release immutability | ❌ OFF | release 公開後の assets / tags の改変を禁止。個人開発では未使用。リリース運用を始めたら ON を検討 |

### Features

| 項目                                            | 推奨          | 判断基準                                                                                                           |
| ----------------------------------------------- | ------------- | ------------------------------------------------------------------------------------------------------------------ |
| Wikis                                           | ❌ OFF        | README とリポジトリ内 `docs/` で十分。Wiki は更新導線が分散して放置されやすい                                      |
| Issues                                          | ✅ ON         | ToDo・バグ管理に使う。個人開発でも記録用に有用                                                                     |
| Sponsorships                                    | ❌ OFF        | OSS として公開する場合のみ ON                                                                                      |
| Preserve this repository                        | ✅ ON         | GitHub Archive Program にスナップショットを保存。public のみ有効                                                   |
| Discussions                                     | ❌ OFF        | コミュニティ運営しない限り不要                                                                                     |
| Projects                                        | ❌ OFF / 任意 | GitHub Projects（カンバン）を使う場合のみ ON                                                                       |
| Pull requests                                   | ✅ ON         | PR 機能の有効化。OFF にすると PR を作成・閲覧不可                                                                  |
| └ Pull request permissions: Creation allowed by | `All users`   | PR 作成を許可するユーザー範囲。デフォルト `All users` のままで個人開発・OSS いずれも問題なし。制限しても閲覧は可能 |

### Pull Requests

| 項目                                          | 推奨              | 効果                                                                                      |
| --------------------------------------------- | ----------------- | ----------------------------------------------------------------------------------------- |
| Allow merge commits                           | ✅ ON             | merge commit を許可。Ruleset の `allowed_merge_methods` と一致させる                      |
| └ Default commit message                      | `Default message` | `Merge pull request #N from <branch>` + PR title を記録し、`git log` から PR を辿りやすい |
| Allow squash merging                          | ❌ OFF            | Ruleset 側で許可していないため OFF                                                        |
| Allow rebase merging                          | ❌ OFF            | Ruleset 側で許可していないため OFF                                                        |
| Always suggest updating pull request branches | ✅ ON             | base ブランチが進んでいる時に PR 画面に「Update branch」ボタンを出す                      |
| Allow auto-merge                              | ✅ ON             | 「条件が揃ったら自動 merge」を PR 単位で有効化できる。CI 待ち・Dependabot PR 等で便利     |
| Automatically delete head branches            | ✅ ON             | **merge 後にトピックブランチを自動削除**。手動削除の手間とブランチ一覧の汚れを防ぐ        |

#### 補足

- **merge methods は Ruleset と必ず一致させる**。Ruleset で許可していない方法を General で ON にすると merge ボタンに出てきてしまい混乱の元になる
- `Default commit message` を `Default message` 以外（`Pull request title` 等）にすると、PR 番号が括弧で末尾に付くだけになり、`git log` での PR 紐付けが弱くなる
- `Automatically delete head branches` はリモートブランチのみが対象。ローカルブランチは別途 `git branch -d` または worktree 削除で整理する
- `Allow auto-merge` はリポジトリ設定で ON にしても強制ではなく、PR 単位で明示的に有効化した時のみ動作する

### Commits

| 項目                                                  | 推奨   | 効果                                                                                                        |
| ----------------------------------------------------- | ------ | ----------------------------------------------------------------------------------------------------------- |
| Require contributors to sign off on web-based commits | ❌ OFF | GitHub Web UI 経由のコミット（README 編集等）に DCO 署名（`Signed-off-by`）を必須化。個人開発では不要       |
| Allow comments on individual commits                  | ✅ ON  | コミット単体に対するコメントを許可。デフォルト ON。OFF にしても既存コメントは閲覧・編集・削除可能なまま残る |

### Archives

| 項目                                | 推奨   | 効果                                                                                                      |
| ----------------------------------- | ------ | --------------------------------------------------------------------------------------------------------- |
| Include Git LFS objects in archives | ❌ OFF | LFS 未使用のため OFF。LFS 利用時は ON にして `Download ZIP` 等に LFS 実体を含める。**LFS 通信料金が発生** |

### Pushes

| 項目                                                             | 推奨                 | 効果                                 |
| ---------------------------------------------------------------- | -------------------- | ------------------------------------ |
| Limit how many branches and tags can be updated in a single push | デフォルト（未設定） | 個人開発では制限不要（Preview 機能） |

### Issues

| 項目                                               | 推奨  | 効果                                                                    |
| -------------------------------------------------- | ----- | ----------------------------------------------------------------------- |
| Auto-close issues with merged linked pull requests | ✅ ON | PR に linked issue がある場合、merge 時に該当 issue を自動で close する |

### Danger Zone

通常運用では触らない。実行は不可逆または影響範囲が大きいため、明確な意図がある時のみ操作する。

| 項目                            | 用途                                                                               |
| ------------------------------- | ---------------------------------------------------------------------------------- |
| Change repository visibility    | public ↔ private 切替。private 化すると Secret scanning や fork 等の挙動が変わる   |
| Disable branch protection rules | 旧 Branch protection rules の機能・API を無効化。Rulesets 移行済みなら有効化検討可 |
| Transfer ownership              | 他ユーザー・組織への移管。URL が変わり、ローカル remote URL の更新が必要           |
| Archive this repository         | 読み取り専用化。issues / PR / push がすべて凍結される                              |
| Delete this repository          | 削除。復元不可                                                                     |

## Settings > Actions > General

`Code and automation` カテゴリ。ページ内の各サブセクションごとに **Save** ボタンが分かれている。

### Actions permissions

| 項目                                                     | 推奨                                       | 効果                                                                                |
| -------------------------------------------------------- | ------------------------------------------ | ----------------------------------------------------------------------------------- |
| Actions permissions                                      | `Allow all actions and reusable workflows` | GitHub Marketplace の公開 actions を含めすべて利用可。個人開発・社内利用とも標準的  |
| Require actions to be pinned to a full-length commit SHA | ❌ OFF                                     | actions の参照を SHA pin 必須化。供給網攻撃対策だが、メンテ負荷が大きいため通常 OFF |

### Artifact and log retention

| 項目                       | 推奨             | 効果                                                                         |
| -------------------------- | ---------------- | ---------------------------------------------------------------------------- |
| Artifact and log retention | `90 days`（max） | Actions の artifacts / logs の保持期間。デフォルト最大値の 90 日のままでよい |

### Approval for running fork pull request workflows from contributors

| 項目               | 推奨                                           | 効果                                                                                            |
| ------------------ | ---------------------------------------------- | ----------------------------------------------------------------------------------------------- |
| Fork PR の承認範囲 | `Require approval for first-time contributors` | 初回 contributor の fork PR 由来 workflow に承認必須。secret 漏洩や悪意ある workflow 実行を防止 |

### Workflow permissions

| 項目                                                     | 推奨                                                | 効果                                                                                            |
| -------------------------------------------------------- | --------------------------------------------------- | ----------------------------------------------------------------------------------------------- |
| Workflow permissions                                     | `Read repository contents and packages permissions` | `GITHUB_TOKEN` のデフォルトを Read に絞る。書き込みが必要な job は workflow YAML で個別に grant |
| Allow GitHub Actions to create and approve pull requests | ❌ OFF                                              | Actions から PR 作成・承認を許可。自動 PR ツール（release-please 等）導入時のみ ON              |

## Settings > Advanced Security

`Security and quality` カテゴリ。**個人開発でも有効化推奨**（無料枠で動くものが多い）。各機能ごとに **Enable** ボタンが分かれている。

### Private vulnerability reporting

| 項目                            | 推奨  | 効果                                                                  |
| ------------------------------- | ----- | --------------------------------------------------------------------- |
| Private vulnerability reporting | ✅ ON | 脆弱性を private に報告する窓口を有効化。コミュニティが安全に報告可能 |

### Dependency graph

| 項目             | 推奨  | 効果                                                          |
| ---------------- | ----- | ------------------------------------------------------------- |
| Dependency graph | ✅ ON | 依存パッケージを GitHub が解析。Dependabot 各機能の前提となる |

### Dependabot

| 項目                        | 推奨  | 効果                                                                              |
| --------------------------- | ----- | --------------------------------------------------------------------------------- |
| Dependabot alerts           | ✅ ON | 依存パッケージの脆弱性を検知して通知                                              |
| Dependabot security updates | ✅ ON | 脆弱性のあるパッケージの更新 PR を自動作成                                        |
| Grouped security updates    | ✅ ON | security updates の PR を package manager / directory 単位で1つにまとめる         |
| Dependabot version updates  | 任意  | 定期的に最新版への更新 PR を作る。`.github/dependabot.yml` を別途配置する必要あり |

### Code scanning

| 項目            | 推奨  | 効果                                                                    |
| --------------- | ----- | ----------------------------------------------------------------------- |
| CodeQL analysis | 任意  | セキュリティ脆弱性の静的解析。Actions の minutes を消費                 |
| Other tools     | 任意  | 第三者の code scanning ツールを Actions ワークフローで実行              |
| Copilot Autofix | ✅ ON | CodeQL alerts に対する AI 自動修正案。CodeQL を有効化していれば併用推奨 |

#### Protection rules - Check runs failure threshold

CodeQL が PR の check run として動作する際の失敗判定しきい値。Ruleset の Required status checks と組み合わせて merge ブロックに使う。

| 項目                          | 推奨             | 効果                                                             |
| ----------------------------- | ---------------- | ---------------------------------------------------------------- |
| Security alert severity level | `High or higher` | 重大度 High 以上のセキュリティ alert で check run を fail させる |
| Standard alert severity level | `Only errors`    | 一般 alert は errors のみで check run を fail させる             |

### Secret Protection

| 項目              | 推奨  | 効果                                                                                                                               |
| ----------------- | ----- | ---------------------------------------------------------------------------------------------------------------------------------- |
| Secret Protection | ✅ ON | secret の検知（Secret scanning）と push 時のブロック（Push protection）を一括有効化。public は無料、private は GHAS ライセンス必要 |

### Dependabot version updates の設定例

`Dependabot version updates` を ON にする場合は `.github/dependabot.yml` をリポジトリに置く。

```yaml
version: 2
updates:
  - package-ecosystem: "npm" # 言語に応じて変更
    directory: "/"
    schedule:
      interval: "weekly"
```

## チーム開発への移行時の変更ポイント

| 項目                                                     | 個人 → チーム の変更                                                               |
| -------------------------------------------------------- | ---------------------------------------------------------------------------------- |
| Enable release immutability                              | リリース運用を始めたら ON                                                          |
| Allow auto-merge                                         | 維持（CI 必須化と組み合わせると効果大）                                            |
| Automatically delete head branches                       | 維持                                                                               |
| Require contributors to sign off on web-based commits    | DCO 運用するプロジェクトなら ON                                                    |
| Workflow permissions                                     | Read 維持。書き込みが必要な job のみ個別 grant                                     |
| Allow GitHub Actions to create and approve pull requests | 自動 PR ツール導入時に検討                                                         |
| Collaborators / Teams                                    | `Settings > Collaborators and teams` で追加。Ruleset の Bypass は付与しない        |
| CODEOWNERS                                               | `.github/CODEOWNERS` を配置。Ruleset の `require_code_owner_review` と組み合わせる |
