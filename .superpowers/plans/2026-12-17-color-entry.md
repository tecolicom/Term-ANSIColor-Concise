# Color entry point and color_object Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `Term::ANSIColor::Concise::Color` becomes the one color class, backed by a switchable implementation, and `color_object($spec)` returns one from a full color spec.

**Architecture:** `Color` sets `@ISA` to `Term::ANSIColor::Concise::` . (`$ENV{TAC_COLOR_PACKAGE}` || `ColorObject`); Concise.pm and Transform.pm use `Color` directly. The old Colouring::In class moves to `Colouring`. The full color part of `ansi_numbers` moves to an internal function shared by `ansi_numbers` and `color_object`.

**Tech Stack:** Perl 5.14, Graphics::ColorObject, Colouring::In, Minilla.

**Spec:** `.superpowers/specs/2026-12-17-color-entry-design.md`

## Global Constraints

- `ansi_color` / `ansi_code` output does not change for any spec (the existing suite is the check).
- Required of an implementation: `rgb`, `hsl`, `luminance` (get and set), `greyscale` (HSL saturation 0); constructors bless into `ref $self || $self`.  Optional: `lch`, `lab` (callers check `can`).
- `color_object` accepts only the full color forms of `$colorspec_re` (`hex`, `dec`, `hsl`, `lch`, `lab`, `name`, with modifiers); anything else croaks.
- Names: `color_object`, `Term::ANSIColor::Concise::Color`, `Term::ANSIColor::Concise::Colouring`, `Term::ANSIColor::Concise::ColorObject` (unchanged name).
- Manual of the class and of the implementation spec is in `Color.pm`; Concise.pm refers to it.
- `minil.toml` `exclude_match` gets `'^\.superpowers/'`.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`, no `Claude-Session:` line.  Do not commit Changes.  `minil build` before committing POD changes.
- Tests clear `TAC_COLOR_PACKAGE` along with the `ANSICOLOR*` variables they already clear.

## Review Focus

- A color made by a modifier (`=y`, `+l`, `+G`) keeps class `Color`, not the implementation's.
- `TAC_COLOR_PACKAGE=Colouring`: `hsl()`/`lch()` specs croak or die with the existing "not supported" messages, not with "Can't locate object method".
- `color_object` with modifiers gives the same RGB as `ansi_color_24` with the same spec.
- `color_object('')`, `undef`, `'<NoSuch>'`, `'R'`, `'505'`, `'#12345'`, `'#000000/#FFFFFF'` croak.
- Upper case hex and names in any case (`#FFF`, `<royalblue>`) work as in `ansi_color`.

---

### Task 1: Color as the entry point

**Files:**
- Create: `lib/Term/ANSIColor/Concise/Colouring.pm` (the current `Color.pm`, package renamed, `__PACKAGE__->hsl` in `set_luminance` → `ref($color)->hsl`, POD: what it is based on, how to select it, its differences: no `lch`/`lab`, CIE luminance)
- Modify: `lib/Term/ANSIColor/Concise/Color.pm` (entry point + POD with the spec)
- Modify: `lib/Term/ANSIColor/Concise/ColorObject.pm` (`set_luminance` and its binary search use `ref($self)`; add `greyscale`)
- Modify: `lib/Term/ANSIColor/Concise.pm`, `lib/Term/ANSIColor/Concise/Transform.pm` (replace the `alias ... TAC_COLOR_PACKAGE` line with `use Term::ANSIColor::Concise::Color; use constant Color => 'Term::ANSIColor::Concise::Color';` or equivalent keeping `Color->...` calls)
- Modify: `t/cmap` (package values: ColorObject, Colouring), `minil.toml`
- Test: `t/06_color_class.t`

**Interfaces:**
- Produces: `Term::ANSIColor::Concise::Color->rgb(@rgb)`, `->hsl(@hsl)`, objects of class `Term::ANSIColor::Concise::Color` with `rgb`, `hsl`, `luminance`, `greyscale`.

- [ ] **Step 1: Write the failing test** `t/06_color_class.t` (clear `ANSICOLOR*`, `COLORTERM`, `NO_COLOR`, `TAC_COLOR_PACKAGE` in BEGIN as t/03 does):

```perl
use Term::ANSIColor::Concise qw(ansi_color_24);
use Term::ANSIColor::Concise::Color;
my $C = 'Term::ANSIColor::Concise::Color';
my $c = $C->rgb(255, 127, 80);
is ref $c, $C, 'rgb makes Color';
isa_ok $c, 'Term::ANSIColor::Concise::ColorObject';
is ref $c->luminance(30), $C, 'luminance(Y) keeps Color';
is ref $c->greyscale, $C, 'greyscale keeps Color';
my @g = $c->greyscale->rgb;
ok $g[0] == $g[1] && $g[1] == $g[2], 'greyscale is gray';
is ref $C->hsl(16, 100, 66), $C, 'hsl makes Color';
like ansi_color_24('<Coral>+G', 'x'), qr/\e\[38;2;(\d+);\1;\1m/, '+G works';
# Colouring, in a separate process because @ISA is set when loaded
my $out = `TAC_COLOR_PACKAGE=Colouring $^X -Ilib -MTerm::ANSIColor::Concise=ansi_color_24 -e 'print ref(Term::ANSIColor::Concise::Color->rgb(1,2,3)), " ", ansi_color_24("<Coral>=y50", "x") =~ /38;2;/ ? "ok" : "ng"'`;
is $out, "$C ok", 'TAC_COLOR_PACKAGE=Colouring';
```

