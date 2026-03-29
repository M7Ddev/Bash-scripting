#!/bin/bash

LOG_DIR="/var/log"
LOG_LEVEL=""
START_DATE=""
END_DATE=""
SERVICE=""

usage(){
echo "Usage: $0 [-l log_level] [-s start_date] [-e end_date] [-S service]"
echo "  -l  log level (error, info, warn)"
echo "  -s  Start date (e.g., 2025-07-01)"
echo "  -e  End date (e.g., 2025-07-10)"
echo "  -S  Specific service (e.g., kernel, cron)"
exit 1
}

while getopts ":l:s:e:S:" opt; do
  case ${opt} in
    l ) LOG_LEVEL=$OPTARG ;;
    s ) START_DATE=$OPTARG ;;
    e ) END_DATE=$OPTARG ;;
    S ) SERVICE=$OPTARG ;;
    \? ) usage ;;
  esac
done

LOG_FILE="$LOG_DIR/messages"
[ ! -f "$LOG_FILE" ] && echo "Log file $LOG_FILE not found." && exit 1

echo "Analyzing logs from $LOG_FILE..."
echo "---------------------------------------------------------------"

echo "Top 5 services by log frequency:"
awk '{print $5}' "$LOG_FILE" | cut -d'[' -f1 | sort | uniq -c | sort -rn | head -5
echo "---------------------------------------------------------------"

echo "Top service with severe issues (error/fail/critical):"
grep -Ei "error|fail|critical" "$LOG_FILE" | awk '{print $5}' | cut -d'[' -f1 | sort | uniq -c | sort -rn | head -1
echo "---------------------------------------------------------------"

echo "Sample log entry:"
grep -m 3 . "$LOG_FILE"
echo "---------------------------------------------------------------"

if [[ -n "$LOG_LEVEL" || -n "$START_DATE" || -n "$SERVICE" ]]; then
  echo "Filtered logs:"
  CMD="cat \"$LOG_FILE\""

  [[ -n "$LOG_LEVEL" ]] && CMD="$CMD | grep -i $LOG_LEVEL"
  [[ -n "$START_DATE" ]] && CMD="$CMD | grep \"$START_DATE\""
  [[ -n "$END_DATE" ]] && CMD="$CMD | grep \"$END_DATE\""
  [[ -n "$SERVICE" ]] && CMD="$CMD | grep $SERVICE"

  eval "$CMD" | head -10
  echo "---------------------------------------------------------------"
fi
