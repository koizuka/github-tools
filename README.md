# GitHub Tools

GitHub関連のユーティリティツール集

## ツール一覧

### list-prs.sh

指定期間のPull RequestやReleaseの一覧をMarkdown形式で出力するスクリプト。
サブコマンドでオープン中のアクティブPR（`active`）、マージ済みPR（`merged`）、公開済みReleases（`released`）を切り替えられます。

#### 依存関係

- [GitHub CLI (`gh`)](https://cli.github.com/)
- [`jq`](https://stedolan.github.io/jq/)
- Bash (Git Bash on Windowsでも動作)

#### 使い方

```bash
# 環境変数でデフォルトリポジトリを設定
export GITHUB_DEFAULT_REPO=koizuka/github-tools
export GITHUB_DEFAULT_BASE_BRANCH=main  # merged サブコマンドで使用

# アクティブなオープンPR（デフォルト: 1週間前から）
./list-prs.sh active

# マージ済みPR（デフォルト: 1週間前から）
./list-prs.sh merged

# 特定の日付から取得
./list-prs.sh active --since 2025-12-24
./list-prs.sh merged --since 2025-12-24

# N日前・N週間前から取得
./list-prs.sh active --days 14
./list-prs.sh merged --weeks 2

# 別のリポジトリを指定
./list-prs.sh merged --repo owner/repo --since 2025-12-01

# 公開済みReleaseを一覧表示（--repo を複数指定すると日付順にまとめられる）
./list-prs.sh released --repo owner/repo-a --repo owner/repo-b --weeks 2

# ヘルプを表示
./list-prs.sh --help
```

#### サブコマンド

- `active`: コミット追加・コメント・レビューなどのアクティビティがあったオープンPRを一覧表示
- `merged`: マージされたPRを一覧表示
- `released`: 公開済み（draft除く、prerelease含む）Releaseを一覧表示。`--repo` を複数指定すると全リポジトリ分を公開日順の1つのリストにまとめる

#### オプション

- `--repo REPO`: リポジトリ名（デフォルト: `$GITHUB_DEFAULT_REPO` 環境変数、未設定の場合は必須）。`released` では複数回指定可能
- `--since DATE`: 開始日（YYYY-MM-DD形式、デフォルト: 7日前）。時刻は指定できず、比較時に現在時刻（UTC）が補完されるため「N日/N週間前の今ごろから」という意味になる
- `--days N`: N日前から取得（`--since` の代わりに指定）
- `--weeks N`: N週間前から取得（`--since` の代わりに指定）
- `--help`: ヘルプメッセージを表示

#### 環境変数

- `GITHUB_DEFAULT_REPO`: デフォルトで使用するリポジトリ（例: `owner/repo`）
- `GITHUB_DEFAULT_BASE_BRANCH`: `merged` サブコマンドのデフォルトベースブランチ（デフォルト: `main`）

#### 出力形式

`active`/`merged` はPRのタイトルprefixとGitHub labelによって自動的にグループ分けされ、2レベルのネストしたリストで出力されます。

```markdown
- 開発
  - [開発: 新機能A(#12)](URL)
- 修正
  - [修正: バグ修正B(#13)](URL)
- その他
  - [prefix無しのPR(#14)](URL)
- 依存更新･整理
  - [bump foo from 1.0 to 2.0(#10)](URL)
```

**グループ分けルール:**

- GitHub label `dependencies` あり → 「依存更新･整理」（常に末尾）
- タイトルが `prefix: ...` の形式 → prefixをグループ名として使用
- どちらにも該当しない → 「その他」

`released` はグループ分けせず、公開日時の古い順にリンクのみのフラットなリストで出力します（リンクテキストはRelease名。無い場合はタグ名）。

```markdown
- [Release 1.2.3](URL)
- [v0.9.0](URL)
```

**ソート順:**

- `active`: 最終アクティビティ日時の古い順（コメント・レビュー・updatedAtのうち最新）
- `merged`: マージ日時の古い順
- `released`: 公開日時（publishedAt）の古い順

#### 注意事項

Git Bash on Windows環境で文字化けを防ぐため、出力に `| cat` を内部で適用しています。

### all.sh

複数リポジトリの released/merged/active PR をまとめて出力するラッパースクリプト。
内部で `list-prs.sh` を複数回呼び出し、結果をインデントして連結します。

```bash
# デフォルト（1週間分）
./all.sh

# 2週間分をまとめて取得（list-prs.sh へオプションを透過）
./all.sh --weeks 2
./all.sh --days 14
```

`all.sh` に渡した追加オプション（`--since` / `--days` / `--weeks` など）はそのまま各 `list-prs.sh` 呼び出しに引き渡されます。対象リポジトリはスクリプト内にハードコードされています。

## ライセンス

MIT License
