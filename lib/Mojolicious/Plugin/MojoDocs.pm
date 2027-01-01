package Mojolicious::Plugin::MojoDocs;
use Mojo::Base 'Mojolicious::Plugin', -signatures;

use Mojo::Asset::File;
use Mojo::ByteStream;
use Mojo::DOM;
use Mojo::File 'path';
use Mojo::URL;
use Pod::Simple::XHTML;
use Pod::Simple::Search;

# Title, prefix to remove from labels, and modules for every group in the sidebar, this is also what can be searched
my @NAV = (
  [
    'Guides',
    'Mojolicious::Guides::',
    qw(Mojolicious::Guides Mojolicious::Guides::Tutorial Mojolicious::Guides::Routing Mojolicious::Guides::Rendering),
    qw(Mojolicious::Guides::Growing Mojolicious::Guides::Testing Mojolicious::Guides::Cookbook),
    qw(Mojolicious::Guides::MSGI Mojolicious::Guides::FAQ Mojolicious::Guides::Contributing)
  ],
  [
    'Application',
    '',
    qw(Mojolicious Mojolicious::Lite Mojolicious::Controller Mojolicious::Routes Mojolicious::Routes::Route),
    qw(Mojolicious::Routes::Pattern Mojolicious::Routes::Match Mojolicious::Renderer Mojo::Template),
    qw(Mojolicious::Sessions Mojolicious::Static Mojolicious::Types Mojolicious::Validator),
    qw(Mojolicious::Validator::Validation)
  ],
  [
    'User-Agent and Testing',
    '',
    qw(Mojo::UserAgent Mojo::UserAgent::CookieJar Mojo::UserAgent::Proxy Mojo::UserAgent::Server),
    qw(Mojo::UserAgent::Transactor Test::Mojo ojo)
  ],
  [
    'HTTP and WebSocket',
    '',
    qw(Mojo::Message Mojo::Message::Request Mojo::Message::Response Mojo::Headers Mojo::Parameters Mojo::URL Mojo::Path),
    qw(Mojo::Upload Mojo::Date Mojo::Cookie Mojo::Cookie::Request Mojo::Cookie::Response Mojo::Content),
    qw(Mojo::Content::Single Mojo::Content::MultiPart Mojo::Asset Mojo::Asset::File Mojo::Asset::Memory),
    qw(Mojo::Transaction Mojo::Transaction::HTTP Mojo::Transaction::WebSocket Mojo::WebSocket Mojo::SSE)
  ],
  ['HTML and JSON', '', qw(Mojo::DOM Mojo::DOM::CSS Mojo::DOM::HTML Mojo::JSON Mojo::JSON::Pointer)],
  [
    'Event Loop',
    '',
    qw(Mojo::IOLoop Mojo::IOLoop::Client Mojo::IOLoop::Server Mojo::IOLoop::Stream Mojo::IOLoop::Subprocess),
    qw(Mojo::IOLoop::TLS Mojo::Promise Mojo::EventEmitter Mojo::Reactor Mojo::Reactor::EV Mojo::Reactor::Poll)
  ],
  [
    'Servers',
    '',
    qw(Mojo::Server Mojo::Server::Daemon Mojo::Server::Prefork Mojo::Server::Hypnotoad Mojo::Server::Morbo),
    qw(Mojo::Server::Morbo::Backend Mojo::Server::Morbo::Backend::Poll Mojo::Server::CGI Mojo::Server::MSGI),
    qw(Mojo::Server::PSGI)
  ],
  [
    'Utilities', '',
    qw(Mojo Mojo::Base Mojo::BaseUtil Mojo::ByteStream Mojo::Cache Mojo::Collection Mojo::DynamicMethods),
    qw(Mojo::Exception Mojo::File Mojo::HelloWorld Mojo::Home Mojo::Loader Mojo::Log Mojo::Util)
  ],
  [
    'Plugins',
    'Mojolicious::Plugin::',
    qw(Mojolicious::Plugins Mojolicious::Plugin Mojolicious::Plugin::Config Mojolicious::Plugin::DefaultHelpers),
    qw(Mojolicious::Plugin::EPLRenderer Mojolicious::Plugin::EPRenderer Mojolicious::Plugin::HeaderCondition),
    qw(Mojolicious::Plugin::JSONConfig Mojolicious::Plugin::Mount Mojolicious::Plugin::NotYAMLConfig),
    qw(Mojolicious::Plugin::TagHelpers)
  ],
  [
    'Commands',
    'Mojolicious::Command::',
    qw(Mojolicious::Commands Mojolicious::Command Mojolicious::Command::cgi Mojolicious::Command::daemon),
    qw(Mojolicious::Command::eval Mojolicious::Command::get Mojolicious::Command::prefork Mojolicious::Command::psgi),
    qw(Mojolicious::Command::routes Mojolicious::Command::version Mojolicious::Command::Author::cpanify),
    qw(Mojolicious::Command::Author::generate Mojolicious::Command::Author::generate::app),
    qw(Mojolicious::Command::Author::generate::dockerfile Mojolicious::Command::Author::generate::lite_app),
    qw(Mojolicious::Command::Author::generate::makefile Mojolicious::Command::Author::generate::plugin),
    qw(Mojolicious::Command::Author::inflate)
  ],
  [
    'Minion',
    '',
    qw(Minion Minion::Guide Minion::Job Minion::Worker Minion::Iterator Minion::Util Minion::Backend Minion::Backend::Pg),
    qw(Mojolicious::Plugin::Minion Mojolicious::Plugin::Minion::Admin Minion::Command::minion),
    qw(Minion::Command::minion::job Minion::Command::minion::schedule Minion::Command::minion::worker)
  ]
);

