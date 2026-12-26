from mojolicious import App

app = App()


# Render the inline template
@app.get('/')
async def index(ctx):
    await ctx.render(inline=TEMPLATE)


# WebSocket service used by the template to extract the title from a website
@app.websocket('/title')
async def title(ctx):
    ws = await ctx.accept()
    async for url in ws:
        res = await ctx.ua.get(url)
        html = await res.html()
        await ws.send(html.at('title').text())


TEMPLATE = """
<script>
  const ws = new WebSocket('{{ url_for('title') }}');
  ws.onmessage = event => { document.body.append(event.data) };
  ws.onopen    = event => { ws.send('https://mojolicious.org') };
</script>
"""

app.start()
