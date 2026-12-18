use strict;
use warnings;
use utf8;
use Test::More;

BEGIN {
    for (grep /^ANSICOLOR|^(COLORTERM|NO_COLOR|TAC_COLOR_PACKAGE)$/, keys %ENV) {
        delete $ENV{$_};
    }
}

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
{
    local $ENV{TAC_COLOR_PACKAGE} = 'Colouring';
    my $out = qx{$^X -Ilib -MTerm::ANSIColor::Concise=ansi_color_24 -e 'print ref(Term::ANSIColor::Concise::Color->rgb(1,2,3)), " ", ansi_color_24("<Coral>=y50", "x") =~ /38;2;/ ? "ok" : "ng"'};
    is $out, "$C ok", 'TAC_COLOR_PACKAGE=Colouring';
}

done_testing;
