# Multi-host NixOS configuration

This flake manages the `cloudbox` host and the primary user's Home Manager
configuration. The host name and Linux user name are separate settings.

## Layout

- `hosts/default.nix`: host inventory.
- `hosts/<name>/`: host settings and an ignored machine-local hardware configuration.
- `nixos/`: reusable NixOS modules and the `my.*` interface.
- `home/desktops/`: compositor adapters and generated native configuration.
- `home/components/`: selectable desktop-shell implementations.
- `home/programs/` and `home/services/`: Home Manager configuration.
- `lib/mk-host.nix`: shared host constructor.
- `justfile`: global NixOS maintenance recipes.

## Checks and host selection

The installer and Just recipes use the current hostname by default. Set
`NIXOS_HOST` to select a different host, or pass `--host` to the installer.
Set `NIXOS_FLAKE` to use a checkout outside `$HOME/.nixos` with Just.

| Command | Scope | Hardware files required |
| --- | --- | --- |
| `j check` | Evaluate the selected host's system derivation | Selected host only |
| `j check-modules` | Test the shared modules with synthetic hosts in `tests/` | None |
| `j check-all` | Run `nix flake check` for all hosts and module tests | All hosts |

On a new checkout, run these from the repository root.

```bash
NIXOS_FLAKE="$PWD" just check-modules
NIXOS_FLAKE="$PWD" NIXOS_HOST=cloudbox just check
```

The first command checks minimal, Sway, Niri and remote desktop configurations
on x86_64 Linux. It also checks that invalid configurations fail the expected
assertions. The second command requires the machine's hardware file.

## First deployment

### Machine-local hardware configuration

Run `install.sh` on an already installed NixOS system. Before evaluating the
flake or replacing `/etc/nixos`, the installer copies the machine's existing
`/etc/nixos/hardware-configuration.nix` to
`hosts/<host>/hardware-configuration.nix`. If the original file is unavailable,
it uses `sudo nixos-generate-config --show-hardware-config` to generate one
from the currently running system. This includes the machine's filesystem
identifiers, mount layout, and initrd drivers.

The copied file is ignored by Git and included by the explicit `path:` flake
reference. It is required for evaluating the host; a fresh checkout needs the
installer or a manual copy before `nix flake check` can succeed.
Subsequent installer runs preserve the host's existing hardware file.
The updated `j pull` recipe and `install.sh --update` also back up the hardware
file before pulling and restore it if Git deletes it during the transition
from tracked configuration to an ignored local file.

For the first update using an older installer/justfile, or when running
`git pull` directly during that transition, make a backup outside the checkout
first. In Bash:

```bash
hardware_backup="$(mktemp)"
cp "$HOME/.nixos/hosts/cloudbox/hardware-configuration.nix" "$hardware_backup"
git -C "$HOME/.nixos" pull --ff-only
cp "$hardware_backup" "$HOME/.nixos/hosts/cloudbox/hardware-configuration.nix"
```

If Git reports local modifications or a merge conflict, keep the backup and
resolve the conflict before continuing. After the file is no longer tracked,
normal Git pulls leave it in place.

To replace it explicitly, use a verified hardware configuration from this
machine, for example a backup made before switching to the flake:

```bash
bash "$HOME/.nixos/install.sh" --host cloudbox \
  --hardware-config /path/to/hardware-configuration.nix --yes
```

The installer does not partition or format disks. For a reinstall, use the
hardware configuration generated for the new installation rather than copying
the previous machine's hardware file. Fixed disk labels are no longer required.

### Recovery from the installation ISO

For recovery from the NixOS installation ISO, mount the installed root and
its `/home`, `/nix`, and EFI filesystems under `/mnt`, then enter as root:

```bash
sudo nixos-enter --root /mnt
id -u  # Must print 0.
```

