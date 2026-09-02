# CLAUDE.md

このファイルは、このリポジトリで作業する Claude Code (claude.ai/code) 向けのガイドです。

## 概要

GitHub の Pull Request 一覧を取得・整形するための Bash スクリプト集です。

## 構成

- `list-prs.sh` — 本体。指定リポジトリの `active`（アクティビティのあるオープンPR）、`merged`（マージ済みPR）、`released`（公開済みRelease）を取得し、Markdown形式のリストとして出力する。`released` のみ `--repo` を複数指定でき、複数リポジトリ分を公開日時順の1つのフラットなリストにまとめる
- `all.sh` — `list-prs.sh` を複数リポジトリ・複数モードで呼び出すラッパー。対象リポジトリはスクリプト内にハードコードされている。受け取った引数（`--since`/`--days`/`--weeks` など）は各 `list-prs.sh` 呼び出しへそのまま透過する
- `README.md` — 利用者向けドキュメント（使い方・オプション一覧）

## 依存関係

- [GitHub CLI (`gh`)](https://cli.github.com/) — `gh auth login` 済みであること
- [`jq`](https://stedolan.github.io/jq/) — PRデータのフィルタ・グループ化・整形に使用
- Bash（Git Bash on Windows でも動作）

## 実装上の注意点

- **エンコーディング**: Windows の Git Bash / Windows Terminal での文字化けを避けるため、`LANG`/`LC_ALL` を `C.UTF-8` に、`NO_COLOR=1` で `gh` のカラー出力を無効化している。jq の出力もパイプの末尾で `| cat` を通して文字化けを回避している
- **`date` コマンドの互換性**: GNU date（Linux/Git Bash）と BSD date（macOS）で構文が異なるため、`date --version` の成否で分岐して両対応している
- **時刻の扱い**: GitHub API のタイムスタンプ（`updatedAt`/`mergedAt` 等）は UTC の ISO 8601（`...Z`）。`--since` は日付のみ受け付け、比較時に `date -u +%H:%M:%S` で現在時刻(UTC)を補完してから文字列比較している（辞書順比較でISO8601同士は正しく大小比較できる）
- **PRのグループ化ロジック**（`list-prs.sh` の jq フィルタ内、`active`/`merged` のみ）:
  - `dependencies` ラベル → 「依存更新･整理」（常に末尾）
  - タイトルが `prefix: ...` 形式 → prefix をグループ名に
  - それ以外 → 「その他」
- **ソート順**: `active` は最終アクティビティ（コメント・レビュー・updatedAtの最新）の古い順、`merged` はマージ日時の古い順、`released` は公開日時（publishedAt）の古い順
- `active` モードは GraphQL のノード数制限（authors connection の組み合わせ爆発）を避けるため `commits` フィールドを取得していない
- `released` モードはグループ化せずフラットなリストで出力する。`gh release list` の JSON にはリポジトリ名やURLが含まれないため、複数 `--repo` 分の結果を jq でリポジトリ名を付与しつつ配列結合し、URLは `https://github.com/{repo}/releases/tag/{tagName}` を組み立てて使用している。draft は `--exclude-drafts` で除外、prerelease は含める
- `released` モードは複数リポジトリへの `gh release list` 呼び出しをバックグラウンドジョブで並列実行してレイテンシを短縮している。`--limit` は速度優先で10件に絞っているため、`--since`/`--days`/`--weeks` で指定した期間がその件数より遠くまで遡る場合、古いリリースが取得されず一覧から漏れる（エラーにはならず静かに欠落する）

## 動作確認方法（テストフレームワークなし）

自動テストは無いため、`gh` で実際にリポジトリへ問い合わせて目視確認する。

```bash
export GITHUB_DEFAULT_REPO=owner/repo

# ヘルプが最新オプションを反映しているか
./list-prs.sh --help

# 基本動作
./list-prs.sh active
./list-prs.sh merged --weeks 2
./list-prs.sh released --repo owner/repo-a --repo owner/repo-b --weeks 2

# 複数リポジトリまとめ
./all.sh --days 14

# 異常系（エラー終了すること）
./list-prs.sh active --days abc
./list-prs.sh unknown-mode
```
