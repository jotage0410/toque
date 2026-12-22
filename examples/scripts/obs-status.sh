# OBS on the bar: "LIVE 21:04" on red while it streams, "REC 21:04" while it records, "OBS" when it is only open.
# With OBS closed it prints nothing, so the button leaves the bar. It reads the start and stop lines of OBS's
# newest log; no plugin, no password.
#
#   { "type": "shellScriptTitledButton", "width": 130, "refreshInterval": 5,
#     "image": { "systemName": "dot.radiowaves.left.and.right" },
#     "source": { "filePath": "~/Library/Application Support/Toque/obs-status.sh" } }
pgrep -x OBS >/dev/null || exit 0
logs="${OBS_LOGS:-$HOME/Library/Application Support/obs-studio/logs}"
newest=$(ls -t "$logs" 2>/dev/null | head -1)
[ -n "$newest" ] || { echo OBS; exit 0; }
awk '/==== Streaming Start/ { live = substr($0, 1, 5) }  /==== Streaming Stop/ { live = "" }
     /==== Recording Start/ { rec = substr($0, 1, 5) }   /==== Recording Stop/ { rec = "" }
     END { if (live != "") printf "\033[37;41mLIVE %s\n", live
           else if (rec != "") print "REC " rec
           else print "OBS" }' "$logs/$newest"
