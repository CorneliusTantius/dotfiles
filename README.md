# dotfiles

Personal dotfiles: `.bashrc`, `.bash_profile` and configs under `.config/`.

## Install

Quick install:

```sh
curl -fsSL https://raw.githubusercontent.com/CorneliusTantius/dotfiles/main/install.sh | sh
```

Or from a clone:

```sh
git clone https://github.com/CorneliusTantius/dotfiles.git
cd dotfiles
sh install.sh
```

The same script is the installer on a blank Arch/CachyOS tty and the updater on machines that already have it. It is safe to re-run. It:

1. installs git if missing (when run through `curl`);
2. installs missing packages: mango (`mangowm`), waybar, mako, fuzzel, foot, udiskie, nautilus, swaybg, grim, slurp, wl-clipboard, wlr-randr, brightnessctl, pipewire, bluez, NetworkManager, polkit, JetBrains Mono, plus bluetui/wiremix, yay (AUR helper) and wlctl (Wi-Fi menu, from the AUR) on Arch. It uses pacman, apt or dnf, whichever exists (mango is only packaged for Arch);
3. enables `bluetooth` and `NetworkManager` (it warns if `iwd` is still enabled, since the two conflict) and adds you to the `video` group;
4. copies `.bashrc`, `.bash_profile` and everything in `.config/` into your home directory (copied, not symlinked). Lines other tools added to your `~/.bashrc` (nvm, conda...) are first moved to `~/.bashrc.local`, which `.bashrc` sources; put your own machine-specific lines there too;
5. sets GTK 2/3/4 apps to dark mode (`.gtkrc-2.0`, `gtk-3.0`, `gtk-4.0`, and the gsettings `color-scheme` for libadwaita apps);
6. reloads mango, mako and waybar if a session is running.

Logging in on any tty starts mango (see `.bash_profile`). Set `NO_DEPS=1` to skip steps 1-3.

## Moving from iwd/impala to NetworkManager/wlctl

Older versions of these dotfiles used iwd and impala for Wi-Fi. To switch a machine set up that way, run as your normal user:

```sh
sh migrate-impala-to-wlctl.sh
```

It installs NetworkManager and wlctl, copies the Wi-Fi networks saved in iwd into NetworkManager (WPA2 and open ones; reconnect WPA3-only and enterprise networks by hand), disables iwd, and once NetworkManager is online removes iwd, impala and their files. It then installs the new waybar config.

## Backup

Before overwriting anything, the script backs up existing files to `~/.dotfiles-backup`. Only the latest backup is kept: each run replaces the previous one. Running the script again therefore backs up the dotfiles that were installed last time, so keep your own copies of anything you want to preserve.

## Restore

To put back the files from the last backup:

```sh
sh restore.sh
```

This copies `~/.dotfiles-backup` over your home directory. Files that had no backup are left as they are.

## Clean up the backup

To delete `~/.dotfiles-backup` once you no longer need it:

```sh
sh cleanup-backup.sh
```

## Server setup

`server-setup.sh` turns a blank CachyOS install with no desktop into a headless server. Run it as your normal user:

```sh
curl -fsSL https://raw.githubusercontent.com/CorneliusTantius/dotfiles/main/server-setup.sh -o server-setup.sh && bash server-setup.sh
```

It asks for sudo once, shows the machine's status (kernel, last update, Wi-Fi, Tailscale, GitHub, lid close) and a menu: Tailscale (with Tailscale SSH), GitHub CLI login (device code or token), development tools (rust, nvm + node, python, curl, base-devel), a system update, ignoring the laptop lid, and removing desktop leftovers. The cleanup only removes the package groups and steps you pick, and pacman asks before removing anything.