- [ ] **Step 2: Run, watch it fail**

Run: `prove -l t/06_color_class.t`
Expected: FAIL — `ref` is `...::ColorObject`, `greyscale` missing.

- [ ] **Step 3: Implement** as in Files.  `ColorObject::greyscale`: `my($h, undef, $l) = $self->hsl; ref($self)->hsl($h, 0, $l)`.  `Color.pm` POD: NAME, SYNOPSIS (`color_object`, `Color->rgb`), the methods with their ranges, SELECTING THE IMPLEMENTATION (`TAC_COLOR_PACKAGE`: `ColorObject` default, `Colouring`), IMPLEMENTATION SPEC (required/optional list of Global Constraints, the bless rule).  Concise.pm POD: ENVIRONMENT `TAC_COLOR_PACKAGE` and SEE ALSO point to `Term::ANSIColor::Concise::Color`.

- [ ] **Step 4: Run all tests**

Run: `prove -l t` and `podchecker lib/Term/ANSIColor/Concise/Color.pm lib/Term/ANSIColor/Concise/Colouring.pm`
Expected: PASS, pod syntax OK.

- [ ] **Step 5: Commit**

```bash
minil build
git add lib t minil.toml README.md .superpowers/specs .superpowers/plans
git commit -m "Color is the entry point to a switchable implementation, and Colouring is the old Color"
```

### Task 2: color_object

**Files:**
- Modify: `lib/Term/ANSIColor/Concise.pm` (internal `_fullcolor_rgb`, `color_object`, `@EXPORT_OK`, POD FUNCTION)
- Test: `t/07_color_object.t`

**Interfaces:**
- Consumes: `Term::ANSIColor::Concise::Color->rgb(@rgb)` from Task 1.
- Produces: `color_object($spec) -> Term::ANSIColor::Concise::Color`; croaks for anything not a single full color spec.

- [ ] **Step 1: Write the failing test** `t/07_color_object.t` (same BEGIN):

```perl
use Term::ANSIColor::Concise qw(color_object ansi_color_24);
my $C = 'Term::ANSIColor::Concise::Color';
is ref color_object('#FF7F50'), $C, 'class';
is_deeply [ color_object($_)->rgb ], [255, 127, 80], $_ for '#FF7F50', 'ff7f50', '(255,127,80)', 'rgb(255,127,80)', '<Coral>', '<coral>';
is_deeply [ color_object('#FFF')->rgb ], [255, 255, 255], '#RGB';
ok color_object('#000000')->luminance < 50, 'black is dark';
ok color_object('#FFFFFF')->luminance >= 50, 'white is light';
for my $spec ('<Coral>=y30', '<RoyalBlue>*s50=l93', 'hsl(240,100,50)', 'lch(50,60,120)', 'lab(50,20,-30)') {
    my ($r, $g, $b) = ansi_color_24($spec, 'x') =~ /38;2;(\d+);(\d+);(\d+)/;
    is_deeply [ color_object($spec)->rgb ], [ $r, $g, $b ], "same as ansi_color_24: $spec";
}
ok !eval { color_object($_); 1 }, "croaks: " . ($_ // 'undef') for undef, '', 'R', '505', 'L00', '#12345', '<NoSuchColor>', '#000000/#FFFFFF', 'D';
```

- [ ] **Step 2: Run, watch it fail**

Run: `prove -l t/07_color_object.t`
Expected: FAIL — `"color_object" is not exported`.

- [ ] **Step 3: Implement**: `_fullcolor_rgb(%F)` returns RGB of the `hex`/`dec`/`hsl`/`lch`/`lab`/`name` captures, with the existing checks and messages; `ansi_numbers` calls it for those branches.  `color_object($spec)`: croak unless `defined $spec and $spec =~ /\A$colorspec_re\z/ and $+{fullcolor}`; RGB from `_fullcolor_rgb`, `transform($+{mod}, @rgb)` when `$+{mod}`; return `Color->rgb(@rgb)`.  POD FUNCTION: `color_object(spec)`, the accepted forms, croak, `L<Term::ANSIColor::Concise::Color>`, an example of the background check (`color_object($ENV{TERM_BGCOLOR})->luminance < 50`).

- [ ] **Step 4: Run all tests**

Run: `prove -l t` and `podchecker lib/Term/ANSIColor/Concise.pm`
Expected: PASS, pod syntax OK.

- [ ] **Step 5: Commit**

```bash
minil build
git add lib t README.md
git commit -m "color_object makes a Color from a full color spec"
```
