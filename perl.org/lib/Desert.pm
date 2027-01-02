package Desert;
use Mojo::Base 'Mojolicious::Plugin', -signatures;

use List::Util       qw(max min);
use Mojo::ByteStream qw(b);

# Every crest has a position, a height, and a width for the shaded left and the sunny right slope. Tiles have different
# widths so the landscape does not visibly repeat, only the trail has to fit into the distance camels walk.
my %DUNES = (
  far =>
    {base => 57, width => 410, crests => [[52, 9, 46, 80], [168, 13, 70, 90], [262, 7, 40, 60], [345, 11, 60, 70]]},
  mid   => {base => 41, width => 370, crests => [[70, 17, 62, 100], [196, 10, 50, 70], [292, 20, 74, 84]]},
  trail => {base => 29, width => 330, crests => [[88, 6, 84, 96], [236, 8, 90, 100]]},
  near  => {base => 17, width => 460, crests => [[20, 7, 70, 70], [176, 10, 70, 90], [366, 8, 64, 80]]},

  # There is less to see on the other pages, so these take longer to repeat
  'long-trail' => {
    base   => 29,
    color  => 'trail',
    width  => 660,
    crests => [[140, 12, 76, 86], [356, 6, 56, 70], [478, 14, 92, 80], [604, 5, 46, 56]]
  },
  'long-near' => {
    base   => 17,
    color  => 'near',
    width  => 790,
    crests => [[44, 5, 60, 84], [226, 9, 96, 120], [400, 5, 50, 66], [560, 11, 104, 90], [700, 6, 56, 70]]
  }
);

# Order in which the pixels of a 4x4 tile are filled
my @BAYER = ([0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]);

sub register ($self, $app, $conf) {
  my %dunes = map { $_ => _dunes($_, $DUNES{$_}) } keys %DUNES;
  $app->helper(climb  => sub ($c, @args) { b(_climb(@args)) });
  $app->helper(dunes  => sub ($c, $name) { b($dunes{$name}) });
  $app->helper(fade   => sub ($c, @args) { b(_fade(@args)) });
  $app->helper(sprite => sub ($c, $name) { b(_sprite($app->home->child('sprites', "$name.txt"))) });
}

# Keyframes that keep a camel on the ground, its feet sink into the sand a little instead of floating above a slope
sub _climb ($name, $start, $left, $right) {
  my @surface = _surface($DUNES{trail});
  my ($css, $last) = ('', -1);
  for my $x (0 .. $#surface) {
    my $y = min map { $surface[($x + $start + $_) % @surface] } $left .. $right;
    $css .= sprintf '%.3f%%{transform:translateY(-%dpx)}', 100 * $x / @surface, $y if $y != $last;
    $last = $y;
  }
  return "\@keyframes $name {$css}";
}

