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
    ->element_exists('.mojo-sidebar a[href="#Hello-World"]')
    ->element_exists('.mojo-perldoc h2#Hello-World');
};

done_testing;
