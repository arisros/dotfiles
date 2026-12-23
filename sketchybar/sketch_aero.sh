#!/usr/bin/env bash
# Events come in bursts: one sync runs, one waits and will draw the newest state, the rest exit.
if [[ -z "${SYNC_LOCKED:-}" ]]; then
    # shellcheck disable=SC2016
    SYNC_LOCKED=1 exec /usr/bin/perl -MFcntl=:flock -e '
        my ($lock, @cmd) = @ARGV;
        open(my $waiting, ">", "$lock.waiting") or die $!;
        flock($waiting, LOCK_EX | LOCK_NB) or exit 0;
        open(my $running, ">", "$lock.running") or die $!;
        flock($running, LOCK_EX);
        close($waiting);
        exit(system(@cmd) >> 8);
    ' "${TMPDIR:-/tmp}/sketchybar-sync" "$0"
fi

source "$CONFIG_DIR/helper_sketchybar.sh"
sync_bar
