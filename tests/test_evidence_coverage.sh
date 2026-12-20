#!/usr/bin/env bash
# test_evidence_coverage.sh – TC27: mỗi test case TC01–TC33 phải có ít nhất 1 tệp bằng chứng trong docs/evidence/
# (tên chứa "TCxx_", gồm cả các tệp W6_TCxx.log của tuần 6). In bảng và danh sách còn thiếu.
set -uo pipefail
source "$(dirname "$0")/lib/test_helpers.sh"
bat_dau_tc TC27 "Bo bang chung: moi TC co it nhat 1 tep trong docs/evidence" bo_bang_chung
thieu=()
for n in $(seq -w 1 33); do
  tc="TC$n"; [ "$tc" = TC27 ] && continue
  tep=$(ls "$EV" | grep -E "(^|_)${tc}([_.-]|$)|^TC[0-9-]*${n}" | head -3 | tr '\n' ' ')
  if [ -n "$tep" ]; then ghi "co    $tc  $tep"; else ghi "THIEU $tc"; thieu+=("$tc"); fi
done
ghi ""; ghi "So TC co bang chung: $((32-${#thieu[@]}))/32; thieu: ${thieu[*]:-khong}"
[ ${#thieu[@]} = 0 ]; ket_qua TC27 $? "bang chung $((32-${#thieu[@]}))/32 TC (thieu: ${thieu[*]:-khong})"
exit "$so_fail"