In the target root shell, edit the hardware configuration in the installed
checkout and run `nixos-rebuild boot --flake path:/etc/nixos#cloudbox`.
Use `boot` to rebuild the next boot configuration from the rescue environment.
Run it directly as root: `j boot` and `j switch` invoke `sudo`, whose runtime
setuid wrapper may be unavailable inside the rescue chroot. Do not change the
permissions of binaries in the Nix store to repair this.

### Automated installation from GitHub

Run the installer as the normal user who will own the configuration:

```bash
curl -fsSL https://raw.githubusercontent.com/Kycer/MyNixos/main/install.sh |
  bash -s -- \
    --repo https://github.com/Kycer/MyNixos.git \
    --host cloudbox \
    --git-name "Your Name" \
    --git-email "you@example.com" \
    --yes
```

This direct download method requires the GitHub repository to be public. The installer:

- clones the repository to `$HOME/.nixos`;
- temporarily provides Git through `nix shell nixpkgs#git` when Git is not installed;
- copies or generates the selected host's ignored machine-local hardware configuration;
- writes the selected host's primary user and Git identity to ignored
  `hosts/<host>/installer.nix`;
- evaluates the flake through a temporary `nix shell nixpkgs#just`;
- moves an existing `/etc/nixos` to a timestamped backup;
- creates `/etc/nixos -> $HOME/.nixos`;
- runs the global `switch` recipe.

If the repository is private, or you prefer the configured SSH remote, clone
it first and then run the local installer:

```bash
nix --extra-experimental-features 'nix-command flakes' \
  shell nixpkgs#git --command \
  git clone --recurse-submodules git@github.com:Kycer/MyNixos.git "$HOME/.nixos"
"$HOME/.nixos/install.sh" --host cloudbox --yes
```

For an interactive confirmation, omit `--yes`. To clone and evaluate without
changing `/etc/nixos` or the running system, add `--check-only`.

After the first switch, start a new login shell or run:

```bash
exec "$SHELL" -l
j switch
```

`j` already means `just --global-justfile`, so use `j switch`, not
`j -g switch`. Without the alias, use `just -g switch`.

### Manual installation

Copy this directory to `$HOME/.nixos`, then make sure it is owned by the
current user. Copy the installed machine's original hardware configuration
before replacing `/etc/nixos`:

```bash
cp /etc/nixos/hardware-configuration.nix \
  "$HOME/.nixos/hosts/cloudbox/hardware-configuration.nix"
```

If the original file is unavailable, generate it from the running NixOS system:

```bash
sudo nixos-generate-config --show-hardware-config \
  > "$HOME/.nixos/hosts/cloudbox/hardware-configuration.nix"
```

Create `hosts/cloudbox/installer.nix` with the local login name and Git
identity; the file is ignored by Git but included by the explicit `path:`
flake reference:

```nix
{
  my.user = {
    name = "your-user";
    git = {
      name = "Your Name";
      email = "you@example.com";
    };
  };
}
```

Build without changing the running system:

```bash
sudo nixos-rebuild build \
  --option experimental-features 'nix-command flakes' \
  --flake "path:$HOME/.nixos#cloudbox"
```

After the build succeeds, make `/etc/nixos` point to the user-owned
configuration before the first Home Manager activation. Choose an unused
backup path and run:

```bash
sudo mv /etc/nixos /etc/nixos.before-flake
sudo ln -s "$HOME/.nixos" /etc/nixos
readlink -f /etc/nixos
```

Activate the configuration; future rebuilds use the same command:

```bash
sudo nixos-rebuild switch \
  --option experimental-features 'nix-command flakes' \
  --flake path:/etc/nixos#cloudbox
```

## Common changes

Host-specific settings are grouped by responsibility under `hosts/cloudbox`:

- use `user.nix` for the Git identity, login shell, groups, and SSH keys;
- use `desktop.nix` to select the desktop and enable desktop programs;
- use `flatpak.nix` for host-specific Flatpak remotes and applications;
- use `networking.nix` for EasyTier and remote desktop settings;
- use `packages.nix` for host-specific system and Home Manager packages;
- keep boot settings and `system.stateVersion` in `default.nix`.

