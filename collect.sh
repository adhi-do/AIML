#!/bin/sh
# BootLens collector. Read-only, except for "install"/"uninstall".
#   sudo sh collect.sh [seconds] [interval]   sample now (default 60s, every 2s)
#   sudo sh collect.sh install                sample automatically on next boot
#   sudo sh collect.sh uninstall
export LC_ALL=C SYSTEMD_COLORS=0
UNIT=/etc/systemd/system/bootlens.service
BIN=/usr/local/sbin/bootlens-collect

case "$1" in
install)
  cp "$0" "$BIN" && chmod 755 "$BIN" || exit 1
  cat > "$UNIT" <<EOF
[Unit]
Description=BootLens boot sampler
DefaultDependencies=no
After=local-fs.target
[Service]
Type=simple
ExecStart=/bin/sh $BIN 90 1
[Install]
WantedBy=sysinit.target
EOF
  systemctl daemon-reload && systemctl enable bootlens.service
  echo "Reboot, wait 2 minutes, then copy /var/log/bootlens.tsv"; exit ;;
uninstall)
  systemctl disable bootlens.service; rm -f "$UNIT" "$BIN"; systemctl daemon-reload; exit ;;
esac

DUR=${1:-60}; INT=${2:-2}
OUT=bootlens.tsv
[ "$0" = "$BIN" ] && OUT=/var/log/bootlens.tsv
TAB=$(printf '\t')
now() { read -r up _ < /proc/uptime; echo "$up"; }

{
  awk '/^MemTotal:/{print "M\t"$2}' /proc/meminfo
  end=$(( $(now | cut -d. -f1) + DUR ))
  while [ "$(now | cut -d. -f1)" -lt "$end" ]; do
    t=$(now)
    awk -v t="$t" '/^MemAvailable:/{print "A\t"t"\t"$2}' /proc/meminfo
    for d in /proc/[0-9]*; do
      pid=${d#/proc/}; [ "$pid" = "$$" ] && continue
      mem=; name=
      # PSS shares library memory fairly (needs root); RSS is the fallback
      { while read -r k v _; do [ "$k" = Pss: ] && mem=$v; done < "$d/smaps_rollup"; } 2>/dev/null
      [ -n "$mem" ] || { while read -r k v _; do [ "$k" = VmRSS: ] && mem=$v; done < "$d/status"; } 2>/dev/null
      [ -n "$mem" ] || continue   # kernel threads have no user memory
      { read -r name < "$d/comm"; } 2>/dev/null
      printf 'P\t%s\t%s\t%s\t%s\n' "$t" "$pid" "$mem" "$name"
    done
    sleep "$INT"
  done

  systemctl show -p UserspaceTimestampMonotonic -p FinishTimestampMonotonic |
    awk -F= '{v[$1]=$2} END{print "U\t"v["UserspaceTimestampMonotonic"]"\t"v["FinishTimestampMonotonic"]}'
  systemctl show -p Id -p InactiveExitTimestampMonotonic -p ActiveEnterTimestampMonotonic \
    -p ExecMainExitTimestampMonotonic '*.service' '*.mount' '*.socket' '*.swap' '*.target' |
    awk -v RS= -F'\n' '{split("",v); for(i=1;i<=NF;i++){p=index($i,"="); v[substr($i,1,p-1)]=substr($i,p+1)}
      a=v["InactiveExitTimestampMonotonic"]+0; b=v["ActiveEnterTimestampMonotonic"]+0
      if(b<a) b=v["ExecMainExitTimestampMonotonic"]+0
      if(a>0 && b>=a) printf "S\t%s\t%.0f\t%.0f\n", v["Id"], a, b}'
  systemd-analyze critical-chain --no-pager 2>/dev/null | sed "s/^/C$TAB/"
} > "$OUT"
echo "Saved $OUT"
