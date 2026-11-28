# Ruby on Rails チュートリアルのサンプルアプリケーション

これは、次の教材で作られたサンプルアプリケーションです。
[*Ruby on Rails チュートリアル*](https://railstutorial.jp/)
（第7版）
[Michael Hartl](https://www.michaelhartl.com/) 著

## ライセンス

[Ruby on Rails チュートリアル](https://railstutorial.jp/)内にある
ソースコードはMITライセンスとBeerwareライセンスのもとで公開されています。
詳細は [LICENSE.md](LICENSE.md) をご覧ください。

## 使い方

このアプリケーションを動かす場合は、まずはリポジトリを手元にクローンしてください。
その後、次のコマンドで必要になる RubyGems をインストールします。

```
$ gem install bundler -v 2.3.14
$ bundle _2.3.14_ config set --local without 'production'
$ bundle _2.3.14_ install
```

その後、データベースへのマイグレーションを実行します。

```
$ rails db:migrate
```

ブラウザを使うシステムテストには Playwright を使用します。依存関係と Chromium をインストールしてください。

```
$ npm ci
$ ./node_modules/.bin/playwright install chromium
```

テストを実行して動作を確認してください。

```
$ rails test
$ bundle exec rspec
```

RSpec のシステムテストだけを実行する場合は、次のコマンドを使います。

```
$ bundle exec rspec spec/system
```

Playwright の Ruby gem を更新したときは、`Playwright::COMPATIBLE_PLAYWRIGHT_VERSION` に対応する版で npm 依存関係を更新し、`package-lock.json` もコミットしてください。

テストが無事にパスしたら、Railsサーバーを立ち上げる準備が整っているはずです。

```
$ rails server
```

詳しくは、[*Ruby on Rails チュートリアル*](https://railstutorial.jp/)
を参考にしてください。


とくに意味のないテキスト
meaningless text
