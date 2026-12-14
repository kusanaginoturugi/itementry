# 道具販売登録アプリ

レシート（販売履歴）を登録・集計する Rails 8 アプリです。商品コードベースで明細を入力し、帳票（book）でレシートを紐付けます。

## 動作環境
- Ruby 3.4
- Rails 8.1
- SQLite（開発/テスト）

## セットアップ

```bash
bin/setup        # 依存インストール・DB準備
bin/rails db:prepare
```

開発サーバー:

```bash
bin/dev          # Rails サーバー起動
```

## 主な機能

- **帳票 (books)**: 一覧・登録・編集・削除。使用中フラグ `is_use` を切り替える「選択」ボタン付き。使用中の帳票がレシート登録画面でデフォルト選択される。既定の「未分類」(id=1)が常に存在。
- **商品 (items)**: 商品コード・名前・価格・可変価格フラグ `is_variable_value`・有効フラグ `is_active`・入金報告グループを管理。商品一覧はコード順でソート可能。可変価格の商品だけ単価を明細で編集可。無効化した商品はレシート入力などの候補から除外される。
- **入金報告グループ (report_groups)**: 入金報告書に表示する商品グループ名とコードを登録・編集する。
- **レシート (receipts)**: レシート番号は数値のみ、自動採番。使用中帳票に紐づけて登録。明細は商品コードで検索し商品名/単価を自動セット。商品コード重複も登録可能。商品コード空または個数0の明細は無視。点数合計・登録行数・金額合計をリアルタイム表示。
- **レシート明細 (receipt_details)**: 数量・単価・小計を管理。固定価格の商品はマスター単価を強制。
- **入金報告書**: 入金報告グループ別に護摩センターと祈願会等の個数・金額を集計し、HTML・CSV・PDFで出力。
- **CSVインポート**: `lib/tasks/items_import.rake` の Rake タスクで `db/items.csv`、`db/report_groups.csv`、`db/report_group_id.csv` をインポート。

## 入金報告書

- 護摩センター列は `item_type` 1・2を集計。
- 祈願会・内陣奉ト占列は `item_type` 7・8を集計。
- `db/report_group_id.csv` に同じ商品コードが複数ある場合は、先に記載されたグループを採用。

## 商品種類（item_type）

商品には種類（item_type）が整数コードで紐づく。種類の一覧とラベルは `config/item_types.yml` で管理しており、アプリ再起動なしに変更可能。

```yaml
0: 聖明王院
1: 護摩センター
...
```

商品コードの先頭1桁が item_type に対応している（例: コード `1xxx` → 種類1「護摩センター」）。

## Authentik サインイン

`AUTHENTIK_CLIENT_ID` と `AUTHENTIK_CLIENT_SECRET` が両方あると、`/up` 以外の全画面で Authentik (OIDC) サインインが必須になる。どちらか欠けていると従来どおり誰でも開ける。

- Authentik 側: OAuth2/OpenID Provider (Confidential)、Redirect URI は `https://itementry.showway.biz/auth/callback`。使わせたい人だけをアプリケーションにバインドする。
- 利用者テーブルは持たず、サインイン中の名前とメールアドレスをセッションに入れるだけ。権限の区別はない。
- 本番はサーバの `/etc/itementry/authentik.env` に 2 つの値を書き、`itementry.service` の drop-in (`/etc/systemd/system/itementry.service.d/authentik.conf`) に `EnvironmentFile=/etc/itementry/authentik.env` を書いて `daemon-reload` → restart。

## デプロイ

`main` への push で CI が全部通ると、`deploy` ジョブが本番へデプロイする。SSH ポートは公開していないので、runner は `tailscale/github-action` で tailnet に一時参加 (`tag:ci`) し、`admin@showway-t4g.tailb46b1.ts.net` の `65522` 番へ SSH して `scripts/deploy.sh` を実行する。構成は liberation と同じ。

必要な GitHub Secrets:

- `TAILSCALE_AUTHKEY`: `tag:ci`・Reusable・Ephemeral の認証キーを、Tailnet Lock の署名ノードで `tailscale lock sign` したもの（summa・liberation・dedications と同じキー）。Keys 画面で作ったままの素のキーを入れると、runner は参加できても LOCKED OUT になり、ping と SSH がタイムアウトする。キーは最長 90 日で失効するので、期限前に作り直して署名し、全リポジトリをそろえて更新する
- `EC2_SSH_KEY`: CI 専用 SSH 秘密鍵 (ed25519、コメント `itementry-ci`)。公開鍵はコンテナの `admin` の `~/.ssh/authorized_keys` に登録してある

## テスト

```bash
bin/rails test
```

コントローラ・モデルのテストが用意されています。`bin/ci` で一括チェックも可能です。
