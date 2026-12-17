# Changelog

## [0.6.0](https://github.com/SeitaHigashi/irori/compare/v0.5.0...v0.6.0) (2026-12-17)


### Features

* **launcher:** かなごとに Mozc の打ち方を全部持ち、co/ko や la/xa も拾う ([7e11124](https://github.com/SeitaHigashi/irori/commit/7e111240dd895d09aa04c0ba1a5f840c6fc4e913))
* **plugins:** プラグインのタイルが label で名前を変え、shown: false で隠れられるようにする ([9718a56](https://github.com/SeitaHigashi/irori/commit/9718a56c6a022203cafa1fcf34a3413eac65e261))

## [0.5.0](https://github.com/SeitaHigashi/irori/compare/v0.4.0...v0.5.0) (2026-12-17)


### Features

* **launcher:** IME オンのかな入力もローマ字に戻して検索する ([fd2ba29](https://github.com/SeitaHigashi/irori/commit/fd2ba299462a6ca9f5e60e8df701ce3837bb3710))
* **nix:** programs.irori.enable で irori をユーザーサービスとして起動する ([ea35bb1](https://github.com/SeitaHigashi/irori/commit/ea35bb10f4a02fbd44672b7e936b366071ee5fc8))

## [0.4.0](https://github.com/SeitaHigashi/irori/compare/v0.3.1...v0.4.0) (2026-12-15)


### Features

* **wallpaper:** setting to hide wallpaper file names in the picker ([8321dfb](https://github.com/SeitaHigashi/irori/commit/8321dfb9a42253661004b6c7a4370acb515a1cd0))

## [0.3.1](https://github.com/SeitaHigashi/irori/compare/v0.3.0...v0.3.1) (2026-12-15)


### Bug Fixes

* **bar:** close the 1px gap under the left island at fractional scale ([f2162be](https://github.com/SeitaHigashi/irori/commit/f2162beeb37e4f2170545acf64ce213e3ed4fdfe))
* **bar:** fill the left edge with a shifted fillet instead of a strip ([b89bc98](https://github.com/SeitaHigashi/irori/commit/b89bc98332672002aa023212d020139cd5b5d2c4))

## [0.3.0](https://github.com/SeitaHigashi/irori/compare/v0.2.0...v0.3.0) (2026-12-15)


### Features

* **bar:** hide an island while another island's open panel covers it ([dc96bc6](https://github.com/SeitaHigashi/irori/commit/dc96bc6956e852e4cb40f3894557605e2f507760))
* **notifications:** copy button on notification cards and the toast ([b2caa6b](https://github.com/SeitaHigashi/irori/commit/b2caa6bec18363ad568458225d815edaf6aa0d42))


### Bug Fixes

* judge island visibility by the open special workspace ([8a3cb3b](https://github.com/SeitaHigashi/irori/commit/8a3cb3bdcd2867c7985b7306c837d2c8c7ddf18c))
* **notifications:** keep a body-less card at its old height ([53a2a61](https://github.com/SeitaHigashi/irori/commit/53a2a61ba4d4b8f5b197ca6658cb3e8cb3201039))
* **settings:** list the right island bottom-up in Settings &gt; Islands when edge islands are vertical ([a2a0443](https://github.com/SeitaHigashi/irori/commit/a2a0443fb0aff016e75f9819c1a7dd8408cfffad))
* **vm:** show the clear area around the islands instead of black ([b75150a](https://github.com/SeitaHigashi/irori/commit/b75150a91bf3223e01a9a84cc48e520d5e224586))

## [0.2.0](https://github.com/SeitaHigashi/irori/compare/v0.1.0...v0.2.0) (2026-12-14)


### ⚠ BREAKING CHANGES

* Hyprland 0.57（Lua 設定）専用にし、開発 VM も 0.57 に ([#43](https://github.com/SeitaHigashi/irori/issues/43))

### Features

* Hyprland 0.57（Lua 設定）専用にし、開発 VM も 0.57 に ([#43](https://github.com/SeitaHigashi/irori/issues/43)) ([113f253](https://github.com/SeitaHigashi/irori/commit/113f253955ea99d890a1310c5820c050269eaf0e))
* **islands:** 区切り線を Now playing の作り付けからユーザーが追加する要素に ([#44](https://github.com/SeitaHigashi/irori/issues/44)) ([113f253](https://github.com/SeitaHigashi/irori/commit/113f253955ea99d890a1310c5820c050269eaf0e))