Shared modules declare their own `my.*` options. System services live in
`nixos/services/`, remote access policies in `nixos/remote-desktop/`, and
application switches in `nixos/programs/`. `home/default.nix` imports the
Home Manager modules that configure the selected programs. The
Linux login name is set once as `my.user.name` and is passed to Home Manager
automatically. Automated deployments override the placeholder through the
ignored `hosts/<host>/installer.nix`, so installing a machine no longer
modifies tracked host configuration. Git author name and email are independent.
The installer uses the global Git configuration as a fallback on first run.
Subsequent runs preserve the local module, including EasyTier settings.
Explicit `--user`, `--git-name` and `--git-email` arguments update only the
requested fields in the generated identity block. If you change its structure,
edit those fields manually.

The default `pkgs` package set tracks `nixos-unstable`. A stable 26.11 package
set is available as `stablePkgs`, for example:

```nix
{ stablePkgs, ... }:

{
  my.programs.neovim.package = stablePkgs.neovim;
}
```

### Zen Browser on Cloudbox

Cloudbox enables native Zen with `my.programs.zen-browser.enable`. It uses a
separate profile from Flatpak. Home Manager installs Vimium C, KISS Translator,
Dark Reader and AdGuard via browser policy and leaves their settings alone.
Each activation uses `xdg-mime` to set Zen as the default for HTTP, HTTPS,
HTML and XHTML. Other file associations stay in the user's writable
`~/.config/mimeapps.list`.

Home Manager creates Daily, Dev and Lab before the first launch of the native
default profile. If Zen was running during activation, quit it completely
and rerun activation before opening it again.

```sh
sudo systemctl restart "home-manager-$(whoami).service"
```

Close Zen before switching configurations that change Spaces. Home Manager
preserves other spaces, including any initial space created by Zen.
Removing Zen from the Flatpak list leaves existing installations and data
intact. After verifying the native browser, you can remove the old system
installation with `flatpak uninstall --system app.zen_browser.zen`.

### Host defaults and sudo

The default host has no desktop, automatic login, remote desktop or
passwordless sudo. Cloudbox explicitly enables `my.sudo.passwordless` for
all wheel commands. For hosts that only need passwordless suspend, reboot
and poweroff, enable `my.sudo.passwordlessPowerCommands` alone.

Hosts can opt into NetworkManager, build tools, audio and fonts through
`my.features.networkManager.enable`, `my.features.developmentTools.enable`,
`my.features.audio.enable` and `my.features.fonts.enable`. When a JACK
application needs PipeWire, launch it with `pw-jack`.

Enable tmux, lazygit, Yazi, Nautilus and Mark Shot individually under
`my.programs`. Tmux uses the selected login shell. The lazygit popup needs
both tmux and lazygit. The Neovim aliases follow `my.programs.neovim.enable`.
GTK and Qt themes and XDG desktop directories require a desktop session.

## Desktop adapters

Desktop names and imports are discovered automatically. Adding a compositor
does not require editing the option enum, the desktop import lists, shell
components, or user services. Add only the matching adapters:

- `nixos/desktops/<name>.nix` enables the system compositor and
  publishes its session target and capabilities;
- `home/desktops/<name>/default.nix` enables the Home Manager integration and
  renders shared startup commands and key bindings into native syntax.

Components such as Noctalia and Rofi publish desktop-neutral commands through
`my.desktop.session`. Foot, Polkit, Waybar, and WayVNC consume the published
session interface. Application modules contribute shortcuts through
`commandBindings` and audio controls use `lockedCommandBindings`.
Sway and Niri provide a login command for `my.desktop.autoLogin`.
Enabling remote access alone leaves automatic login off.

## Application configuration

Niri, Sway, Foot, and Noctalia are managed as Nix data:

