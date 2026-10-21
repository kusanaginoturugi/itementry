# Authentik サインイン

## 作業計画

- 認証なしで公開されていた画面を Authentik (OIDC) サインイン必須にする。
- 利用者テーブルは作らず、サインイン中の利用者情報はセッションに持つ。
- `AUTHENTIK_CLIENT_ID` と `AUTHENTIK_CLIENT_SECRET` が両方あるときだけ有効にし、未設定の環境は従来どおり開いたままにする。
- 実装は liberation の `AuthentikClient` / `SessionsController` に揃える。

## 作業記録

- `app/services/authentik_client.rb` を追加した。Redirect URI は `https://itementry.showway.biz/auth/callback`。
- `SessionsController` に `new` / `authentik` / `callback` / `destroy` を追加した。`state` は `secure_compare` で照合する。
- `ApplicationController` に `require_sign_in!` を追加した。`/up` は `Rails::HealthController` なので対象外。
- ナビバーに利用者名とサインアウトを追加した。
- Authentik 側に provider `itementry-oidc` とアプリケーション `itementry` (道具販売登録) を作り、`myouou` / `myouou-admins` / `聖明王院` グループにバインドした。
- 本番コンテナに `/etc/itementry/authentik.env` と `itementry.service` の drop-in (`authentik.conf`) を置いた。

## 引き継ぎ

- 確認済み: `bin/rails test`、`bin/rubocop`、`bin/brakeman`
- 使える人は Authentik のアプリケーションのバインドで決まる。権限の区別はアプリ側にない。
- 無効化したいときは drop-in を外して `daemon-reload` → `systemctl restart itementry.service`。

## 追記: CI デプロイを Tailscale 経由に変更

- 本番の公開 SSH ポートが閉じていて、`appleboy/ssh-action` の deploy が `dial tcp ... i/o timeout` で失敗していた。
- liberation と同じく、`tailscale/github-action@v3` で tailnet に参加してから `admin@showway-t4g.tailb46b1.ts.net:65522` へ SSH する形にした。
- Secrets は `TS_OAUTH_CLIENT_ID` / `TS_OAUTH_SECRET` (新規 OAuth client、`tag:ci`) と `EC2_SSH_KEY` (新規 ed25519、コメント `itementry-ci`)。
- 旧 Secrets の `EC2_HOST` / `EC2_PORT` はもう使っていない。
