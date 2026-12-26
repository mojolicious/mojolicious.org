from mojolicious import App

app = App()

app.get('/', lambda ctx: ctx.render(text='I ♥ Mojolicious!'))

app.start()
