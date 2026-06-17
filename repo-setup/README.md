# repo-setup

GitHub リポジトリの設定 + Ruleset を `gh api` ベースで適用するテンプレート。個人開発でもチーム開発でも、Ruleset を選択することで運用形態に合わせられる。

このディレクトリ一式をコピーして `./apply.sh <owner>/<repo>` を実行するだけで、複数リポジトリに同じ設定を展開できる。state や tfstate のような台帳ファイルは持たない。

## 前提

- `gh` CLI が認証済み（`gh auth status` で `Logged in` 状態）
- `gh` トークンのスコープに `repo` を含むこと（`gh auth status -t` で確認）
- `jq` がインストール済み

## 使い方

### 対話セットアップ（推奨）

引数を覚えずに進めたい場合は `setup.sh` を使う。target / template / optional ruleset を順番に質問し、Template と optional ruleset は **GitHub 上にある is_template リポジトリ** や **`branch-rulesets/*.json`**（default を除く）から候補が動的に列挙されるので番号で選ぶだけで済む。最後に dry-run → 本適用の流れで実行可否を確認する。

```bash
./setup.sh
```

### コマンドライン直叩き

```bash
# ベースのみ適用
./apply.sh <owner>/<repo>

# Optional ruleset を重ねがけ (複数指定可)
./apply.sh <owner>/<repo> --profile python
./apply.sh <owner>/<repo> --profile commit-message-check --profile python

# Template Repository からファイル雛形ごと新規作成
./apply.sh <owner>/<new-repo> --template <owner>/<template-repo>
./apply.sh <owner>/<new-repo> --template <owner>/python-template --profile python

# 適用前に差分を確認 (API 書き込みは行わない)
./apply.sh <owner>/<repo> --dry-run
./apply.sh <owner>/<repo> --dry-run --profile python
```

GitHub API は冪等な PATCH / PUT で構成されているため、同じコマンドを何度実行しても結果は同じ状態に収束する。Ruleset だけは ID ベースなので、スクリプト内で「同名の Ruleset を検索 → 無ければ create / あれば update」の upsert を行っている。

### `--dry-run` の挙動

- **General settings**: `gh api GET /repos/{owner}/{repo}` で現状を取得し、`settings.json` で指定されているキーパスのみを抽出して `diff -u` で差分表示（一致時は `(no diff)`）
- **Dependabot / Actions / Ruleset**: 副作用が単純なため、実差分は出さずに「これから何をするか」を `(would PUT ...)` / `(would create|update: <name>)` の形でサマリ表示
- 新規リポジトリ（未作成）の場合、後続ステップは「リポジトリ作成後に実行される予定」とのみ表示

## ファイル構成

| ファイル / ディレクトリ | 内容                                                                                                                 |
| ----------------------- | -------------------------------------------------------------------------------------------------------------------- |
| `setup.sh`              | 対話式ヘルパー。target / template / optional ruleset を順に質問して `apply.sh` を呼ぶ                                |
| `apply.sh`              | 各エンドポイントに JSON を投げて設定を適用するスクリプト                                                             |
| `settings.json`         | リポジトリ一般設定（`PATCH /repos/{owner}/{repo}`）                                                                  |
| `actions.json`          | GitHub Actions permissions（`PUT /repos/{owner}/{repo}/actions/permissions`）                                        |
| `branch-rulesets/`      | Ruleset 定義一式。`apply.sh` の `DEFAULT_RULESETS` に含まれる名前は常時適用、それ以外は `--profile <name>` で opt-in |
| `docs/`                 | 各 Ruleset の値の根拠・運用方針・チーム移行ガイド                                                                    |

## 適用内容

`apply.sh` は以下を順に実行する:

1. **Ensure repository exists** — 対象リポジトリが無ければ public + README 付きで作成する（`POST /user/repos` または `POST /orgs/{org}/repos`）。`--template` 指定時は `POST /repos/{template_owner}/{template_repo}/generate` でテンプレートから生成する
2. **General settings** — `settings.json` を `PATCH /repos/{owner}/{repo}` に投げる
3. **Dependabot alerts** — `PUT /repos/{owner}/{repo}/vulnerability-alerts`
4. **Dependabot security updates** — `PUT /repos/{owner}/{repo}/automated-security-fixes`
5. **Actions permissions** — `actions.json` を `PUT /repos/{owner}/{repo}/actions/permissions` に投げる
6. **Rulesets** — `DEFAULT_RULESETS` + `--profile <name>` で集めた `branch-rulesets/<name>.json` の `rulesets` 配列を順に upsert（重複は除去）

新規リポジトリは `auto_init=true` で作成するため、初期コミット（README.md のみ）が GitHub 側で自動生成される。これにより main ブランチが存在する状態になり、その後の Ruleset 適用が成立する。

## Template Repository

`--template <owner>/<template-repo>` を指定すると、GitHub の Template Repository 機能でファイル雛形ごと新規リポジトリを生成する（API: `POST /repos/{template_owner}/{template_repo}/generate`）。

利用前提:

- 雛形リポジトリを別途用意し、GitHub の **Settings > General > Template repository** をオンにしておく
- 雛形側に `.github/workflows/*.yml` / `pyproject.toml` / `.gitignore` 等の初期ファイルを置く

これにより「ファイル雛形 (Template Repository が提供)」と「設定・Ruleset (このスクリプトが適用)」を責務分離できる。例: Python リポジトリを 1 コマンドでセットアップする:

```bash
./apply.sh kazuki-ojimi/my-py-app --template kazuki-ojimi/python-template --profile python
```

制約:

