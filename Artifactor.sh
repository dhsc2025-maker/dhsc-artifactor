#!/bin/zsh
# Artifactor.sh v1.5.3 - CEH v13/CHFI v11 for Kali/Remote PCs
# GitHub: git@github.com:dhsc2025-maker/dhsc-artifactor.git
# What: Scans, pcaps for IoT/OT, syncs to S3/OneDrive/$GLOBAL_SHARE, runs locally or remote.
# Changes: Kali-compatible (no termux-toast), tshark/tcpdump, SSH support.
# Accessibility: WCAG dashboard (1.5rem, ARIA), big echo outputs.

cd ~  # Home directory

# Breakpoint 0: Environment Setup
echo "=== Breakpoint 0: Checking environment... ==="
sudo apt update && sudo apt install -y nmap tshark rclone
if ! command -v tshark >/dev/null; then
  echo "tshark failed, using tcpdump..."
  sudo apt install -y tcpdump
  TSHARK_CMD="tcpdump"
else
  TSHARK_CMD="tshark"
fi
read -p "Press Enter to continue..."

# Breakpoint 1: Remote or Local Run
echo "=== Breakpoint 1: Choose run mode... ==="
read -p "Run locally (l) or SSH to PC (IP, e.g., 192.168.1.231): " RUN_MODE
if [[ "$RUN_MODE" != "l" ]]; then
  ssh def@"$RUN_MODE" "cd ~/dhsc-artifactor && ./Artifactor.sh"
  echo "Running on $RUN_MODE"
  exit 0
fi

# Breakpoint 2: Dependencies
echo "=== Breakpoint 2: Checking dependencies... ==="
command -v nmap >/dev/null || { echo "Nmap missing"; exit 1; }
command -v rclone >/dev/null || { echo "Rclone missing"; exit 1; }
read -p "Press Enter..."

# Variables
LOG_DIR="${LOG_DIR:-/home/def/logs}"
DASHBOARD="$LOG_DIR/CEHv13_dashboard.html"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
S3_BUCKET="dhsc-client-reports-20251023"
mkdir -p "$LOG_DIR"

# Breakpoint 3: Input
echo "=== Breakpoint 3: Input target... ==="
read -p "Enter target (e.g., scanme.nmap.org): " TARGET
[ -z "$TARGET" ] && { echo "No target"; exit 1; }
read -p "Enter client email for S3 (optional): " CLIENT_EMAIL
S3_PREFIX="${CLIENT_EMAIL:+${CLIENT_EMAIL}/}"
echo "Target: $TARGET"

# Breakpoint 4: Scans
echo "=== Breakpoint 4: Running scans... ==="
mkdir -p "$LOG_DIR/$TIMESTAMP"

whoami > "$LOG_DIR/$TIMESTAMP/whoami.txt" 2>/dev/null
ps aux > "$LOG_DIR/$TIMESTAMP/ps.txt" 2>/dev/null
nslookup "$TARGET" > "$LOG_DIR/$TIMESTAMP/nslookup.txt" 2>/dev/null
whois "$TARGET" > "$LOG_DIR/$TIMESTAMP/whois.txt" 2>/dev/null
nmap -sS "$TARGET" > "$LOG_DIR/$TIMESTAMP/nmap.txt" 2>/dev/null
ping -c 4 "$TARGET" > "$LOG_DIR/$TIMESTAMP/ping.txt" 2>/dev/null
$TSHARK_CMD -i any -c 100 -w "$LOG_DIR/$TIMESTAMP/capture.pcap" 2>/dev/null &
sleep 10
echo "Scans done (pcap captured)"

# Dashboard (WCAG: 1.5rem, ARIA)
cat << EOF > "$DASHBOARD"
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>CEHv13 Dashboard - $TIMESTAMP</title>
  <style>
    body { font-family: Arial, sans-serif; font-size: 1.5rem; background: #1a1a1a; color: #fff; margin: 1rem; line-height: 1.5; }
    .tab { display: none; } .tab.active { display: block; }
    pre { white-space: pre-wrap; background: #333; padding: 15px; border: 1px solid #666; overflow: auto; }
    button { font-size: 1.5rem; padding: 15px; background: #007bff; color: #fff; border: none; cursor: pointer; }
    button:focus { outline: 3px solid #fff; }
    @media print { body { background: #fff; color: #000; } }
  </style>
</head>
<body>
  <h1 role="heading" aria-level="1">CEHv13 Dashboard - $TIMESTAMP (Target: $TARGET)</h1>
  <button onclick="showTab('native')">Native</button>
  <button onclick="showTab('passive')">Passive</button>
  <button onclick="showTab('active')">Active</button>
  <button onclick="showTab('summary')">Summary</button>
  <div id="native" class="tab active"><h2 role="heading" aria-level="2">Native</h2><h3>whoami</h3><pre>$(cat "$LOG_DIR/$TIMESTAMP/whoami.txt")</pre><h3>ps</h3><pre>$(cat "$LOG_DIR/$TIMESTAMP/ps.txt" | head -50)</pre></div>
  <div id="passive" class="tab"><h2 role="heading" aria-level="2">Passive</h2><h3>nslookup</h3><pre>$(cat "$LOG_DIR/$TIMESTAMP/nslookup.txt")</pre><h3>whois</h3><pre>$(cat "$LOG_DIR/$TIMESTAMP/whois.txt")</pre></div>
  <div id="active" class="tab"><h2 role="heading" aria-level="2">Active</h2><h3>nmap</h3><pre>$(cat "$LOG_DIR/$TIMESTAMP/nmap.txt")</pre><h3>ping</h3><pre>$(cat "$LOG_DIR/$TIMESTAMP/ping.txt")</pre><h3>pcap</h3><pre>$(if [ "$TSHARK_CMD" = "tshark" ]; then tshark -r "$LOG_DIR/$TIMESTAMP/capture.pcap" -T fields -e frame.number -e ip.src -e ip.dst | head -20; else echo "tcpdump capture complete"; fi)</pre></div>
  <div id="summary" class="tab"><h2 role="heading" aria-level="2">Summary</h2><pre>$(cat "$LOG_DIR/$TIMESTAMP"/*.txt | head -200)</pre></div>
  <script>
    function showTab(tabId) { document.querySelectorAll('.tab').forEach(t => t.classList.remove('active')); document.getElementById(tabId).classList.add('active'); }
  </script>
</body>
</html>