- `home/desktops/niri/*.nix` contributes ordered KDL fragments;
- `home/desktops/sway/default.nix` uses Home Manager's Sway options;
- `home/programs/foot/default.nix` uses `programs.foot.settings`;
- `home/components/noctalia/config.toml` provides the Noctalia v5 defaults;
  Home Manager renders and validates them as
  `~/.config/noctalia/config.toml`. Noctalia itself comes directly from the
  default `nixpkgs-unstable` package set, without a separate flake input.

These files require `just switch` after editing. Foot runs as a user systemd
service, and both compositors launch terminals with `footclient`.

Neovim configuration is the `Kycer/nvim` Git submodule at
`home/programs/nvim/config`. Home Manager links that complete worktree to
`~/.config/nvim` through `/etc/nixos`, so Lua changes take effect immediately
without rebuilding. Pull upstream changes and record the new pinned commit in
this repository with:

```bash
j nvim-pull
git -C "$HOME/.nixos" add home/programs/nvim/config
git -C "$HOME/.nixos" commit -m 'chore(nvim): update config'
```

Files edited through `~/.config/nvim` belong to the standalone nvim repository.
Run `j nvim-pull` once after a fresh clone so the submodule is on `main` rather
than a detached HEAD. Commit and push changes there first, then commit its new
pointer in MyNixos:

```bash
git -C "$HOME/.nixos/home/programs/nvim/config" add .
git -C "$HOME/.nixos/home/programs/nvim/config" commit -m 'describe the nvim change'
git -C "$HOME/.nixos/home/programs/nvim/config" push

git -C "$HOME/.nixos" add home/programs/nvim/config
git -C "$HOME/.nixos" commit -m 'chore(nvim): update config'
```

After an older clone, initialize missing submodules once with
`git submodule update --init --recursive`. The installer and `j pull` do this
automatically.

To select the modular Niri configuration with Noctalia on a local graphical
machine, use:

```nix
my.desktop = {
  wm = "niri";
  shellStyle = "noctalia";
};
my.remoteDesktop.wayvnc.enable = false;
my.desktop.headless = false;
```

When moving from a headless Sway host to Niri, disable WayVNC and
`my.desktop.headless`. Configure monitors and wallpaper in the host module.
Omit these options to let the desktop choose its defaults.

```nix
my.desktop.niri.outputs = ''
  output "eDP-1" {
      mode "2560x1600@60"
      scale 1.25
  }
  output "DP-1" {
      mode "1920x1080@60"
      scale 1.0
      position x=0 y=0
  }
'';
my.theme.wallpaper = "/home/alice/Pictures/wallpaper/74335123_p0.jpg";
my.theme.noctaliaSettings.location.address = "ChangSha";
```

Use `my.theme.noctaliaSettings` to override monitor-specific wallpaper or
lock screen widgets. Niri inherits the system locale and configured cursor
size. The input method and editor settings follow their program switches.

Flatpak itself is managed by `nixos/services/flatpak.nix`, while each host owns
its remote and application lists through `my.flatpak`. Applications are
installed system-wide only on hosts that enable this option; manually installed
Flatpak applications are left untouched.

The default login shell is Zsh, and the host can select Fish instead. Both
shells share the basic aliases, FZF integration and Zoxide. Zsh additionally
includes Oh My Zsh, autosuggestions, syntax highlighting, shared history and
substring history search. Use `z <part-of-directory-name>` to jump between
directories.

## Project development environments

Language toolchains are provided by project-local Flakes instead of the host
configuration. From a new or existing project directory that does not already
contain a Flake, pass one or more languages to the shared generator:

```bash
j dev-init rust
j dev-init rust node
j dev-init python node
```

The command creates `flake.nix`, `flake.lock`, and `.envrc` in the current
directory. Language package groups and shell attributes are maintained in
`lib/dev-language-tools.nix`; the generator merges the selected entries into a
single development shell. Commit all three generated files with the project,
then approve the directory once:

