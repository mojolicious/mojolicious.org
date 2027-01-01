use Mojo::Base -strict, -signatures;

use Test::Mojo;
use Test::More;
use Mojo::File qw(curfile);

my $home = curfile->dirname->sibling;
my $t    = Test::Mojo->new($home->child('mojolicious.pl'));

subtest 'Frontpage' => sub {
  $t->get_ok('/')->status_is(200)->content_unlike(qr/mojojs\.org/);
  $t->text_like(".panel .lang-$_->[0] code.language-$_->[0]", $_->[1])
    for [perl => qr/^use Mojolicious::Lite;/], [javascript => qr/I ♥ Mojolicious!/], [python => qr/^from mojolicious/];
  $t->element_exists(qq{.docs a[href="$_"]})
    for 'https://docs.mojolicious.org', 'https://mojolicious.github.io/mojo.js/',
    'https://mojolicious.github.io/mojo.py/';
};

subtest 'Assets' => sub {
  my $dom = $t->get_ok('/')->tx->res->dom;
  $t->get_ok($_)->status_is(200)
    for $dom->find('link[rel=stylesheet]')->map(attr => 'href')->each,
    $dom->find('script[src], img')->map(attr => 'src')->each;
};

subtest 'Redirects' => sub {
  my %redirects = (
    '/'                        => 'https://mojolicious.org/#javascript',
    '/news/mojo.js-1-released' => 'https://mojolicious.org/#javascript',
    '/api'                     => 'https://mojolicious.github.io/mojo.js/api/',
    '/docs/'                   => 'https://mojolicious.github.io/mojo.js/',
    '/docs/README.md'          => 'https://mojolicious.github.io/mojo.js/',
    '/docs/User-Agent.md'      => 'https://mojolicious.github.io/mojo.js/User-Agent'
  );
  $t->get_ok($_ => {Host => 'mojojs.org'})->status_is(301)->header_is(Location => $redirects{$_})
    for sort keys %redirects;
  $t->get_ok('/perldoc/Mojo/DOM')->status_is(302)->header_is(Location => 'https://docs.mojolicious.org/Mojo/DOM');
};

subtest 'Perldoc' => sub {
  $t->get_ok('/Mojolicious/Guides/Tutorial' => {Host => 'docs.mojolicious.org'})
    ->status_is(200)
    ->element_exists('.mojo-outline a[href="#Hello-World"]')
    ->element_exists('.mojo-perldoc h2#Hello-World')
    ->element_exists('template#copy-button .copy')
    ->element_exists('.mojo-sidebar a[href="/Mojo/DOM"]')
    ->text_like('.mojo-sidebar details[open] a[aria-current=page]', qr/^\s*Tutorial\s*$/)
    ->element_count_is('.mojo-sidebar [aria-current]', 1);

  subtest 'Every module in the API reference is in the sidebar' => sub {
    my $dom     = $t->get_ok('/' => {Host => 'docs.mojolicious.org'})->status_is(200)->tx->res->dom;
    my %sidebar = map { $_->{title} => 1 } $dom->find('.mojo-sidebar nav a')->each;
    my @modules = $dom->find('.mojo-perldoc #API ~ ul a')->map('text')->each;
    ok @modules > 50, 'found the API reference';
    is_deeply [grep { !$sidebar{$_} } @modules], [], 'nothing is missing';
  };
};

subtest 'Accessibility' => sub {
  for my $page (['/', 'mojolicious.org'], ['/Mojolicious/Guides/Tutorial', 'docs.mojolicious.org']) {
    my ($path, $host) = @$page;
    $t->get_ok($path => {Host => $host})
      ->status_is(200)
      ->element_exists('body > a.skip-link:first-child[href="#mojo-main"]')
      ->element_exists('main#mojo-main')
      ->element_exists('#announcer[role=status]')
      ->element_count_is('h1:not([aria-level])', 1);
  }
  $t->text_is('main > h1' => 'Mojolicious::Guides::Tutorial')
    ->element_exists('h1#TUTORIAL[aria-level="2"]')
    ->element_exists('h2#Hello-World[aria-level="3"]')
    ->element_exists('h2#Hello-World .permalink[tabindex="-1"][aria-hidden=true]');
};

subtest 'Perldoc search' => sub {
  $t->get_ok('/search.json' => {Host => 'docs.mojolicious.org'})->status_is(200)->content_type_like(qr/json/);
  my %index = map { shift(@$_) => $_ } @{$t->tx->res->json};
  ok((grep { $_->[0] eq 'render_later' && $_->[1] eq 'render_later' } @{$index{'Mojolicious::Controller'}}), 'method');
  ok !(grep { $_->[0] eq 'SYNOPSIS' } @{$index{'Mojolicious::Controller'}}), 'no boilerplate';
};

subtest 'Perl' => sub {
  my %host = (Host => 'perl.mojolicious.org');
  $t->get_ok('/' => {%host})
    ->status_is(200)
    ->element_exists('meta[name=robots][content=noindex]')
    ->text_is('title', 'The Perl Programming Language');
  $t->get_ok('/perl.css' => {%host})->status_is(200)->content_type_like(qr/css/);
};

done_testing;