# Almost every module has these, so they are not worth finding
my $BOILERPLATE = qr/^(?:NAME|SYNOPSIS|DESCRIPTION|ATTRIBUTES|METHODS|EVENTS|FUNCTIONS|OPERATORS|SEE ALSO)$/;

sub register ($self, $app, $conf) {
  my (@nav, @index);
  for my $group (@NAV) {
    my ($title, $prefix, @modules) = @$group;

    my @pages;
    for my $module (@modules) {

      # Not every version of Mojolicious has all modules
      next unless my $path = _find($module);
      my $label = $module eq 'Mojolicious::Guides' ? 'Overview' : $module =~ s/^\Q$prefix\E//r;
      push @pages, {module => $module, label => $label};
      push @index, [$module, _headings(path($path)->slurp)];
    }
    push @nav, {title => $title, pages => \@pages} if @pages;
  }

  $app->defaults(perldoc_nav => \@nav);
  $app->helper(perldoc => sub { \&_perldoc });
  $app->helper(
    perldoc_search => sub {
      sub ($c) {
        $c->res->headers->cache_control('max-age=3600');
        $c->render(json => \@index);
      }
    }
  );
}

sub _find ($module) {
  my $path = Pod::Simple::Search->new->find($module, map { $_, "$_/pods" } @INC);
  return $path && -r $path ? $path : undef;
}

sub _headings ($src) {
  return
    map { [$_->all_text, $_->{id}] }
    grep { $_->all_text !~ $BOILERPLATE } Mojo::DOM->new(_pod_to_html($src))->find('h1, h2, h3, h4')->each;
}

sub _indentation ($pod) {
  (sort map {/^(\s+)/} @$pod)[0];
}

sub _html ($c, $src, $mod_path) {

  # Rewrite links
  my $dom     = Mojo::DOM->new(_pod_to_html($src));
  my $perldoc = $c->url_for(module => undef)->to_abs;
  my $path    = $perldoc->path;
  $path->trailing_slash(1) if @$path;
  $_->{href} =~ s!^https://metacpan\.org/pod/!$perldoc! and $_->{href} =~ s!::!/!gi
    for $dom->find('a[href]')->map('attr')->each;

  # Rewrite code blocks for syntax highlighting and correct indentation
  for my $e ($dom->find('pre > code')->each) {
    next if $e->content !~ /^\s*(?:\$|Usage:)\s+/m and $e->content =~ /[\$\@\%]\w|-&gt;\w|^use\s+\w|^#|^&lt;|^\[/m;
    my $class = $e->attr->{class};
    $e->attr->{class} = defined $class ? "$class nohighlight" : 'nohighlight';
  }

  # Rewrite headers
  my $toc = Mojo::URL->new->fragment('toc');
  my $parent;
  my @parts;
  for my $e ($dom->find('h1, h2, h3, h4')->each) {

    # Detect parent class
    my $text = $e->all_text;
    if ($text =~ /methods/i && (my $next = $e->next)) {
      $parent = $1 if $next->all_text =~ /inherits all methods from ([A-Za-z0-9\:]+)/i;
    }

    push @parts, [] if $e->tag eq 'h1' || !@parts;
    my $link = Mojo::URL->new->fragment($e->{id});
    push @{$parts[-1]}, $text, $link;

    # The outline has the same links for keyboards and screen readers
    my $permalink = $c->link_to('#' => $link, class => 'permalink', tabindex => -1, 'aria-hidden' => 'true');
    $e->content($permalink . $c->link_to($text => $toc));

    # The name of the module is the only top level heading
    $e->attr('aria-level' => substr($e->tag, 1) + 1);
  }

  # Try to find a title
  my $title = 'Perldoc';
  $dom->find('h1 + p')->first(sub { $title = $_->text });

  # Combine everything to a proper response
  my $is_doc = $mod_path =~ /pod$/i;
  $c->content_for(perldoc => "$dom");
  $c->render('mojodocs/mojodocs', title => $title, parts => \@parts, parent => $parent, is_doc => $is_doc);
}

sub _perldoc ($c) {

  # Find module or redirect to CPAN
  my $module = join '::', split('/', $c->param('module'));
  $c->stash(cpan => "https://metacpan.org/pod/$module");
  return $c->redirect_to($c->stash('cpan')) unless my $path = _find($module);

  my $src = path($path)->slurp;
  $c->respond_to(txt => {data => $src}, html => sub { _html($c, $src, $path) });
}

sub _pod_to_html {
  return '' unless defined(my $pod = ref $_[0] eq 'CODE' ? shift->() : shift);

  my $parser = Pod::Simple::XHTML->new;
  $parser->perldoc_url_prefix('https://metacpan.org/pod/');
  $parser->$_('') for qw(html_header html_footer);
  $parser->anchor_items(1);
  $parser->strip_verbatim_indent(\&_indentation);
  $parser->output_string(\(my $output));
  return $@ unless eval { $parser->parse_string_document("$pod"); 1 };

  return $output;
}

1;
