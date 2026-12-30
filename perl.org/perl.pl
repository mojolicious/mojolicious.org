#!/usr/bin/env perl

use Mojolicious::Lite;
use FindBin;
BEGIN { unshift @INC, "$FindBin::Bin/lib" }

plugin 'Desert';

# Current stable release, used in all examples
app->defaults(version => '5.44');

# Welcome to Perl
get '/' => 'index';

app->start;
