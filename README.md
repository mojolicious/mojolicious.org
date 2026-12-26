
  The [Mojolicious](https://mojolicious.org) website.

## Working Locally

  Clone the repository.

    $ git clone https://github.com/mojolicious/mojolicious.org.git
    $ cd mojolicious.org

  Install [Mojolicious](https://mojolicious.org).

    $ curl -L https://cpanmin.us | perl - -M https://cpan.metacpan.org -n Mojolicious

  Start hacking.

    $ morbo mojolicious.pl

  Run the tests.

    $ prove -l t

  The CSS and JavaScript in `public/assets` are built from `assets` with Node.js, and need to be committed.

    $ npm install
    $ npm run build

  The code on the frontpage comes from `examples`, every file is a working application.

## Deploying via Github Actions and Kubernetes

The workflow job requires an environment called `Build` with one secret:

* `KUBE_CONFIG_DATA` - a base64 encoded kube config file for the `github-deployer`
  ServiceAccount from [k8s/github-deployer.yaml](k8s/github-deployer.yaml). Its token
  does not expire and may only restart the site deployments. Build the kube config
  from the `github-deployer-token` Secret in the `mojolicious` namespace.

## Copyright And License

  Copyright (C) 2010-2026, Sebastian Riedel.

  Licensed under the CC-NC-ND License, Version 4.0
  [https://creativecommons.org/licenses/by-nc-nd/4.0](https://creativecommons.org/licenses/by-nc-nd/4.0).
