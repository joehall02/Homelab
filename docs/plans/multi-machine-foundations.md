# Multi-machine foundations plan

Plan for turning this repo from one NixOS server into a config for several
machines, then moving the Mac mini's setup into it from
[MacNewStarter](https://github.com/joehall02/MacNewStarter) (shell scripts and
symlinks). A NixOS laptop follows later, using the same layout. Nothing here
is built yet.

MacNewStarter itself stays as it is. Nothing inside it is deleted, so it remains
the Mac's rollback path.

## Decisions

| Topic | Decision | Why |
| --- | --- | --- |
| Layout | Files grouped in three layers: **machine** (`hosts/<name>/`), **operating system** (`modules/nixos/`, `modules/darwin/`) and **app** (`home/apps/`, `dotfiles/`) | Adding a machine means adding a folder in `hosts/` and listing what it uses, not copying another machine's files |
| Machines | `nixosConfigurations.homelab`, `darwinConfigurations.macmini`, later `nixosConfigurations.laptop`, each built by a helper in `lib/` | Every machine gets the same `private`, `host`, `username` and Home Manager wiring |
| Choosing apps | Each machine's `home.nix` imports the `home/apps/*.nix` modules it wants | One line shares an app with another machine, and the file shows what each machine has |
| Dotfiles | **Plain config files in `dotfiles/`**, in each app's own format, linked into place as **live links on every machine**, the homelab included. Nix generates a file only when it needs a Nix value (a secret's path, a `private.nix` value) | Anyone can copy a config without Nix. Edits apply at once, and apps that save their own settings keep working. One rule everywhere |
| Mac system config | nix-darwin | Declares macOS settings and Homebrew from the same flake |
| Mac software | **Homebrew, declared in nix-darwin** (`homebrew.brews`, `casks`, `taps`). Not nixpkgs | GUI apps fit macOS better as casks: stable paths, Spotlight and app permissions keep working. Using brew for everything keeps one package manager |
| NixOS software | nixpkgs, as now | |
| Deploying | `deploy.sh` stays as it is, homelab only. Other machines run `nixos-rebuild` or `darwin-rebuild` by hand, always with `--flake path:.#<name>` | It's a purpose-built script for a remote server; the Mac and laptop rebuild themselves. `path:` reads the folder as it is on disk: plain `.` only sees files git tracks, which leaves out `private.nix` and new files, as `check.sh` already explains |
| `private.nix` | Not in git. The Mac's copy is the main one. `deploy.sh` copies it to the homelab; other machines get it with `scp` when set up and after it changes | It holds private values, so it can't come with the clone |
| `flake.lock` | Updated in one place: `./deploy.sh --update`, or `nix flake update` on the Mac, then committed. Other machines pull it with git | Every machine then builds from the same versions |
| `stateVersion` | Set per machine, in `hosts/<name>/default.nix` (`system.stateVersion`) and `hosts/<name>/home.nix` (`home.stateVersion`), to the release the machine was installed on. Never changed | Each machine keeps the defaults it started with; a laptop installed later shouldn't inherit the homelab's |
| Kokoro | Kokoro-FastAPI run natively with `uv` on the Mac's **GPU (MPS)**, as a launchd agent | Same API and API keys as the Docker image, so Open WebUI doesn't change. The GPU should be faster than the CPU-only Docker image |
| Docker | Not migrated. The `docker-desktop` cask stays for dev work | Kokoro is the only container still in use |
| MacNewStarter | Kept, untouched | Rollback, and its history |

## Repo layout

Proposed. Names can change during phase 0.