```bash
git add flake.nix flake.lock .envrc
direnv allow
```

Home Manager enables Direnv with the nix-direnv integration, so the pinned
environment is loaded and unloaded automatically as the shell enters and leaves
the project directory. `nix develop` remains available when explicit entry is
useful.

The nix-direnv cache directory `.direnv/` is ignored globally by the managed
Git configuration.

The generated Flake supports `x86_64-linux` and `aarch64-linux`. Available
language names are `rust`, `go`, `node`, and `python`. Add project-specific
native libraries and tools to the generated `packages` list rather than to the
host configuration.

## Global Just recipes

The repository `justfile` is linked to `~/.config/just/justfile`. From the
flake directory use `just <recipe>`. From any directory use `just -g <recipe>`
or the Zsh alias `j <recipe>`.

Build and validation recipes never change the checkout or require a network
pull. Run `just -g pull` explicitly when the repository should be synchronized.

```bash
just -g check
just -g build
just -g switch
just -g nvim-pull
just -g nvim-status
just -g generations
just -g clean-shell
just -g gc 30d
just -g clean-results .
```

An exited `nix-shell -p ...` does not normally leave project files. Its
unreferenced store paths are removed by `clean-shell` or `gc`.

## Installing software

Choose where a package belongs before adding it:

### Temporary commands

Use `nix shell` when a command is only needed for the current shell:

```bash
nix shell nixpkgs#jq nixpkgs#lazygit
```

Run a single application without entering a shell:

```bash
nix run nixpkgs#cowsay
```

These commands do not modify the NixOS configuration.

### Packages for the cloudbox user

Add user applications to `my.packages.home` in
`hosts/cloudbox/packages.nix`:

```nix
packages = {
  system = [ ];
  home = with pkgs; [
    jq
    lazygit
    tree
  ];
};
```

### System-wide packages

Commands needed by root, system services, or every user belong in
`my.packages.system`:

```nix
packages = {
  system = with pkgs; [
    ethtool
    smartmontools
  ];
  home = [ ];
};
```

Packages shared by every host at the user level can instead be added to the
common list in `home/packages.nix`.

### Packages from stable nixpkgs

Add `stablePkgs` to the host module arguments and select packages explicitly:

```nix
{ pkgs, stablePkgs, ... }:

{
  my.packages.home =
    (with pkgs; [
      jq
    ])
    ++ [
      stablePkgs.lazygit
    ];
}
```

After changing a Nix file, evaluate it first and then switch:

```bash
just -g check
just -g switch
```

## Cloudflare Tunnel

`cloudbox` provides a dashboard-managed tunnel as the system service
`cloudflared.service`, which does not start automatically at boot. Start it
manually when needed. Set `my.features.cloudflared.enable = true;` to
use it on another host. The module in `nixos/services/cloudflared.nix`
accepts `autoStart` and `tokenFile`. Systemd loads the tunnel token from
`/etc/cloudflared/token` at service startup using `LoadCredential`; the Nix
configuration contains only the file path, not the token. The token is not
copied into the Nix store or passed in process arguments.

Before the first start, create the token file on the target NixOS machine:

```bash
sudo install -d -o root -g root -m 0700 /etc/cloudflared
sudoedit /etc/cloudflared/token
sudo chown root:root /etc/cloudflared/token
sudo chmod 0600 /etc/cloudflared/token
```

Paste only the Tunnel Token from the Cloudflare dashboard into that file,
without quotes or an environment-variable assignment. Configure hostnames and
origin services in the Cloudflare dashboard, then run `j switch` to install
the service. Start it manually and inspect:

```bash
sudo systemctl start cloudflared.service
systemctl status cloudflared.service
sudo journalctl -u cloudflared.service -n 50 --no-pager
```

Stop it with `sudo systemctl stop cloudflared.service` when no longer needed.