- `--template` は **新規作成時のみ**有効。既存リポジトリに対して指定した場合は警告を出して無視する（既存のファイル群を Template Repository から「後付けで取り込む」API は GitHub に存在しない）
- 後付けで雛形ファイルを取り込みたい場合は、雛形リポジトリから手動で `git clone` → 必要ファイルを copy するなど別フローが必要

## Ruleset の構造

`branch-rulesets/` 配下は全 Ruleset をフラットに置く。常時適用 / opt-in の区別は **`apply.sh` 冒頭の `DEFAULT_RULESETS` 配列** で表現する:

```bash
# apply.sh
DEFAULT_RULESETS=("main-protection")
```

- `DEFAULT_RULESETS` に含まれる名前 (例: `main-protection`) → 常時適用される（`branch-rulesets/main-protection.json` を読む）
- それ以外 (例: `python`) → `--profile python` を指定された時のみ適用される

ファイルフォーマット:

```jsonc
{
  "rulesets": [
    {
      /* GitHub API POST /repos/{owner}/{repo}/rulesets のペイロード */
    },
  ],
}
```

1 ファイルに複数 Ruleset を入れることも可能。`name` キーで upsert される。

GitHub Rulesets は同じブランチに複数適用可能で、各ルールは **「最も制限の強いものが採用」** されるため、追加の Ruleset は「default を上書き」ではなく「default に追加で重ねる」発想で書く。

複数 Ruleset が同じブランチに当たる場合のマージ挙動:

| 項目                              | マージ結果                                  |
| --------------------------------- | ------------------------------------------- |
| `required_status_checks`          | 全 Ruleset の union（重複除去）             |
| `required_approving_review_count` | 最大値が採用される                          |
| `non_fast_forward` / bool 系      | いずれかが true なら適用                    |
| `pull_request` の各フラグ         | いずれかが true なら適用                    |
| `bypass_actors`                   | OR で結合（どれかに該当すれば bypass 可能） |

### 同梱の Ruleset

- **default (常時適用)**
  - [`branch-rulesets/main-protection.json`](branch-rulesets/main-protection.json) — main ブランチの保護（PR 必須 / merge commit のみ等。運用方針は [`docs/BRANCH-PROTECTION.md`](docs/BRANCH-PROTECTION.md)）
- **optional (`--profile` 指定で適用)**
  - [`branch-rulesets/commit-message-check.json`](branch-rulesets/commit-message-check.json) — Conventional Commits + `fixup!` / `squash!` / `amend!` 禁止の commit メッセージ検証を必須化（運用方針は [`docs/COMMIT-MESSAGE-CHECK.md`](docs/COMMIT-MESSAGE-CHECK.md)）
    - 対応サンプル Workflow: [`branch-rulesets/commit-message-check.sample-workflow.yml`](branch-rulesets/commit-message-check.sample-workflow.yml)（`wagoid/commitlint-github-action` ベース）
  - [`branch-rulesets/python.json`](branch-rulesets/python.json) — Python 用。`lint` / `test` を main の必須 status check として追加
    - 対応サンプル Workflow: [`branch-rulesets/python.sample-workflow.yml`](branch-rulesets/python.sample-workflow.yml) — **uv 前提**（`lint` Job = ruff format/check + pyright、`test` Job = pytest）
    - `pyproject.toml` / `.python-version` 等のフル雛形は別途 Python 用 Template Repository に配置する想定。`--template <owner>/python-template --profile python` で組み合わせて使う

### Workflow と optional ruleset の整合

`required_status_checks` の `context` は GitHub Actions の **Job 名** と一致させる必要がある。一致しないと PR は「Expected status to be reported」の状態でマージ不能のまま待機する。

optional 側で要求した context を提供する Workflow ファイルは、**Template Repository 側の `.github/workflows/` に置く** のが運用の本筋。`branch-rulesets/<name>.sample-workflow.yml` はそのコピー元として使うサンプル。

`<name>` を使う想定の Template Repository を作る手順:

1. 別途リポジトリを 1 つ作って **Settings > General > Template repository** をオン
2. `.github/workflows/<name>.yml` として `branch-rulesets/<name>.sample-workflow.yml` の内容を配置
3. `pyproject.toml` / `.commitlintrc.json` 等の言語・規約側雛形も置く
4. `./apply.sh <owner>/<new-repo> --template <owner>/<template-repo> --profile <name>` で新規セットアップ

## 設計方針

- [`docs/BRANCH-PROTECTION.md`](docs/BRANCH-PROTECTION.md) — main branch protection ruleset の運用方針
- [`docs/COMMIT-MESSAGE-CHECK.md`](docs/COMMIT-MESSAGE-CHECK.md) — commit-message-check ruleset の運用方針

## GitHub API で扱えない / このテンプレートで扱わない設定

以下の項目は API 自体が公開されていない、または個人開発では設定不要のため、必要に応じて Web UI から設定する:

- Settings > General > Features > Sponsorships
- Settings > General > Features > Preserve this repository（public は自動）
- Settings > General > Features > Pull request permissions: Creation allowed by
- Settings > General > Releases > Enable release immutability
- Settings > General > Pushes > Limit how many branches and tags can be updated in a single push
- Settings > General > Issues > Auto-close issues with merged linked pull requests
- Settings > Actions > General > Artifact and log retention
- Settings > Actions > General > Approval for running fork pull request workflows from contributors
- Settings > Advanced Security > Private vulnerability reporting
- Settings > Advanced Security > Dependabot > Grouped security updates
- Settings > Advanced Security > Code scanning > CodeQL analysis / Copilot Autofix / Check runs failure threshold

## ドリフト検出

スクリプト方式は state を持たないため、リポジトリ側の現状とテンプレートの差分は自前で確認する必要がある。基本的には `apply.sh` を再実行して上書きで揃える運用とし、差分が気になる場合は対応する `gh api GET` でレスポンスを取って `diff` するのが手早い。
