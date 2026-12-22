# Whether the internet is good, not how much is going through it (that is the "network" item): the time a small
# packet takes, in yellow from 100 ms on, and "offline" in red when nothing comes back.
#
#   { "type": "shellScriptTitledButton", "width": 100, "refreshInterval": 10,
#     "image": { "systemName": "wifi" },
#     "source": { "filePath": "~/Library/Application Support/Toque/internet.sh" } }
ms=$(ping -c 3 -i 0.3 -t 3 "${HOST_TO_PING:-1.1.1.1}" 2>/dev/null | awk -F/ '/^round-trip/ { printf "%d", $5 }')
if [ -z "$ms" ]; then
  printf '\033[37;41moffline\n'
elif [ "$ms" -ge 100 ]; then
  printf '\033[30;43m%s ms\n' "$ms"
else
  echo "$ms ms"
fi