sub _dunes ($name, $dune) {
  my @surface = _surface($dune);
  my ($width, $height) = ($dune->{width}, max @surface);
  my $color = $dune->{color} // $name;

  my $path = "M0,$height" . join('', map { 'V' . ($height - $surface[$_]) . 'h1' } 0 .. $#surface) . "V${height}Z";

  my %pixels;
  for my $crest (@{$dune->{crests}}) {
    my ($cx, $h, $left, $right) = @$crest;
    my $peak  = $surface[$cx % $width];
    my $depth = int $h * 1.1 + 4;

   # The edge between light and shade winds down from the crest, and the shade gets thinner towards the end of the slope
    for my $dx (-$left .. $depth * 2) {
      my $x      = ($cx + $dx) % $width;
      my $bottom = $dx < 0 ? $peak - $surface[$x] + $depth * (1 + $dx / $left)**1.4 : $depth;
      for my $d ($peak - $surface[$x] .. $bottom) {
        next if $dx > $d * 0.9 + 2.5 * sin($d / 3);
        next if _bayer($x, $d) < 16 - ($bottom - $d) * 4;
        $pixels{shade}{$height - $peak + $d}{$x} = 1;
      }
    }

    # The sun catches the upper edge of the other slope
    for my $dx (1 .. $right * 0.6) {
      my $x = ($cx + $dx) % $width;
      $pixels{light}{$height - $surface[$x]}{$x} = 1;
    }
  }

  # A few ripples in the sand, spread out by the golden ratio
  for my $i (1 .. $width / 11) {
    my $x = int $width * ($i * 0.618 - int $i * 0.618);
    my $y = $height - $surface[$x] + 4 + $i * 5 % 13;
    $pixels{light}{$y}{($x + $_) % $width} = 1 for 0 .. 2 + $i % 5;
  }
  delete $pixels{light}{$_}->@{keys %{$pixels{shade}{$_} // {}}} for keys %{$pixels{light}};

  return <<~EOF;
    <pattern id="$name" y="-$height" width="$width" height="$height" patternUnits="userSpaceOnUse">
      <path class="$color" d="$path"/>
      <path class="$color-shade" d="@{[_runs($pixels{shade})]}"/>
      <path class="$color-light" d="@{[_runs($pixels{light})]}"/>
    </pattern>
    <rect x="-1000" y="-$height" width="4000" height="$height" fill="url(#$name)"/>
    EOF
}

# Dithered transition to another color, which then continues to the bottom
sub _fade ($name, $y, $rows) {
  my %pixels;
  for my $row (0 .. $rows - 1) {
    $pixels{$row}{$_} = 1 for grep { _bayer($_, $row) < ($row + 0.5) * 16 / $rows } 0 .. 3;
  }
  return <<~EOF;
    <pattern id="fade-$name" y="@{[-$y]}" width="4" height="$rows" patternUnits="userSpaceOnUse">
      <path class="$name" d="@{[_runs(\%pixels)]}"/>
    </pattern>
    <rect y="@{[-$y]}" width="100%" height="$rows" fill="url(#fade-$name)"/>
    <rect class="$name" y="@{[$rows - $y]}" width="100%" height="100%"/>
    EOF
}

sub _bayer ($x, $y) { $BAYER[$y % 4][$x % 4] }

# Pixels as horizontal runs
sub _runs ($pixels) {
  my $path = '';
  for my $y (sort { $a <=> $b } keys %$pixels) {
    my @x = sort { $a <=> $b } keys %{$pixels->{$y}};
    while (@x) {
      my ($start, $length) = (shift @x, 1);
      $length++ and shift @x while @x && $x[0] == $start + $length;
      $path .= "M$start,${y}h${length}v1h-${length}z";
    }
  }
  return $path;
}

# One path per letter, the letters get their colors from the stylesheet. Frames are next to each other.
sub _sprite ($file) {
  my ($offset, %pixels) = (0);
  for my $frame (split /\n\n/, $file->slurp) {
    my @rows = split /\n/, $frame;
    for my $y (0 .. $#rows) {
      $pixels{$1}{$y}{$offset + $-[0]} = 1 while $rows[$y] =~ /(\w)/g;
    }
    $offset += length $rows[0];
  }
  return join '', map {qq{<path class="px-$_" d="@{[_runs($pixels{$_})]}"/>}} sort keys %pixels;
}

sub _surface ($dune) {
  my $width = $dune->{width};
  my @surface;
  for my $x (0 .. $width - 1) {
    my @heights = (0);
    for my $crest (@{$dune->{crests}}) {
      my ($cx, $h, $left, $right) = @$crest;
      for my $dx ($x - $cx - $width, $x - $cx, $x - $cx + $width) {
        my $rest = 1 - abs($dx) / ($dx < 0 ? $left : $right);
        push @heights, $h * $rest**1.6 if $rest > 0;
      }
    }
    push @surface, int $dune->{base} + 0.5 + max @heights;
  }
  return @surface;
}

1;