```
flake.nix                    # One entry per machine, built with the helpers in lib/
lib/
  mk-nixos.nix               # Builds a NixOS machine: specialArgs, Home Manager, sops
  mk-darwin.nix              # Builds a nix-darwin machine
hosts/
  homelab/
    default.nix              # Was configuration.nix: imports what this machine uses
    hardware-configuration.nix
    home.nix                 # This machine's apps and home.stateVersion
    ...                      # Homelab-only modules (VPN namespace, graphics, ...)
  macmini/
    default.nix              # system.primaryUser, system.defaults, imports
    homebrew.nix             # This Mac's brews, casks and taps
    kokoro.nix               # Only this machine runs Kokoro
    home.nix
  laptop/                    # Later
    default.nix
    hardware-configuration.nix
    home.nix
modules/
  common/                    # Every machine: nix settings, the user, sops wiring
  nixos/                     # Every NixOS machine: networking basics, tailscale, ssh
  darwin/                    # Every Mac: Homebrew settings, sops-nix for darwin
  desktop/                   # NixOS machines with a screen: the laptop, later others
services/                    # Server services, unchanged. Only hosts/homelab imports them
home/
  common.nix                 # Every user: the dotfile link helper and shared settings
  apps/                      # One module per app. A machine opts in by importing it
    zsh.nix
    oh-my-zsh.nix            # Plugins on top of zsh.nix; the homelab lists it
    starship.nix
    fzf.nix                  # Nix options only (key bindings, fd commands), no dotfile
    zoxide.nix
    eza.nix
    bat.nix
    btop.nix
    fastfetch.nix
    nvim.nix
    lazygit.nix
    aerospace.nix            # Mac only in practice
    sketchybar.nix
    borders.nix
    vscode.nix
    opencode.nix
    claude-code.nix
dotfiles/                    # Plain configs, as they are, shareable without Nix
  zsh/
    aliases.zsh
    env.zsh
    options.zsh              # setopts
    os/darwin.zsh            # brew shellenv, brew completions, nvm
    os/linux.zsh
    hosts/macmini.zsh        # Optional per-machine extras
  starship/starship.toml
  btop/btop.conf
  nvim/
  lazygit/config.yml
  aerospace/aerospace.toml
  sketchybar/
  borders/bordersrc
  vscode/
  opencode/
  claude/
  ...
secrets/
  homelab.yaml               # Was secrets.yaml
  macmini.yaml
  laptop.yaml                # Later
private.nix                  # Shared values plus one attribute set per machine
```

### How it fits together

**`private.nix`** holds shared values at the top and one attribute set per
machine:

```nix
{
  domain = "...";
  hosts = {
    homelab = { repoDir = "/home/<HOME>/nixos-config"; lanIp = "..."; mediaDir = "..."; ... };
    macmini = { repoDir = "/Users/<HOME>/Developer/Homelab"; ip = "..."; ... };
    laptop  = { repoDir = "/home/<HOME>/Developer/Homelab"; };
  };
}
```

`lib/mk-*.nix` passes both `private` and `host = private.hosts.<name>` to every
module, so a module uses `host.mediaDir` rather than a full path.

**The dotfile helper** in `home/common.nix` makes every link a live link into
the machine's checkout:

```nix
dotfile = path: config.lib.file.mkOutOfStoreSymlink "${host.repoDir}/dotfiles/${path}";
```

**An app module** links its files, and installs the package only on NixOS:

```nix
# home/apps/nvim.nix
{ dotfile, lib, pkgs, ... }:
{
  xdg.configFile."nvim".source = dotfile "nvim";
  home.packages = lib.optional pkgs.stdenv.isLinux pkgs.neovim;
}
```

**A machine's `home.nix`** lists its apps:

```nix
# hosts/macmini/home.nix
{
  imports = map (app: ../../home/apps/${app}.nix) [
    "zsh" "starship" "fzf" "nvim" "lazygit" "btop"
    "aerospace" "sketchybar" "borders" "vscode" "opencode" "claude-code"
  ];
}
```

Don't use Home Manager's `programs.<app>` modules for apps that have a dotfile:
they write a read-only config, and on the Mac they'd also install the app from
nixpkgs. Apps whose options are shell wiring rather than a config file (fzf,
zoxide, eza, bat) keep using `programs.<app>`.

## Dotfiles