To rotate the token, edit the same file and run
`sudo systemctl restart cloudflared.service`. Keep this file outside the
repository; each target machine needs its own local copy. A missing token file
causes service startup to fail.

## EasyTier

Before switching a remote machine, verify that you have a working SSH or
console connection independent of the old tunnel. This switch removes the
previous tunnel and its UDP 51820 firewall rule. Keep a session open while
testing with `j test`. Use `j switch` after verifying connectivity.

On `cloudbox`, an empty network configuration installs `easytier-cli` and
leaves the daemon off. WayVNC listens on `127.0.0.1:5994` with no open VNC
firewall port. To join a network, add this block alongside `my.user` in
`hosts/cloudbox/installer.nix` and replace the example values.

```nix
my.features.easytier = {
  ipv4 = "10.10.0.2/24";
  network_name = "my-network";
  network_secret_file = "/etc/easytier/secret";
  peers = [
    "udp://example.com:11010"
    "tcp://example.com:11010"
  ];
};
```

Choose a unique IPv4 address with its prefix length. Supply at least one peer
URI and exactly one secret source. A partial configuration fails evaluation
and lists the missing fields. Set `my.features.easytier.enable = false;` to
disable the feature while keeping the settings.

### Network secret

Create a root-owned systemd environment file outside the checkout before
starting the service.

```bash
sudo install -d -m 0700 /etc/easytier
sudo touch /etc/easytier/secret
sudo chown root:root /etc/easytier/secret
sudo chmod 0600 /etc/easytier/secret
sudoedit /etc/easytier/secret
```

Put one line in the file, replacing the example with the shared secret.

```ini
ET_NETWORK_SECRET='replace-with-your-network-secret'
```

Systemd reads this file at startup. A missing file or empty variable prevents
the service from starting. Run `j et-restart` after rotating the secret.
For inline configuration, replace `network_secret_file` with
`network_secret = "example";`. **Inline secrets enter the world-readable Nix
store** because the `path:` flake includes ignored files.

The management API listens on `127.0.0.1:15888`. Local users with access to
this API can read the running configuration, including the network secret.
Keep `easytier-cli node config` output private.

### Connectivity and diagnostics

The defaults enable KCP proxying for outgoing TCP connections, accept KCP
input, prefer low-latency routes and use UDP as the default protocol. Peer
URIs select their own transport. Enable KCP proxying on the client initiating
a remote desktop connection as well. To override individual defaults, add
settings inside the same `my.features.easytier` block.

```nix
flags.enable_kcp_proxy = false;
flags.use_smoltcp = true;
flags.latency_first = true;
flags.default_protocol = "udp";
```

