# Android 版を Google Play に公開する手順

アプリ ID は `io.github.inforlust.minesweeper` です。**一度公開すると変えられません。**

## 1. リリース用の署名鍵を作る(最初の 1 回だけ)

Android Studio の「Build > Generate Signed App Bundle / APK」の画面から作るか、次のコマンドで作ります。
鍵ファイルは**リポジトリの外**の、バックアップのある場所に置いてください。

```bash
keytool -genkeypair -v -keystore ~/keys/minesweeper-release.jks -alias minesweeper -keyalg RSA -keysize 2048 -validity 10000
```

- 聞かれたパスワードと鍵ファイルは、なくすとアップデートが出せなくなります。パスワード管理ツールなどに必ず控えてください。
- Google Play では「Play アプリ署名」を使うのがおすすめです(最初のアップロード時に案内されます)。この場合、上で作った鍵は「アップロード鍵」になり、なくしても Google に再発行を頼めます。

## 2. 署名の設定を書く

`android/keystore.properties.example` を `android/keystore.properties` という名前でコピーし、自分の値に書き換えます。

```properties
storeFile=/Users/あなたの名前/keys/minesweeper-release.jks
storePassword=鍵ストアのパスワード
keyAlias=minesweeper
keyPassword=鍵のパスワード
```

`keystore.properties` と `.jks` は `.gitignore` 済みで、コミットされません。
ファイルを置く代わりに、環境変数 `MINESWEEPER_STORE_FILE`、`MINESWEEPER_STORE_PASSWORD`、`MINESWEEPER_KEY_ALIAS`、`MINESWEEPER_KEY_PASSWORD` でも指定できます。

## 3. 公開用のファイル(.aab)を作る

```bash
cd android
./gradlew bundleRelease
```

`android/app/build/outputs/bundle/release/app-release.aab` ができます。これを Play Console にアップロードします。

## 4. Play Console での作業

1. [Play Console](https://play.google.com/console) でデベロッパー登録をする(登録料 25 米ドル、本人確認あり)
2. 「アプリを作成」:アプリ名、既定の言語(日本語)、ゲーム、無料
3. ストアの掲載情報:`android/store/listing-ja.md` の文章と、`android/store/` の画像を使う
4. アプリのコンテンツ:
   - プライバシーポリシー:`docs/privacy-policy.md` を Web で見られる場所に置き、その URL を入れる(下の「プライバシーポリシーの置き場所」を参照)。公開前に連絡先を記入する
   - データ セーフティ、コンテンツのレーティング、対象年齢、広告:`android/store/listing-ja.md` の答えを参照
5. テスト:
   - 2023 年 11 月以降に作った個人アカウントでは、本番の前に**クローズドテストで 12 人以上が 14 日間続けて参加**する必要があります
   - まず「内部テスト」に .aab を上げて、自分の端末で動作を確かめるのがおすすめです
6. 本番トラックに .aab を上げて審査に出す

条件や料金は変わることがあるので、最終的には Play Console の案内に従ってください。

## プライバシーポリシーの置き場所

GitHub Pages を使うと無料で公開できます。

1. GitHub のリポジトリの「Settings > Pages」を開く
2. 「Build and deployment」で、Source を「Deploy from a branch」、ブランチを `main`、フォルダを `/docs` にして保存
3. 数分後、`https://inforlust.github.io/MineSweeper/privacy-policy` で見られるようになる(この URL を Play Console に入れる)

(このリポジトリは公開リポジトリなので、無料プランのまま GitHub Pages を使えます。)

## アップデートを出すとき

1. `android/app/build.gradle.kts` の `versionCode` を 1 つ以上増やし、`versionName` を変える(例:`versionCode = 2`、`versionName = "1.0.1"`)
2. `./gradlew bundleRelease` で .aab を作り、Play Console に上げる

## 対象 Android バージョンの要件

Google Play は、アプリの対象 Android バージョン(`targetSdk`)の最低ラインを毎年上げています。いまは `targetSdk = 35` です。
公開やアップデートのときに Play Console で求められる値を確認し、足りなければ `compileSdk` と `targetSdk` を上げてください。

## ストア用の画像の作り直し

`android/store/` の画像は、アプリの実際の画面から作ったものです。見た目を変えたときは作り直すとよいです。
