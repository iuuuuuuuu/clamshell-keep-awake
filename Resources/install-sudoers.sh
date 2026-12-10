#!/bin/zsh
set -euo pipefail

# Called once from the app with the short account name as $1, through
# "do shell script ... with administrator privileges". It installs a narrow
# sudoers rule: only the two pmset disablesleep commands may run without an
# admin prompt for that account.

USER_NAME="${1:?missing account name}"
case "$USER_NAME" in
  (*[!A-Za-z0-9._-]*)
    /usr/bin/printf 'invalid account name\n' >&2
    exit 2
    ;;
esac

TMP="$(/usr/bin/mktemp /tmp/bumianhe-sudoers.XXXXXX)"
trap '/bin/rm -f "$TMP"' EXIT

/usr/bin/printf '%s ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 1, /usr/bin/pmset -a disablesleep 0\n' "$USER_NAME" > "$TMP"
/usr/sbin/visudo -cf "$TMP" >/dev/null
/usr/bin/install -m 0440 -o root -g wheel "$TMP" /etc/sudoers.d/bumianhe-pmset
