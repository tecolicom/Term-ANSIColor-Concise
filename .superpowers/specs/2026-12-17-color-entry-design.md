# 色クラスの入口と color_object 設計メモ

日付: 2026-12-17

## 目的

端末の背景が明るいか暗いかを、`TERM_BGCOLOR` から判定したい。今は同じ判定を
Text::ANSI::Highlight（`background_mode`）と Pod::Text::Fancy が別々に持っている。
Concise には色を解析する仕組みと色のクラスがすでにあるので、「色の指定から色の
オブジェクトを作る」関数を Concise が公開し、使う側はそのオブジェクトから輝度などを
得るようにする。環境変数を読むのは使う側で、Concise は計算だけを受け持つ。

## 決めたこと（2026-12-17、ユーザーと相談して）

### color_object

- `color_object($spec)` を `@EXPORT_OK` に加える。名前は候補（`new_color`、
  `concise_color`、`color_obj` など）から選んだ。
- フルカラーの指定を受け取る。`$colorspec_re` の `fullcolor` と同じ形式で、16 進、
  `rgb()` / `(R,G,B)`、`hsl()`、`lch()`、`lab()`、`<色名>`、その後ろの修飾子。
- フルカラーでない指定（`505`、`L00`、`R` など）と読めない指定は croak する
  （ほかの関数と同じ）。
- 返すのは `Term::ANSIColor::Concise::Color` のオブジェクト。
- `ansi_numbers` がフルカラーを RGB に直している部分（16 進、10 進、hsl/lch/lab、
  色名、修飾子の適用）を内部関数に切り出し、`ansi_color` と `color_object` の両方で
  使う。`ansi_color` の出力は変わらない。

### Term::ANSIColor::Concise::Color を入口にする

- `Color` は外から使う入口のクラスにする。下の実装を `TAC_COLOR_PACKAGE`
  （デフォルト `ColorObject`）で選び、`@ISA` に入れる。

      package Term::ANSIColor::Concise::Color;
      our @ISA = ('Term::ANSIColor::Concise::' . ($ENV{TAC_COLOR_PACKAGE} || 'ColorObject'));

  下の実装のコンストラクタは `ref $self || $self` で bless するので、
  `Color->rgb(...)` で作ったオブジェクトのクラスはいつも `Color` になる。
- Concise.pm と Transform.pm の `alias ... TAC_COLOR_PACKAGE ...` は、
  `Term::ANSIColor::Concise::Color` を使う形にする。下の実装を選ぶのは `Color` だけ。
- `ColorObject`（Graphics::ColorObject を元にしたもの）は名前も中身もそのまま。
- 今の `Color` の中身（Colouring::In を元にしたもの）は
  `Term::ANSIColor::Concise::Colouring` に名前を変えて残す
  （`TAC_COLOR_PACKAGE=Colouring` で使う）。名前は、`ColorObject` と同じく元の
  モジュール名から取った。
- マニュアルは `Color` に書き、Concise の POD から参照する。そこに、下の実装が
  満たすべき仕様を書く。

### 下の実装が満たすべき仕様（Concise.pm と Transform.pm の使い方から）

- 必須
  - `rgb(R, G, B)`（0-255）でオブジェクトを作り、`rgb()` で RGB を返す
  - `hsl(H, S, L)`（0-360、0-100、0-100）で作り、`hsl()` で返す
  - `luminance()` で輝度（0-100）を返し、`luminance(Y)` で輝度を変えた色を返す
  - `greyscale()` で HSL の彩度を 0 にした色を返す（修飾子 `+G`）
  - コンストラクタは `ref $self || $self` で bless する（入口のクラスを保つため）
- 任意（使う側は `can` で確かめる）: `lch`、`lab` など

### 輝度の計算

`ColorObject` の輝度は Lab の L（`as_Lab->[0]`）。`Colouring` は CIE の係数
（0.2126、0.7152、0.0722）で計算する。同じ色でも下の実装によって値が少し違う。
`=y` の修飾子も同じクラスで計算するので、Concise の中ではそろっている。

## 見つけた問題

- `ColorObject::set_luminance` は `__PACKAGE__->lab(...)` で新しいオブジェクトを
  作っている。入口のクラスを保つには `ref($self)->lab(...)` にする必要がある。
- `ColorObject` には `greyscale` がなく、POD にある修飾子 `+G`（明度で
  グレースケール）がエラーになる（`ansi_color('<Coral>+G', 'x')`、今回の変更の前から）。
  → この版で直す。`greyscale` を必須にし、`ColorObject` に `hsl(H, 0, L)` で加える
  （ユーザーの判断、2026-12-17）。

## その後の流れ

1. Concise 3.08 をリリースする（ユーザー）。まだリリースしていない 3435450（COLORTERM の
   判定）も入る。
2. Pod-Text-Fancy の `background_mode` を
   `color_object($ENV{TERM_BGCOLOR})->luminance < 50`（読めなければ light）に置き換え、
   cpanfile を 3.08 に上げる（コミットしない）。
3. Text::ANSI::Highlight も同じように置き換える（あとでよい）。

## 変更するファイル

- `lib/Term/ANSIColor/Concise.pm`: `color_object`、フルカラーの解析の切り出し、
  `Color` の使い方、POD（`color_object` と `Color` への参照）
- `lib/Term/ANSIColor/Concise/Color.pm`: 入口に書き換え、POD に仕様
- `lib/Term/ANSIColor/Concise/Colouring.pm`: 今の `Color` の中身（新規）
- `lib/Term/ANSIColor/Concise/ColorObject.pm`: `set_luminance` の bless 先、`greyscale`
- `lib/Term/ANSIColor/Concise/Transform.pm`: `Color` の使い方
- `t/`: `color_object`、入口のクラス、`TAC_COLOR_PACKAGE=Colouring`、`+G`
- `t/cmap`: `TAC_COLOR_PACKAGE` の値
- `minil.toml`: `exclude_match` に `'^\.superpowers/'`
