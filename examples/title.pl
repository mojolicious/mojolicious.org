use Mojolicious::Lite -signatures, -async_await;

# Render template "index.html.ep" from the DATA section
get '/' => sub ($c) {
  $c->render(template => 'index');
};

# WebSocket service used by the template to extract the title from a website
websocket '/title' => async sub ($c) {
  my $ws = $c->accept;
  while (defined(my $url = await $ws->receive_p)) {
    my $tx = await $c->ua->get_p($url);
    await $ws->send_p($tx->result->dom->at('title')->text);
  }
};

app->start;
__DATA__

@@ index.html.ep
<script>
  const ws = new WebSocket('<%= url_for('title')->to_abs %>');
  ws.onmessage = event => { document.body.append(event.data) };
  ws.onopen    = event => { ws.send('https://mojolicious.org') };
</script>
