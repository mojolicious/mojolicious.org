#!/usr/bin/env perl

use Mojolicious::Lite;
use FindBin;
use Mojo::Util qw(md5_sum);
BEGIN { unshift @INC, "$FindBin::Bin/lib" }

plugin 'Desert';

# Current stable release, used in all examples
app->defaults(version => '5.44');

# Changes with the content of a stylesheet, so caches never serve an old one with a new page
my %versions = map { $_ => md5_sum app->home->child('public', $_)->slurp } qw(pages.css perl.css);
helper style => sub {
  my ($c, $name) = @_;
  return $c->stylesheet($c->url_for("/$name")->query(v => $versions{$name}));
};

# Welcome to Perl
get '/' => 'index';

# Example for all the other pages
get '/community';

app->start;
