use Mojo::Base -strict;

use Test::Mojo;
use Test::More;
use Mojo::File qw(curfile);

my $t = Test::Mojo->new(curfile->dirname->sibling('perl.pl'));

subtest 'Frontpage' => sub {
  $t->get_ok('/')->status_is(200)->element_exists('html[data-theme=light]')->text_like('h1', qr/Write it today/);
  $t->element_exists('.steps .copy[data-command="perl -v"]');
};

subtest 'Community' => sub {
  $t->get_ok('/community')->status_is(200)->text_is('h1', 'Community')->text_is('nav [aria-current]', 'Community');
  $t->element_exists('.scene .moon.theme')
    ->element_exists('.scene .view')
    ->element_exists_not('.walker')
    ->element_exists('.page .quick');
};

subtest 'Accessibility' => sub {
  $t->get_ok('/')->status_is(200)->element_exists($_)
    for 'body > header nav', 'main h1', '.example pre[tabindex="0"][aria-label]', '.steps[role=list]', '[role=status]';
  my $labels = $t->tx->res->dom->find('.copy')->map(attr => 'aria-label')->to_array;
  is_deeply $labels, ['Copy check command'], 'right labels';
};

subtest 'Desert' => sub {
  $t->get_ok('/')->status_is(200)->element_exists("pattern#$_ path.$_") for qw(far mid trail near);
  $t->element_count_is('.scene .walker', 10)->text_like('.scene style', qr/^\@keyframes climb \{0\.000%/);
  $t->element_exists($_) for '.scene .sun.theme', '.scene .moon.theme', 'button.theme';
  $t->element_exists('.walker .lantern');

  subtest 'Every frame of a sprite has the same size' => sub {
    for my $file ($t->app->home->child('sprites')->list->each) {
      my %sizes = map {
        join('x', map {length} split /\n/) => 1
      } split /\n\n/, $file->slurp;
      my ($size) = keys %sizes;
      ok keys %sizes == 1 && $size =~ /^(\d+)(?:x\1)*$/, $file->basename;
    }
  };
};

subtest 'Example' => sub {
  my $code = $t->get_ok('/')->tx->res->dom->at('.example code')->all_text;
  my $dir  = Mojo::File::tempdir;
  $dir->child('top.pl')->spew($code);
  $dir->child('access.log')->spew(join "\n", map {qq{"GET $_ HTTP/1.1"}} qw(/ /docs /));
  is qx{$^X $dir/top.pl $dir/access.log}, "    2  /\n    1  /docs\n", 'right output';

  $dir->child('hello.pl')->spew($t->tx->res->dom->at('.steps code')->all_text);
  is qx{$^X $dir/hello.pl}, "Hello, Perl!\n", 'right output';
};

subtest 'Assets' => sub {
  my $dom = $t->get_ok('/community')->tx->res->dom;
  like $dom->at('link[rel=stylesheet]')->{href}, qr!^/perl\.css\?v=\w{32}$!, 'address depends on the content';
  $t->get_ok($_)->status_is(200) for map { $_->{href} // $_->{src} } $dom->find('link[href], img[src]')->each;
};

done_testing;
