import mojo from '@mojojs/core';

const app = mojo();

// Render the inline template
app.get('/', async ctx => {
  await ctx.render({inline: template});
});

// WebSocket service used by the template to extract the title from a website
app.websocket('/title', ctx => {
  ctx.plain(async ws => {
    for await (const url of ws) {
      const res = await ctx.ua.get(url);
      const html = await res.html();
      await ws.send(html.at('title').text());
    }
  });
});

const template = `
<script>
  const ws = new WebSocket('<%= ctx.urlFor('title') %>');
  ws.onmessage = event => { document.body.append(event.data) };
  ws.onopen    = event => { ws.send('https://mojolicious.org') };
</script>
`;

app.start();
