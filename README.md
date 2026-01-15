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
# デフォルト（1週間前から、n-air-app/n-air-app リポジトリ）
./list-merged-prs.sh

# 特定の日付から取得
./list-merged-prs.sh --since 2025-12-24

# 別のリポジトリを指定
./list-merged-prs.sh --repo owner/repo --since 2025-12-01

# ヘルプを表示
./list-merged-prs.sh --help
```

#### オプション

- `--repo REPO`: リポジトリ名（デフォルト: `n-air-app/n-air-app`）
- `--since DATE`: 開始日（YYYY-MM-DD形式、デフォルト: 7日前）
- `--help`: ヘルプメッセージを表示

#### 出力形式

```markdown
- [PRタイトル(#番号)](URL)
- [PRタイトル(#番号)](URL)
...
```

PRはマージ日時の古い順（時系列順）でソートされます。

#### 注意事項

Git Bash on Windows環境で文字化けを防ぐため、出力に `| cat` を内部で適用しています。

## ライセンス

MIT License
