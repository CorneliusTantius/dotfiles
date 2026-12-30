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
2. installs missing packages: mango (`mangowm`), waybar, mako, fuzzel, kitty, fastfetch, btop, lazygit, bat, nano, fzf, eza (`ls` with icons), udiskie, nautilus, swaybg, grim, slurp, wf-recorder, wl-clipboard, wlr-randr, xdg-desktop-portal-wlr (screen sharing), polkit-gnome (Arch only), brightnessctl, pipewire, bluez, NetworkManager, polkit, power-profiles-daemon (Arch only), fuse2 (older AppImages need it), JetBrains Mono, a Nerd Font for the icons in the bar (Arch only), the Vimix cursor and Tela Circle Grey icons (Arch only), plus bluetui/wiremix, yay (AUR helper) and wlctl (Wi-Fi menu, from the AUR) on Arch. It uses pacman, apt or dnf, whichever exists (mango is only packaged for Arch). On Arch/CachyOS it also **removes** micro, shelly, alacritty and meld if they are there;
3. enables `bluetooth` and `NetworkManager` (it warns if `iwd` is still enabled, since the two conflict) and adds you to the `video` group;
4. copies `.bashrc`, `.bash_profile` and everything in `.config/` and `.local/` into your home directory (copied, not symlinked). Lines other tools added to your `~/.bashrc` (nvm, conda...) are first moved to `~/.bashrc.local`, which `.bashrc` sources; put your own machine-specific lines there too;
5. sets GTK 2/3/4 apps to dark mode (`.gtkrc-2.0`, `gtk-3.0`, `gtk-4.0`, and the gsettings `color-scheme` for libadwaita apps);
6. themes every Firefox profile it finds (`firefox/quiet.css`), keeping your own `userChrome.css`, `userContent.css` and `user.js` lines; restart Firefox to see it. It also switches Zed to `zed/themes/quiet.json`, changing only the theme in your Zed settings, and links the git colours (`.config/git/quiet.conf`) from your `~/.gitconfig`. Folders open in Nautilus, and pictures, PDFs and videos in your default browser, unless you already chose another app;
7. on a ThinkPad L14 Gen 5, turns on a warmer tuning for the built-in speakers (`.config/pipewire/filter-chain.conf.d/speakers.conf`; off with `systemctl --user disable --now filter-chain`);
8. creates `~/Applications` and watches it (`.local/bin/appimage-register`): an AppImage dropped there gets a launcher entry in fuzzel, and deleting it removes the entry. Apps that add their own entry keep only that one. The script runs each AppImage briefly to read its name and icon, so only put ones you trust there;
9. reloads mango, mako, waybar and the wallpaper if a session is running.

Logging in on any tty starts mango (see `.bash_profile`). Set `NO_DEPS=1` to skip steps 1-3.

## Boot menu

If the computer starts with Limine, `sh limine-theme-install.sh` gives its menu the same look. Only colours and picture change, not the boot entries. `sh limine-theme-install.sh undo` puts the old look back.

## Login screen

`sh login-theme-install.sh` gives the text login on the first console a centred, quiet look; `Ctrl+Alt+F2` keeps the normal one. The password is still checked by the normal `login`. `sh login-theme-install.sh undo` takes it off again.

## Backup

Before overwriting anything, the script backs up existing files to `~/.dotfiles-backup`. Only the latest backup is kept: each run replaces the previous one. Running the script again therefore backs up the dotfiles that were installed last time, so keep your own copies of anything you want to preserve.

## Restore

To undo the last install:

```sh
sh restore.sh
```

This copies `~/.dotfiles-backup` over your home directory and removes the files that install added (listed in `~/.dotfiles-backup.new`), including the Firefox theme and the git colours. Edits you made to those files since then are lost. Packages, services, and the themes set in Ardia and gsettings stay as they are.

## Clean up the backup

To delete `~/.dotfiles-backup` and `~/.dotfiles-backup.new` once you no longer need it:

```sh
sh cleanup-backup.sh
```
