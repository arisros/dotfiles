export GOTOOLCHAIN=local
export NODE_OPTIONS="--max-old-space-size=8096"
export QMK_HOME="$HOME/qmk_firmware"
export FVM_HOME="$HOME/fvm"
export PHPVM_DIR="$HOME/.phpvm"
export CGO_CFLAGS_ALLOW="-I"
export PKG_CONFIG_PATH="${PKG_CONFIG_PATH:+$PKG_CONFIG_PATH:}/usr/local/lib/pkgconfig:/usr/local/share/pkgconfig"

# pinentry-curses needs the tty; $TTY avoids a subprocess and stays empty when detached.
export GPG_TTY=$TTY

export RAINFROG_CONFIG="$HOME/.config/rainfrog"
export RAINFROG_DATA="$HOME/.local/share/rainfrog"
export RAINFROG_FAVORITES="$RAINFROG_DATA/favorites"

for _d in "$HOME/Library/Android/sdk" "$HOME/Android/Sdk"; do
  [[ -d $_d ]] && { export ANDROID_HOME=$_d ANDROID_SDK_ROOT=$_d; break; }
done
unset _d
