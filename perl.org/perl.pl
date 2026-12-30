#!/usr/bin/env perl

use Mojolicious::Lite;
use FindBin;
use Mojo::Util qw(md5_sum);
BEGIN { unshift @INC, "$FindBin::Bin/lib" }

plugin 'Desert';

# Current stable release, used in all examples
app->defaults(version => '5.44');

# Changes with the content of the stylesheet, so caches never serve an old one with a new page
app->defaults(style => md5_sum app->home->child('public', 'perl.css')->slurp);

# Welcome to Perl
get '/' => 'index';

app->start;
