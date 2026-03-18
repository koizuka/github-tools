# GitHub Tools

GitHub関連のユーティリティツール集

## ツール一覧

### list-merged-prs.sh

指定期間にマージされたPull Requestの一覧をMarkdown形式で出力するスクリプト。

#### 依存関係

- [GitHub CLI (`gh`)](https://cli.github.com/)
- [`jq`](https://stedolan.github.io/jq/)
- Bash (Git Bash on Windowsでも動作)

#### 使い方

```bash
# 環境変数でデフォルトリポジトリを設定
export GITHUB_DEFAULT_REPO=koizuka/github-tools
export GITHUB_DEFAULT_BASE_BRANCH=main

# デフォルト（1週間前から、環境変数で設定したリポジトリ）
./list-merged-prs.sh

# 特定の日付から取得
./list-merged-prs.sh --since 2025-12-24

# 別のリポジトリを指定
./list-merged-prs.sh --repo owner/repo --since 2025-12-01

# ヘルプを表示
./list-merged-prs.sh --help
```

#### オプション

- `--repo REPO`: リポジトリ名（デフォルト: `$GITHUB_DEFAULT_REPO` 環境変数、未設定の場合は必須）
- `--since DATE`: 開始日（YYYY-MM-DD形式、デフォルト: 7日前）
- `--help`: ヘルプメッセージを表示

#### 環境変数

- `GITHUB_DEFAULT_REPO`: デフォルトで使用するリポジトリ（例: `owner/repo`）
- `GITHUB_DEFAULT_BASE_BRANCH`: デフォルトのベースブランチ（デフォルト: `main`）

#### 出力形式

```markdown
- [PRタイトル(#番号)](URL)
- [PRタイトル(#番号)](URL)
...
```

PRはマージ日時の古い順（時系列順）でソートされます。

#### 注意事項

Git Bash on Windows環境で文字化けを防ぐため、出力に `| cat` を内部で適用しています。

### list-active-prs.sh

指定期間にアクティブな（コミット追加・コメント追加・レビュー活動のあった）オープンPullRequestの一覧をMarkdown形式で出力するスクリプト。

#### 依存関係

- [GitHub CLI (`gh`)](https://cli.github.com/)
- [`jq`](https://stedolan.github.io/jq/)
- Bash (Git Bash on Windowsでも動作)

#### 使い方

```bash
# 環境変数でデフォルトリポジトリを設定
export GITHUB_DEFAULT_REPO=koizuka/github-tools

# デフォルト（1週間前から、環境変数で設定したリポジトリ）
./list-active-prs.sh

# 特定の日付から取得
./list-active-prs.sh --since 2025-12-24

# 別のリポジトリを指定
./list-active-prs.sh --repo owner/repo --since 2025-12-01

# ヘルプを表示
./list-active-prs.sh --help
```

#### オプション

- `--repo REPO`: リポジトリ名（デフォルト: `$GITHUB_DEFAULT_REPO` 環境変数、未設定の場合は必須）
- `--since DATE`: 開始日（YYYY-MM-DD形式、デフォルト: 7日前）
- `--help`: ヘルプメッセージを表示

#### 環境変数

- `GITHUB_DEFAULT_REPO`: デフォルトで使用するリポジトリ（例: `owner/repo`）

#### 出力形式

```markdown
- [PRタイトル(#番号)](URL)
- [PRタイトル(#番号)](URL)
...
```

PRは最終アクティビティ日時の古い順（時系列順）でソートされます。

#### 注意事項

Git Bash on Windows環境で文字化けを防ぐため、出力に `| cat` を内部で適用しています。

## ライセンス

MIT License