TCP and UDP listeners use `listenPort = 11010;`. Set `openFirewall = true;`
only on machines that should accept incoming connections on that port.
For access to the previous `10.20.0.0/24` subnet, configure its gateway peer
to advertise it using [EasyTier subnet proxying](https://easytier.cn/guide/network/point-to-networking.html).
Verify the route with `j et-route` and `ip route get 10.20.0.1`.

```bash
j check
j test
j et-status
j et-node
j et-peer
j et-route
j et-proxy
j et-log
```

## Remote desktop network policy

Both services accept a `network` setting. The default `loopback` limits
access to the local machine. Use `easytier` to expose the configured TCP
port on the mesh interface. The read-only options `my.features.easytier.active`
and `address` describe the configured network at evaluation time. They do
not report live connectivity.

```nix
my.remoteDesktop = {
  lamco-rdp-server = {
    enable = true;
    network = "easytier";
    port = 13998;
  };
  wayvnc = {
    enable = true;
    network = "easytier";
    port = 5994;
  };
};
```

For explicit addresses or firewall rules, set `network = "custom";` and
configure `address`, `openFirewall` and `firewallInterface`. A null interface
opens the port on all interfaces when the firewall rule is enabled.
WayVNC requires a trusted interface for unauthenticated remote access.
Overlapping listeners and port conflicts with EasyTier fail evaluation.

## Lamco RDP on cloudbox

When the EasyTier instance is configured, Lamco starts with the graphical
session. Connect to the host's EasyTier IPv4 address on TCP port 13998 and
sign in with the desktop user's system password. Lamco listens on `[::]:13998`.
The firewall allows this port only on the EasyTier interface. Without EasyTier,
automatic startup is disabled and the service uses loopback.

Enable Lamco on a host with `my.remoteDesktop.lamco-rdp-server.enable = true;`.
It defaults to loopback on port 3389 with the firewall closed. For a headless
Sway session, set `my.desktop.headless = true;`. To start it automatically,
also set `my.desktop.autoLogin = true;`. WayVNC can be enabled independently.
See `hosts/cloudbox/networking.nix` for the EasyTier configuration.

Override individual settings with options such as
`my.remoteDesktop.lamco-rdp-server.settings.video.target_fps`.
The shared defaults live in `nixos/remote-desktop/lamco-rdp-server.nix`. Nix installs
`/etc/lamco-rdp-server/config.toml` and passes the same file to the systemd
user service and D-Bus. Desktop capture begins after sign-in. Lamco
requests idle release for supported session types. It uses AVC420 at 3000 kbps, adaptive
15–30 FPS and the US keyboard layout. Both audio directions are disabled.
Cloudbox uses wlroots input and excludes the pointer from the video with
`video.cursor_mode = "hidden"`. With `cursor.mode = "metadata"` and automatic
switching disabled, the client must supply its own pointer because PortalGeneric
provides no cursor metadata. Lamco 1.4.6 warns about this combination. If the
pointer disappears, use `video.cursor_mode = "embedded"` and `cursor.mode = "painted"`.

Lamco 1.4.6 keeps the PortalGeneric virtual keyboard across connections.
Cloudbox enables `my.remoteDesktop.lamco-rdp-server.restartAfterDisconnect`
to work around lost keyboard input on reconnect. The helper checks the RDP
port once per second. When the last established TCP connection closes, it
waits two seconds and checks again before requesting a Lamco restart.
Any observed TCP connection counts, even before login. Reconnecting during
the wait cancels the restart. Sway stays running.
Check `journalctl --user -u lamco-reconnect.service -b` for restart decisions.
Set the option to `false` to disable it.

Cloudbox also enables `my.remoteDesktop.lamco-rdp-server.rememberResolution`.
With `restartAfterDisconnect` enabled, the helper saves the pixel size of
each active output when it first detects a disconnect. Before Lamco starts,
it restores the saved sizes for matching active outputs. It leaves scale
and position alone. A new RDP client can still request another size.
Sway and Niri keep separate files under
`${XDG_STATE_HOME:-$HOME/.local/state}/lamco-rdp-server/`. A desktop without
an output adapter skips this step. A failed restore does not block startup.

After switching an existing Sway session with EasyTier enabled, run the
following as the desktop user to apply the settings immediately.

```bash
systemctl --user daemon-reload
systemctl --user restart lamco-rdp-server.service
ss -ltn 'sport = :13998'
```

## Headless Sway and WayVNC

`cloudbox` starts a headless Sway session through greetd. The configured
`my.desktop.resolution` and `my.desktop.scale` control the `HEADLESS-1` output. Home
Manager starts WayVNC on the session target published by the active desktop
adapter and restarts it after a failure. Currently only the Sway adapter
publishes the WayVNC capability.

When EasyTier is configured, WayVNC waits for the chosen IPv4 address and
binds to it without the CIDR suffix. The firewall allows TCP 5994 only on
the virtual interface (`easytier0` by default). WayVNC has no authentication
of its own. Only join a network whose members you trust with desktop access.

Without EasyTier, use an SSH tunnel and connect the VNC viewer to
`127.0.0.1:5900` on the client.

```bash
ssh -L 5900:127.0.0.1:5994 "$USER"@cloudbox
```
