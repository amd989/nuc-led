#!/bin/bash
# Install nuc-led + the activity-light service. Run with sudo from anywhere.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
install -m 755 "$here/nuc-led" /usr/local/sbin/nuc-led
install -m 755 "$here/nuc-led-activity" /usr/local/sbin/nuc-led-activity
install -m 644 "$here/nuc-led-activity.service" /etc/systemd/system/nuc-led-activity.service
systemctl daemon-reload
systemctl enable nuc-led-activity
systemctl restart nuc-led-activity
systemctl --no-pager status nuc-led-activity | head -8
