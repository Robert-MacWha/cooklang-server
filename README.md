# cooklang-server

> NOTE: This server was primarily vibe-coded with heavy use of claude code and built for personal use.

A minimal recipe web server for browsing [cooklang](https://cooklang.org) recipes.

## NixOS

Add as a flake input and enable the service:

```nix
{
  inputs.cooklang-server.url = "github:Robert-MacWha/cooklang-server";

  outputs = { nixpkgs, cooklang-server, ... }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      modules = [
        cooklang-server.nixosModules.default
        {
          services.cooklang-server = {
            enable = true;
            port = 3000;
            openFirewall = true;

            # Recipes live in /var/lib/cooklang-server/recipes, hard-reset
            # from this repo on startup and every `syncInterval` minutes.
            repo = "https://github.com/<you>/recipes.git";
            ref = "main";
            syncInterval = 60;
          };
        }
      ];
    };
  };
}
```

The **Refresh** button in the header re-syncs recipes from `repo` right away.

## Development

```sh
nix develop
npm install
npm run dev
```

`RECIPES_DIR` (env var, default `./recipes`) controls where recipes are loaded from. Set `RECIPES_REPO` (and optionally `RECIPES_REF`, `SYNC_INTERVAL_MINUTES`) to sync that directory from a git repo. This hard-resets it and deletes untracked files.

```sh
npm run check
npm run build
```