Every file in `dotfiles/` is linked into place as a live link, on every
machine. Edits apply at once, and apps that save their own settings (VS Code,
Claude Code, lazy.nvim's lockfile) write into the repo, so nothing an app
saves is lost or fails.

What follows from that:

- **The checkout is the live config.** Switching branches or checking out an
  old commit changes the machine's configs straight away, without a switch.
- **Git is the undo.** `--rollback` doesn't cover these files. Commit a
  working config before experimenting.
- **Settings changed in apps show up in `git status`.** Check the diff before
  committing: an app can save something private, such as an API key typed
  into a settings screen.
- **The checkout must stay at `host.repoDir`.** Moving it breaks every link
  until `private.nix` is updated and the machine is switched again.
- **On the homelab, the checkout is the copy `deploy.sh` makes** in
  `~/nixos-config`. A deploy updates the homelab's dotfiles as soon as rsync
  finishes. If an app on the homelab saves its own config, the next deploy
  stops because files changed there; bring them back with
  `./deploy.sh --pull` and review them. Shared configs should avoid saving on
  their own for this reason: `btop.conf` sets `save_config_on_exit = false`.

Configs generated by Nix, because they need a Nix value, are read-only files in
the Nix store, as the generated `~/.zshrc` is.

### Shell

Nix does the plumbing and the shell's content stays in plain files.
`home/apps/zsh.nix` sets up `programs.zsh` the same way on every machine
(autosuggestions, syntax highlighting, completions, history), links
`~/.config/zsh` to `dotfiles/zsh/`, and makes the generated `~/.zshrc` source,
in order:

1. Every `*.zsh` file at the top of `~/.config/zsh/`.
2. `os/darwin.zsh` or `os/linux.zsh`, for the machine's system.
3. `hosts/<name>.zsh`, if it exists.

Anything that needs a Nix value is set by `programs.zsh` itself, such as
`sessionVariables` from `private.nix`. Optional shell extras are app modules
too: the homelab lists `oh-my-zsh` (plugins `sudo`, `systemd`,
`colored-man-pages`, `extract`), the Mac doesn't.

## Phases

### 0. Restructure, on the homelab alone

Move the existing homelab config into the new layout before any new machine is
added. Do it as its own commits, deployed and checked before phase 1.

- [x] Add `lib/mk-nixos.nix` and build `nixosConfigurations.homelab` with it. The
  name stays `homelab`, so `deploy.sh` needs no change.
- [x] Move `configuration.nix` and `hardware-configuration.nix` into
  `hosts/homelab/`, with `git mv`. Moving the generated file is fine; editing
  it isn't.
- [x] Sort `modules/*.nix`: what any NixOS machine would use goes in
  `modules/nixos/` or `modules/common/`, what only the homelab uses (the VPN
  namespace, graphics, its static address) goes in `hosts/homelab/`.
- [x] Restructure `private.nix` into shared values and `hosts.homelab`, update
  every module that reads it, and mirror the shape in `private.example.nix`.
  `hosts.homelab.repoDir` is `~/nixos-config`, where `deploy.sh` copies the
  repo.
- [x] Split `home/homelab.nix` into `home/common.nix`, `home/apps/*.nix` and
  `hosts/homelab/home.nix`. `home.stateVersion` (`26.05`) moves to
  `hosts/homelab/home.nix` unchanged, and `system.stateVersion` stays in
  `hosts/homelab/default.nix` unchanged. `home/common.nix` comes with the
  next step, since its first content is the dotfile helper.
- [ ] Move the homelab's configs into `dotfiles/`:

  | In `home/homelab.nix` now | Becomes |
  | --- | --- |
  | `programs.btop.settings` | `dotfiles/btop/btop.conf` with `theme_background = false`, `proc_tree = true` and `save_config_on_exit = false`. btop fills in the rest with defaults |
  | `programs.zsh` | `home/apps/zsh.nix`, with the shell's content in `dotfiles/zsh/`. Oh My Zsh is its own app module, `home/apps/oh-my-zsh.nix` |
  | starship, fastfetch | App modules. No config yet; one goes in `dotfiles/` when added |
  | fzf, zoxide, eza, bat | App modules, still Nix options |

- [ ] Rename `secrets/secrets.yaml` to `secrets/homelab.yaml` and give
  `.sops.yaml` one creation rule per machine file (see [Secrets](#4-secrets)).
- [ ] `check.sh` evaluates every machine in the flake.
- [ ] Run `./check.sh`, deploy, and check that services, the shell and btop work
  as before.

### 1. Add the Mac to the flake

- [ ] Add the `nix-darwin` input on the release branch matching nixpkgs, with
  `inputs.nixpkgs.follows = "nixpkgs"`.
- [ ] Add `lib/mk-darwin.nix` and `darwinConfigurations.macmini`
  (`aarch64-darwin`).
- [ ] Add `hosts/macmini/` and `modules/darwin/`, and `hosts.macmini` in
  `private.nix` (its `repoDir`, the folder aliases' paths and Kokoro's folder),
  with placeholders in `private.example.nix`.
- [ ] `./check.sh` must evaluate both machines.

`deploy.sh` runs `check.sh` first, so from here on a broken Mac config also
stops a homelab deploy. Fix the Mac's config first, or deploy with `--force`,
which skips the check.

### 2. Homebrew

Port the three Brewfiles to `hosts/macmini/homebrew.nix`. The Homebrew
settings every Mac would share go in `modules/darwin/`. Before cut-over,
compare the list with `brew bundle dump` from the
[inventory](#5-backup-and-inventory): anything installed but not listed should
either be added or left out on purpose.

### 3. Shell and configs

Copy each config from MacNewStarter into `dotfiles/<app>/` unchanged, add an
app module in `home/apps/` for each, and list them in `hosts/macmini/home.nix`,
as in [Where each part goes](#where-each-part-of-macnewstarter-goes).
`./check.sh` must pass.

### 4. Secrets

Each machine has its own secrets file, encrypted to that machine's key plus the
editing key, so no machine can read another's. `.sops.yaml` gets one creation
rule per file:

| File | Recipients |
| --- | --- |
| `secrets/homelab.yaml` | `&homelab`, plus the editing key |
| `secrets/macmini.yaml` | The Mac mini's key, plus the editing key |
| `secrets/laptop.yaml` | The laptop's key, plus the editing key (later) |

- [ ] Decide where the Mac's age key lives. If the Mac mini is the machine with
  the `&mac` key in `.sops.yaml`, reuse it; otherwise generate one.
- [ ] Add `secrets/macmini.yaml` with `kokoro-api-key` and `openai-api-key`.
- [ ] Add sops-nix's nix-darwin module in `modules/darwin/` and check where it
  decrypts to on macOS.

Kokoro waits for phase 7, so the cut-over doesn't change two things at once.

### 5. Backup and inventory

Run on the Mac just before cut-over.

**Time Machine.** Two restore points: a full backup, and a local APFS
snapshot, which is the fastest to roll back to.

```sh
tmutil destinationinfo                 # A backup disk is set up and reachable
# Each should print "[Included]"
tmutil isexcluded ~/Developer/MacNewStarter ~/.config ~/.oh-my-zsh \
  ~/.local/share/zap ~/.vscode "$HOME/Library/Application Support/Code/User"
tmutil startbackup --block             # Waits until the backup finishes
tmutil latestbackup                    # Should show one from just now
tmutil localsnapshot
tmutil listlocalsnapshots /
```

If anything is excluded, include it (System Settings › General › Time Machine
› Options) and back up again. `/nix` doesn't need backing up; it can be
rebuilt.

**Inventory**, kept outside both repos:

```sh
mkdir -p ~/macnewstarter-untangle && cd ~/macnewstarter-untangle

# Every link MacNewStarter made
find ~ ~/.config ~/Docker "$HOME/Library/Application Support/Code/User" \
  -maxdepth 1 -type l -lname '*MacNewStarter*' -exec ls -l {} + 2>/dev/null > symlinks.txt

# Files MacNewStarter moved aside before linking
find ~ ~/.config ~/Docker "$HOME/Library/Application Support/Code/User" \
  -maxdepth 1 -name '*.backup_*' 2>/dev/null > backups.txt

brew bundle dump --file=Brewfile.before --force   # Everything brew installed
brew services list > brew-services.txt
code --list-extensions > vscode-extensions.txt
ls ~/.local/share/zap/plugins ~/.oh-my-zsh/custom > shell-plugins.txt
```

Check `symlinks.txt` against the [cut-over](#6-cut-over) table. Anything else
on it was linked by hand and needs a home in the config, or a note to leave it.

### 6. Cut-over

What MacNewStarter left on the Mac, assuming every `run.sh` option has been run
at some time:

| Left by | On the Mac | At cut-over |
| --- | --- | --- |
| Install Xcode CLI Tools | Xcode Command Line Tools | Keep. Homebrew and git need them |
| Install Homebrew | `/opt/homebrew` | Keep. nix-darwin drives it from now on |
| Upgrade Bash | brew's `bash` | Keep, in `homebrew.brews` |
| Install CLI Tools, Packages, GUI Apps | Formulae, casks, taps | Keep. nix-darwin now owns the lists |
| Install VSCode Extensions | `~/.vscode/extensions` | Keep. The declared list now owns them |
| Install Zap ZSH | `~/.local/share/zap` | Remove after the switch works |
| Install Oh My Zsh | `~/.oh-my-zsh` | Remove after the switch works |
| Setup Dotfiles | Links in `~` for `.zshrc`, `.zshrc.primary`, `.zshrc.ohmyzsh`, `.aerospace.toml`, `.nanorc` | Remove the links |
| Setup Configs | Links in `~/.config` for each entry in `configs/` | Remove the links |
| Setup Docker | Links in `~/Docker` for `kokoro`, `media-stack`, `open-webui` | Remove the links and the empty `~/Docker`. The compose files and volumes stay in MacNewStarter |
| Setup VSCode Settings | Links for `settings.json`, `keybindings.json` | Remove the links |
| Any of the setup options | `*.backup_<timestamp>` files | Review with `backups.txt`, after the switch |
| `brew services` started by hand | Entries in `brew-services.txt` | Stop any that the config doesn't declare (ollama, for example), or declare them |

Steps. Do them in one go, in one terminal window: removing `~/.zshrc` leaves
new shells bare until the switch finishes.

1. [ ] **Remove MacNewStarter's links.** Only links into MacNewStarter are
   touched, and nothing inside MacNewStarter changes:
   ```sh
   find ~ ~/.config ~/Docker "$HOME/Library/Application Support/Code/User" \
     -maxdepth 1 -type l -lname '*MacNewStarter*' -print -delete 2>/dev/null
   rmdir ~/Docker
   ```
2. [ ] **Install nix-darwin and switch**, from the repo, using the install command
   in the nix-darwin README for the pinned release branch. It's along the lines
   of:
   ```sh
   sudo nix run nix-darwin/<release-branch>#darwin-rebuild -- switch --flake path:.#macmini
   ```
   If it stops on files in `/etc` it doesn't recognise (`/etc/nix/nix.conf`,
   `/etc/zshrc`, `/etc/bashrc`), move each aside with the suffix it asks for
   (`.before-nix-darwin`) and run it again. After this, `darwin-rebuild` is on
   `PATH`.
3. [ ] **Check**, in a new terminal window:
   - [ ] The prompt, aliases, completions, fzf keys and `nvm` work.
   - [ ] `brew bundle check` passes, and `brew services list` shows sketchybar
     and borders running.
   - [ ] AeroSpace, SketchyBar and borders look as before.
   - [ ] Neovim opens, and LazyVim installs its plugins. `lazy-lock.json`
     changes show up in the repo's `git status`.
   - [ ] Links point into the repo: `ls -l ~/.config/aerospace ~/.config/nvim`.
   - [ ] VS Code has its settings, keybindings and extensions.
   - [ ] opencode, lazygit and Claude Code start with their settings.
4. [ ] **Tidy up**, once everything works:
   ```sh
   rm -rf ~/.local/share/zap ~/.oh-my-zsh
   ```
   Delete the `*.backup_*` files from `backups.txt` once you've checked none
   hold anything you need.

### 7. Kokoro

1. [ ] Stop the Docker container, so port 8880 is free:
   `docker stop kokoro && docker rm kokoro`.
2. [ ] Import `hosts/macmini/kokoro.nix` and switch.
3. [ ] Watch `~/Library/Logs/kokoro.log` through the first start (dependencies
   and the model download).
4. [ ] Run the [test](#kokoro) from the homelab, then a voice call.
5. [ ] Restart the Mac, log in, and check Kokoro comes back on its own.

### 8. Docs

- [ ] `README.md`: several machines, not one; the layout and each machine's
  commands.
- [ ] `AGENTS.md`: replace the "single NixOS machine" assumption with the three
  layers (machine, operating system, app) and where each kind of change goes;
  update "Where do I change…"; brew-not-nixpkgs on Macs; and app configs as
  plain files in `dotfiles/`, an exception to "declare everything in Nix".
- [ ] `docs/machines/index.md` and a new `docs/machines/macmini.md`.
- [ ] `docs/deployment.md`: `deploy.sh` for the homelab, `darwin-rebuild` and
  `nixos-rebuild` by hand on other machines, and `check.sh` covering all of
  them.
- [ ] `docs/secrets.md`: one secrets file per machine, and the Mac's key.
- [ ] `docs/ai.md`: the Mac mini Kokoro section and the voice notes say it runs
  in Docker on the CPU. Rewrite them for the native GPU setup.

## Adding another machine

The steps for a new NixOS machine, using the laptop as the example. A new Mac
differs only where noted.

### On the new machine

1. [ ] **Install the operating system.** NixOS from the normal installer. A Mac
   needs Nix from the official installer first (see
   [How Nix is installed on the Mac](#how-nix-is-installed-on-the-mac)).
2. [ ] **Clone the repo** to the path that will be its `repoDir`, such as
   `~/Developer/Homelab`. On a fresh NixOS, git comes from
   `nix-shell -p git`.
3. [ ] **Copy `private.nix` from the Mac** into the clone:
   `scp <mac>:Developer/Homelab/private.nix ~/Developer/Homelab/`.
4. [ ] **NixOS only: keep the generated hardware config.** Copy
   `/etc/nixos/hardware-configuration.nix` to `hosts/laptop/`, and never edit
   it after that.
5. [ ] **Get the machine's age key**, which sops uses to decrypt its secrets. On
   NixOS it comes from the SSH host key the installer made:
   ```sh
   nix-shell -p ssh-to-age --run 'ssh-to-age < /etc/ssh/ssh_host_ed25519_key.pub'
   ```
   On a Mac, use or generate a key as in [Secrets](#4-secrets).

### In the repo

These can be done on the Mac or on the new machine; commit them, and copy the
updated `private.nix` back to the Mac if it was changed elsewhere.

6. [ ] **`hosts/laptop/default.nix`**: imports `modules/common/`,
   `modules/nixos/` and `modules/desktop/` (none of `services/`), sets the
   hostname, and sets `system.stateVersion` to the release it was installed
   on (the value in the installer's `/etc/nixos/configuration.nix`).
7. [ ] **`hosts/laptop/home.nix`**: the list of apps from `home/apps/`, and
   `home.stateVersion` set to the same release.
8. [ ] **`flake.nix`**: `nixosConfigurations.laptop`, built with
   `lib/mk-nixos.nix` (`darwinConfigurations.<name>` with `lib/mk-darwin.nix`
   for a Mac).
9. [ ] **`private.nix`**: add `hosts.laptop`, with at least `repoDir`, and the same
   shape with placeholders in `private.example.nix`.
10. [ ] **Secrets**: add the age key to `.sops.yaml` with a creation rule for
    `secrets/laptop.yaml`, then create the file with `sops secrets/laptop.yaml`.
    If the machine needs no secrets yet, skip this; add them later, before the
    first switch that uses one.
11. [ ] **Shell extras**, if any: `dotfiles/zsh/hosts/laptop.zsh`.
12. [ ] **Check**: `./check.sh` must pass for every machine.

### First switch

13. [ ] On the new machine, from the clone (after a `git pull` if the repo
    changes were made elsewhere):
    ```sh
    sudo nixos-rebuild switch --flake path:.#laptop
    ```
    A fresh NixOS may not have flakes turned on yet; add
    `--extra-experimental-features "nix-command flakes"` for this first run.
    A new Mac installs nix-darwin on its first switch instead, as in
    [Cut-over](#6-cut-over).
14. [ ] **Check it worked**, in a new terminal:
    - [ ] The shell has its prompt, aliases and completions.
    - [ ] Links point into the repo: `ls -l ~/.config/zsh ~/.config/nvim`.
    - [ ] Any secrets exist where the services expect them.
15. [ ] **Add it to the docs**: a row in `docs/machines/index.md` and a page in
    `docs/machines/`.

From then on, rebuild on the machine with
`sudo nixos-rebuild switch --flake path:.#laptop` after `git pull`.

## Mac mini details

### How Nix is installed on the Mac

The Mac has Nix from the **official installer** (`org.nixos.nix-daemon`, Nix
2.35.4), not Determinate's, and no nix-darwin yet. So nix-darwin can manage Nix
itself (the default `nix.enable = true`). On the first switch it will refuse
to overwrite files the installer made, such as `/etc/nix/nix.conf`; see
[Cut-over](#6-cut-over).

Known rough edges of Nix on macOS:

- **Major macOS updates can break Nix.** macOS 15 took over the user IDs of
  Nix's build users (`_nixbld1` to `_nixbld4`) and builds failed until they
  were repaired. macOS updates can also reset `/etc/zshrc`; the next
  `darwin-rebuild switch` writes it again. After a major macOS update, run
  a switch before anything else and check the
  [nix-darwin issues](https://github.com/nix-darwin/nix-darwin/issues) if it
  fails.
- **`darwin-rebuild switch` runs as root** (`sudo`).
- **Apps from the Nix store lose macOS permissions** (Accessibility, Screen
  Recording) when their store path changes on update. Using casks avoids this.

Everyday command on the Mac: `sudo darwin-rebuild switch --flake path:.#macmini`.

### Where each part of MacNewStarter goes

| MacNewStarter | Here | Notes |
| --- | --- | --- |
| `lists/Brewfile.cli`, `Brewfile.packages` | `homebrew.brews` in `hosts/macmini/homebrew.nix` | 1:1. Includes `bash`, which MacNewStarter's scripts need (`#!/opt/homebrew/bin/bash`) |
| `lists/Brewfile.gui` | `homebrew.casks` and `homebrew.taps` | Includes `docker-desktop`. Check whether nix-darwin can express the Brewfiles' `trusted: true` on taps |
| `lists/vscode-extensions.txt` | `homebrew.vscode`, if nix-darwin has it (brew bundle supports `vscode` entries) | Otherwise a list in `home/apps/vscode.nix` |
| `dotfiles/.zshrc*`, `configs/shell/` | `dotfiles/zsh/`, with Mac-only parts in `os/darwin.zsh` | See [Shell](#shell-1) |
| `configs/*`, `dotfiles/.aerospace.toml`, `.nanorc` | Copied as they are into `dotfiles/<app>/`, with an app module each | See [Configs](#configs) |
| `vscode/` | `dotfiles/vscode/` | See [Configs](#configs) |
| `~/.claude` and nono (MacNewStarter's `docs/todos.md`) | `dotfiles/claude/`, `dotfiles/nono/`, one link per user-written file | Never the whole folder: it holds transcripts and caches |
| `docker/kokoro` | `hosts/macmini/kokoro.nix` | See [Kokoro](#kokoro) |
| `docker/media-stack`, `docker/open-webui` | Nothing | Already run on the homelab |
| `scripts/`, `run.sh`, `utils/` | Nothing | `darwin-rebuild switch` replaces them |

### Homebrew settings

- `onActivation.cleanup = "none"` to start with. Move to `"uninstall"` (or
  `"zap"`) only once `brew bundle dump` matches the config, because both
  remove anything not listed, including apps installed by hand.
- `onActivation.autoUpdate` and `upgrade` off, matching MacNewStarter's
  `--no-upgrade`: a switch shouldn't turn into an upgrade of everything.
  Upgrade on purpose with `brew upgrade`.
- Analytics off: `HOMEBREW_NO_ANALYTICS=1`.
- Services: sketchybar and borders are started by brew
  (`start_service = true` on their `homebrew.brews` entries, if nix-darwin
  supports it), so there is one launcher each. Home Manager only links their
  config.

### Shell

| From | To |
| --- | --- |
| Zap and its plugins | `home/apps/zsh.nix`: autosuggestions, syntax highlighting, completions. `zsh-lsd` becomes `ls` aliases in `dotfiles/zsh/aliases.zsh`; `supercharge` becomes the `setopt`s it sets, in `dotfiles/zsh/options.zsh` |
| Oh My Zsh (`.zshrc.ohmyzsh`, `~/.oh-my-zsh`) | Dropped on the Mac. `.zshrc.primary` doesn't use it |
| `brew --prefix` completions, `nvm`, Docker completions | `dotfiles/zsh/os/darwin.zsh`, with `brew shellenv` first so brew's tools are on `PATH` |
| fzf, starship | `home/apps/fzf.nix` and `starship.nix`, shared with the homelab. `starship.toml` is a plain file in `dotfiles/starship/` |
| `aliases.zsh` | `dotfiles/zsh/aliases.zsh`, as it is. `mns` and `mns-dir` go. Folder aliases use variables such as `$DEV_DIR`, which `programs.zsh.sessionVariables` sets from `host` in `private.nix` |
| `env.zsh` | Plain variables stay in `dotfiles/zsh/env.zsh`. `OPENAI_API_KEY` is read at runtime from the sops secret file, so the key is never in the repo. The media-stack, Open WebUI and Kokoro Docker variables are dropped |
| `dotfiles/.zshrc` | Review by hand before cut-over: Claude's sandbox can't read it, so nothing in it is accounted for yet. What it sets goes in `dotfiles/zsh/` unless it needs Nix |

### Configs

| App | Linked | Notes |
| --- | --- | --- |
| AeroSpace | `aerospace/aerospace.toml` | Not through Home Manager's `programs.aerospace`, which would install it from nixpkgs and doesn't allow `start-at-login` without its own launchd agent. AeroSpace starts itself (`start-at-login = true` in the file). `exec-on-workspace-change` runs `sketchybar --trigger aerospace_workspace_change` so the bar shows the workspace |
| SketchyBar | The whole `sketchybar/` folder | `sketchybarrc` and the `items/` and `plugins/` scripts |
| Neovim (LazyVim) | The whole `nvim/` folder | lazy.nvim writes `lazy-lock.json` into the folder, so plugin versions are committed with the config |
| VS Code | `settings.json` and `keybindings.json` into `~/Library/Application Support/Code/User/` | Changing a setting in VS Code's UI keeps working. Keep Settings Sync off for settings and keybindings, so the repo is their only source. Telemetry off (`telemetry.telemetryLevel` = `off`) in the file |
| aerospace-swipe, borders (`bordersrc`), starship, lazygit, btop, fastfetch, nano (`.nanorc`) | Single files | `.nanorc` still points at brew's syntax files. `btop.conf` is the one shared with the homelab |
| opencode | `opencode.json`, `tui.json` and theme, as single files | opencode installs plugins (`node_modules`, `package.json`) into `~/.config/opencode`, so the folder isn't linked as a whole |
| Claude Code | `settings.json` (and `CLAUDE.md`, `commands/`, `agents/`, `skills/`, `keybindings.json` as they're added), as single files | Never the whole `~/.claude`: it holds transcripts and caches |
| nono | `profiles/` only, once it has a profile in it | |

### Kokoro

[Kokoro-FastAPI](https://github.com/remsky/Kokoro-FastAPI) run natively on the
GPU, replacing the CPU Docker container. Open WebUI keeps the same address
(`http://<macMiniIp>:<kokoroPort>/v1`), key and voices, so `services/open-webui.nix`
doesn't change.

**How it runs.** `hosts/macmini/kokoro.nix` declares a
`launchd.user.agents.kokoro` that runs a wrapper script with `RunAtLoad` and
`KeepAlive`. The script does what the repo's `start-gpu_mac.sh` does at the
pinned release:

1. Copies the pinned source (`fetchFromGitHub`, release tag, starting with
   v0.8.1) into a writable folder from `private.nix`, when the version changes.
   `uv` needs to write its virtualenv and model files next to the source.
2. Installs the dependencies with `uv` and downloads the model if it's missing.
3. Starts `uvicorn api.src.main:app` on `0.0.0.0:<kokoroPort>`.

| Setting | Value | Why |
| --- | --- | --- |
| GPU | The MPS variables `start-gpu_mac.sh` sets (device type MPS, PyTorch's MPS fallback for unsupported operations). Copy the exact names from the script at the pinned tag | Runs on the M4's GPU |
| `API_KEYS` | From sops (`kokoro-api-key` in `secrets/macmini.yaml`), the same value as `AUDIO_TTS_OPENAI_API_KEY` on the homelab | Requests without it get a 401. The wrapper reads the secret file, so the key never enters the Nix store |
| `DEFAULT_VOICE` | `bf_emma` | As now |
| `ENABLE_WEB_PLAYER` | `false` | It can't send the key |
| `HF_HUB_DISABLE_TELEMETRY` | `1` | No Hugging Face check-in |
| Logs | `~/Library/Logs/kokoro.log` | launchd has no journal |
| `uv`, `espeak-ng` | `homebrew.brews` | `espeak-ng` is the optional fallback for unknown words |

**Things to check:**

- **That `API_KEYS` works natively.** The Docker image honours it, and native
  mode runs the same app, but the docs don't say so directly. Test it before
  relying on it (see the test below).
- **Memory.** gpt-oss-20b already takes about 15.5 GB of the 24 GB once
  loaded, plus the embedding model. Watch memory pressure in Activity Monitor
  during a voice call. If it's too tight, a `useGpu` switch in the module
  puts Kokoro back on the CPU.
- **Runtime downloads.** Python packages and the model download on the first
  start, so it isn't fully reproducible. The pinned tag keeps it repeatable.
- **Login.** A user agent only runs while someone is logged in, as LM Studio
  already does.
- **The macOS firewall** may ask once whether Python can accept connections.

**Test, from the homelab:**

```sh
# Without the key: expect 401
curl -s -o /dev/null -w '%{http_code}\n' http://<macMiniIp>:<kokoroPort>/v1/audio/speech \
  -H 'Content-Type: application/json' -d '{"model":"kokoro","input":"test","voice":"bf_emma"}'

# With the key: expect 200 and an audio file
curl -s -o /tmp/kokoro-test.mp3 -w '%{http_code}\n' http://<macMiniIp>:<kokoroPort>/v1/audio/speech \
  -H 'Content-Type: application/json' -H "Authorization: Bearer $KOKORO_KEY" \
  -d '{"model":"kokoro","input":"test","voice":"bf_emma"}'
```

Then make a voice call in Open WebUI and compare how soon replies start
speaking with the Docker version.

## Rolling back

| Problem | Fix |
| --- | --- |
| A config in `dotfiles/` is wrong | `git restore` or `git revert` the file. It applies at once (on the homelab, at the next deploy) |
| A Nix change is wrong | `sudo nixos-rebuild switch --rollback` or `sudo darwin-rebuild switch --rollback`, or fix it in the repo and switch |
| The phase 0 restructure breaks the homelab | Revert its commits and deploy, or boot the previous generation from the boot menu |
| nix-darwin as a whole has to go | nix-darwin's uninstaller (see its README), then move the `.before-nix-darwin` files in `/etc` back. Re-link with MacNewStarter, one command at a time: `bash ~/Developer/MacNewStarter/run.sh setup-dotfiles`, then `setup-configs` and `setup-vscode-settings` |
| Kokoro doesn't work natively | Switch with `hosts/macmini/kokoro.nix` not imported, then `docker compose up -d` in `~/Developer/MacNewStarter/docker/kokoro` |
| Anything else on the Mac (lost files, Zap or Oh My Zsh customisations) | Restore from the local snapshot or Time Machine backup |

## To confirm during the work

Option names change between releases, so check these against the pinned
nix-darwin and Home Manager versions:

- [ ] nix-darwin's release branch name for 26.05, and its install command.
- [ ] `homebrew.brews` `start_service`, `homebrew.vscode`, and `trusted` taps.
- [ ] `config.lib.file.mkOutOfStoreSymlink` from a flake, with an absolute path
  string (not a path literal, which would copy the files into the store).
- [ ] How best to pass `dotfile` and `host` to Home Manager modules
  (`home-manager.extraSpecialArgs`, or `_module.args` from `home/common.nix`).
- [ ] Whether `programs.starship` and `programs.fzf` can skip installing from
  nixpkgs on the Mac (`package = null`), since brew installs them.
- [ ] sops-nix's nix-darwin module and where it puts decrypted secrets.
- [ ] The MPS variable names in Kokoro-FastAPI's `start-gpu_mac.sh` at the
  pinned tag, and that `API_KEYS` works outside Docker.
