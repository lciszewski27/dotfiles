if [ -z "${WAYLAND_DISPLAY:-}" ] && [ "$(tty 2>/dev/null)" = "/dev/tty1" ]; then
  export PATH="$HOME/bin:$HOME/.local/bin:/usr/local/bin:$HOME/.bun/bin:$PATH"

  if [ -r /etc/locale.conf ]; then
    set -a
    . /etc/locale.conf
    set +a
  fi

  : "${XDG_RUNTIME_DIR:=/run/user/$(id -u)}"
  export XDG_RUNTIME_DIR
  if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
  fi

  export XDG_SESSION_TYPE=wayland
  export XDG_CURRENT_DESKTOP=Hyprland
  export XDG_SESSION_DESKTOP=Hyprland
  export DESKTOP_SESSION=Hyprland
  : "${XDG_VTNR:=1}"
  export XDG_VTNR

  export SSH_AUTH_SOCK="$(gpgconf --list-dirs agent-ssh-socket)"

  MARKER=/run/hyprland-autologin/tried
  if [ ! -e "$MARKER" ]; then
    touch "$MARKER" 2>/dev/null || true
    exec /usr/bin/start-hyprland
  fi
fi
