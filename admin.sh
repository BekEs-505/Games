#!/bin/bash
# ==========================================================
#   BekEs Games - Control Panel v5.0
#   بيكاس | B6_7E
#   Multiple regions + Auto-push with GitHub credentials
# ==========================================================

export LANG="${LANG:-en_US.UTF-8}"
export LC_ALL="${LC_ALL:-en_US.UTF-8}"

DATA_DIR="$(cd "$(dirname "$0")" && pwd)"
GAMES_FILE="$DATA_DIR/games.json"
CREDS_FILE="$DATA_DIR/.git_creds"
export GAMES_FILE_PATH="$GAMES_FILE"
PORT=8080

GOLD=$'\033[1;33m'
GREEN=$'\033[0;32m'
RED=$'\033[0;31m'
CYAN=$'\033[0;36m'
BOLD=$'\033[1m'
DIM=$'\033[2m'
NC=$'\033[0m'

if ! command -v python3 >/dev/null 2>&1; then
  printf '%s\n' "${RED}[x] python3 غير مثبت.${NC}"
  printf '%s\n' "${GOLD}[!] ثبته: apt install python3${NC}"
  exit 1
fi

[ ! -f "$GAMES_FILE" ] && echo '{"games":[]}' > "$GAMES_FILE"

msg_ok()   { printf '%s\n\n' "${GREEN}[+] $*${NC}"; }
msg_err()  { printf '%s\n\n' "${RED}[x] $*${NC}"; }
msg_warn() { printf '%s\n\n' "${GOLD}[!] $*${NC}"; }
msg_info() { printf '%s\n\n' "${CYAN}[i] $*${NC}"; }

pause() {
  printf '%s' "${DIM}  اضغط Enter للمتابعة...${NC}"
  read -r _
}

confirm() {
  printf '%s' "${GOLD}[?]${NC}  $1 [y/N]: "
  read -r ans
  [[ "$ans" =~ ^[yY] ]]
}

count_games() {
  python3 -c "import json;print(len(json.load(open('$GAMES_FILE'))['games']))"
}

show_banner() {
  clear
  printf '\n'
  printf '%s\n' "${GOLD}════════════════════════════════════════════════════════${NC}"
  printf '%s\n' "${GOLD}                                                        ${NC}"
  printf '%s\n' "${GOLD}    ██████╗ ███████╗██╗  ██╗███████╗███████╗            ${NC}"
  printf '%s\n' "${GOLD}    ██╔══██╗██╔════╝██║ ██╔╝██╔════╝██╔════╝            ${NC}"
  printf '%s\n' "${GOLD}    ██████╔╝█████╗  █████╔╝ █████╗  ███████╗            ${NC}"
  printf '%s\n' "${GOLD}    ██╔══██╗██╔══╝  ██╔═██╗ ██╔══╝  ╚════██║            ${NC}"
  printf '%s\n' "${GOLD}    ██████╔╝███████╗██║  ██╗███████╗███████║            ${NC}"
  printf '%s\n' "${GOLD}    ╚═════╝ ╚══════╝╚═╝  ╚═╝╚══════╝╚══════╝            ${NC}"
  printf '%s\n' "${GOLD}                                                        ${NC}"
  printf '%s\n' "${GOLD}════════════════════════════════════════════════════════${NC}"
  printf '%s\n' "          ${BOLD}${GOLD}G A M E S   L I B R A R Y${NC}"
  printf '%s\n' "              ${GOLD}بيكاس  |  B6_7E${NC}"
  printf '%s\n' "${GOLD}════════════════════════════════════════════════════════${NC}"
  printf '\n'
}

# ==========================================================
#  إدارة بيانات GitHub
# ==========================================================
load_creds() {
  gh_user=""; gh_token=""
  if [ -f "$CREDS_FILE" ]; then
    gh_user=$(grep '^user=' "$CREDS_FILE" 2>/dev/null | cut -d= -f2-)
    gh_token=$(grep '^token=' "$CREDS_FILE" 2>/dev/null | cut -d= -f2-)
  fi
}

save_creds() {
  local u="$1" t="$2"
  printf 'user=%s\ntoken=%s\n' "$u" "$t" > "$CREDS_FILE"
  chmod 600 "$CREDS_FILE"
  # تأكد من إضافتها في gitignore
  cd "$DATA_DIR"
  if [ ! -f .gitignore ]; then
    printf '.git_creds\nbackup_*.json\n' > .gitignore
  elif ! grep -q ".git_creds" .gitignore; then
    printf '.git_creds\n' >> .gitignore
  fi
}

prompt_creds() {
  echo
  printf '%s\n' "${GOLD}──── بيانات GitHub للرفع التلقائي ────${NC}"
  printf '  اسم المستخدم: '; read -r gh_user
  printf '  التوكن (ghp_...): '; read -r gh_token
  if [ -n "$gh_user" ] && [ -n "$gh_token" ]; then
    save_creds "$gh_user" "$gh_token"
    printf '%s\n' "${GREEN}  [+] تم حفظ البيانات محلياً (.git_creds)${NC}"
    return 0
  fi
  printf '%s\n' "${GOLD}  [!] بيانات غير مكتملة${NC}"
  return 1
}

setup_creds_menu() {
  show_banner
  printf '%s\n' "${BOLD}  >> إعدادات بيانات GitHub${NC}"
  echo
  load_creds
  if [ -n "$gh_user" ] && [ -n "$gh_token" ]; then
    printf '%s\n\n' "  [i] البيانات الحالية: ${CYAN}${gh_user}${NC} (توكن محفوظ)"
  else
    printf '%s\n\n' "  [!] لا توجد بيانات محفوظة"
  fi
  echo "  [1] إدخال / تحديث البيانات"
  echo "  [2] حذف البيانات المحفوظة"
  echo "  [0] رجوع"
  printf '%s' "${GOLD}  اختر: ${NC}"
  read -r ch
  case "$ch" in
    1) prompt_creds; pause ;;
    2) rm -f "$CREDS_FILE"; msg_ok "تم حذف البيانات"; pause ;;
    *) return ;;
  esac
}

# ==========================================================
#  الرفع التلقائي
# ==========================================================
auto_push() {
  local commit_msg="${1:-Auto update}"
  cd "$DATA_DIR" || return 0
  [ -d ".git" ] || { printf '%s\n' "${DIM}  [i] Git غير معد - تخطي الرفع${NC}"; return 0; }

  local orig_url
  orig_url=$(git remote get-url origin 2>/dev/null)
  [ -z "$orig_url" ] && { printf '%s\n' "${DIM}  [i] لا يوجد remote - تخطي${NC}"; return 0; }

  [ -z "$(git config user.email 2>/dev/null)" ] && git config user.email "b6_7e@users.noreply.github.com"
  [ -z "$(git config user.name 2>/dev/null)" ] && git config user.name "BekEs"

  git add --all >/dev/null 2>&1
  if git diff --cached --quiet 2>/dev/null; then
    printf '%s\n' "${DIM}  [i] لا توجد تغييرات للرفع${NC}"
    return 0
  fi

  git commit -m "$commit_msg" >/dev/null 2>&1

  load_creds
  if [ -z "$gh_user" ] || [ -z "$gh_token" ]; then
    printf '%s\n' "${GOLD}  [!] لا توجد بيانات GitHub محفوظة${NC}"
    if ! prompt_creds; then
      msg_warn "تم الحفظ محلياً بدون رفع"
      return 1
    fi
  fi

  local repo_path
  repo_path=$(echo "$orig_url" | sed -E 's#^https://([^@]+@)?github\.com/##')
  if [ -z "$repo_path" ] || [ "$repo_path" = "$orig_url" ]; then
    printf '%s\n' "${RED}  [x] الرابط ليس HTTPS من نوع GitHub${NC}"
    printf '%s\n' "${DIM}      استخدم: https://github.com/USER/REPO.git${NC}"
    return 1
  fi

  printf '%s\n' "${DIM}  [..] جاري الرفع إلى GitHub...${NC}"
  git remote set-url origin "https://${gh_user}:${gh_token}@github.com/${repo_path}"
  if git push >/dev/null 2>&1; then
    git remote set-url origin "$orig_url"
    printf '%s\n' "${GREEN}  [+] تم الرفع بنجاح${NC}"
    return 0
  else
    git remote set-url origin "$orig_url"
    printf '%s\n' "${RED}  [x] فشل الرفع - تحقق من التوكن${NC}"
    printf '%s\n' "${DIM}      سيتم حذف البيانات المحفوظة لإعادة الإدخال${NC}"
    rm -f "$CREDS_FILE"
    return 1
  fi
}

# ==========================================================
#  إعداد Git
# ==========================================================
setup_git() {
  show_banner
  printf '%s\n' "${BOLD}  >> إعداد Git والرفع التلقائي${NC}"
  echo

  cd "$DATA_DIR" || return

  [ ! -f .gitignore ] && printf '.git_creds\nbackup_*.json\n' > .gitignore
  grep -q ".git_creds" .gitignore || echo '.git_creds' >> .gitignore

  [ ! -d ".git" ] && git init >/dev/null 2>&1

  local remote
  remote=$(git remote get-url origin 2>/dev/null)
  if [ -n "$remote" ]; then
    printf '%s\n\n' "  [i] المستودع الحالي: ${CYAN}${remote}${NC}"
    confirm "هل تريد تغييره؟" || {
      msg_info "الإبقاء على المستودع الحالي"
      setup_creds_menu
      return
    }
  fi

  echo
  printf '%s\n' "  رابط المستودع (https://github.com/USER/REPO.git)"
  printf '  الرابط: '
  read -r repo_url
  [ -z "$repo_url" ] && { msg_err "الرابط مطلوب"; pause; return; }

  [ -z "$(git config user.email 2>/dev/null)" ] && git config user.email "b6_7e@users.noreply.github.com"
  [ -z "$(git config user.name 2>/dev/null)" ] && git config user.name "BekEs"

  if git remote get-url origin >/dev/null 2>&1; then
    git remote set-url origin "$repo_url"
  else
    git remote add origin "$repo_url"
  fi

  # طلب بيانات GitHub
  load_creds
  if [ -z "$gh_user" ] || [ -z "$gh_token" ]; then
    prompt_creds || { msg_warn "يمكنك إدخالها لاحقاً من القائمة"; pause; return; }
  fi

  echo
  printf '%s\n\n' "${DIM}  [..] جاري الرفع الأولي..."

  git add --all >/dev/null 2>&1
  git commit -m "Init" >/dev/null 2>&1
  git branch -M main >/dev/null 2>&1

  local repo_path
  repo_path=$(echo "$repo_url" | sed -E 's#^https://([^@]+@)?github\.com/##')
  git remote set-url origin "https://${gh_user}:${gh_token}@github.com/${repo_path}"
  if git push -u origin main >/dev/null 2>&1; then
    git remote set-url origin "$repo_url"
    msg_ok "تم الربط والرفع - سيتم الرفع تلقائياً بعد كل عملية"
  else
    git remote set-url origin "$repo_url"
    msg_warn "فشل الرفع الأولي - تحقق من التوكن والرابط"
    rm -f "$CREDS_FILE"
  fi
  pause
}

# ==========================================================
#  المنصات
# ==========================================================
PLATFORM_CODES=(ps5 ps4 ps3 xsx xone pc switch ios android)

show_platforms_menu() {
  printf '%s\n' "${BOLD}  المنصات المتاحة:${NC}"
  echo "    1) PS5        2) PS4        3) PS3"
  echo "    4) Xbox Ser   5) Xbox One   6) PC"
  echo "    7) Switch     8) iOS        9) Android"
}

numbers_to_codes() {
  local codes=""
  for n in $1; do
    if [ "$n" -ge 1 ] 2>/dev/null && [ "$n" -le 9 ]; then
      codes="$codes ${PLATFORM_CODES[$((n-1))]}"
    fi
  done
  echo "$codes" | xargs
}

# ==========================================================
#  جمع بيانات ريجين واحد
# ==========================================================
# يُعيد JSON لعنصر ريجين عبر المتغير العام REGION_JSON
collect_region() {
  local idx=$1
  echo
  printf '%s\n' "${BOLD}  ═══ الريجين ${idx} ═══${NC}"
  echo

  printf '  اسم الريجين (اوربي / امريكي / ياباني / اسيوي ...): '
  read -r r_name
  [ -z "$r_name" ] && r_name="ريجين $idx"

  printf '  كود الريجين (CUSA-XXXXX / PPSA-XXXXX) [اختياري]: '
  read -r r_code

  printf '  رابط تحميل اللعبة: '
  read -r r_url
  [ -z "$r_url" ] && { msg_warn "رابط اللعبة فارغ"; r_url=""; }

  local r_update="" r_dlc="" r_arabic=""
  confirm "هل يوجد تحديث منفصل لهذا الريجين؟" && {
    printf '    رابط التحديث: '; read -r r_update
  }
  confirm "هل يوجد DLC منفصل لهذا الريجين؟" && {
    printf '    رابط DLC: '; read -r r_dlc
  }
  confirm "هل يوجد تعريب منفصل لهذا الريجين؟" && {
    printf '    رابط التعريب: '; read -r r_arabic
  }

  REGION_JSON=$(python3 -c "
import json,sys
print(json.dumps({
    'region': sys.argv[1],
    'region_code': sys.argv[2],
    'url': sys.argv[3],
    'update': sys.argv[4] or None,
    'dlc': sys.argv[5] or None,
    'arabic': sys.argv[6] or None
}, ensure_ascii=False))
" "$r_name" "$r_code" "$r_url" "$r_update" "$r_dlc" "$r_arabic")
}

# ==========================================================
#  1) إضافة لعبة
# ==========================================================
add_game() {
  show_banner
  printf '%s\n' "${BOLD}  >> إضافة لعبة جديدة${NC}"
  echo

  printf '  اسم اللعبة: '; read -r gname
  [ -z "$gname" ] && { msg_err "الاسم مطلوب"; pause; return; }

  printf '  رابط غلاف اللعبة: '; read -r gcover
  [ -z "$gcover" ] && { msg_err "رابط الغلاف مطلوب"; pause; return; }

  echo
  show_platforms_menu
  printf '%s' "${GOLD}  اختر أرقام المنصات${NC} (مثال: 1 6) أو Enter للتخطي: "
  read -r plats_raw
  local gplatforms
  gplatforms=$(numbers_to_codes "$plats_raw")

  # جمع الريجينات
  local regions_json="[]"
  local reg_count=0
  local more="y"

  while [[ "$more" =~ ^[yY] ]]; do
    reg_count=$((reg_count+1))
    collect_region "$reg_count"
    regions_json=$(python3 -c "
import json,sys
arr = json.loads(sys.argv[1])
arr.append(json.loads(sys.argv[2]))
print(json.dumps(arr, ensure_ascii=False))
" "$regions_json" "$REGION_JSON")

    echo
    if ! confirm "هل تريد إضافة ريجين آخر؟"; then
      more="n"
    fi
  done

  export G_NAME="$gname" G_COVER="$gcover" G_PLATFORMS="$gplatforms"
  export G_REGIONS="$regions_json"

  python3 <<'PYEOF'
import json, os, uuid, datetime
path = os.environ["GAMES_FILE_PATH"]
data = json.load(open(path))
data["games"].insert(0, {
    "id": uuid.uuid4().hex[:12],
    "name": os.environ["G_NAME"],
    "cover": os.environ["G_COVER"],
    "platforms": os.environ["G_PLATFORMS"].split() if os.environ["G_PLATFORMS"] else [],
    "regions": json.loads(os.environ["G_REGIONS"]),
    "added": datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
})
json.dump(data, open(path,"w"), indent=2, ensure_ascii=False)
PYEOF

  msg_ok "تمت إضافة «${gname}» (${reg_count} ريجين)"
  auto_push "Add game: ${gname}"
  pause
}

# ==========================================================
#  2) عرض الألعاب
# ==========================================================
list_games() {
  show_banner
  printf '%s\n' "${BOLD}  >> جميع الألعاب${NC}"
  echo
  python3 -c "
import json
d = json.load(open('$GAMES_FILE'))
if not d['games']:
    print('  (لا توجد ألعاب بعد)')
else:
    for i,g in enumerate(d['games'],1):
        print('  %2d.  %s' % (i, g['name']))
        p = ', '.join(x.upper() for x in g.get('platforms',[])) or '-'
        print('       المنصات: %s' % p)
        regs = g.get('regions') or ([{'region':'','region_code':'','url':g.get('url'),'update':g.get('update'),'dlc':g.get('dlc'),'arabic':g.get('arabic')}] if g.get('url') else [])
        if regs:
            for r in regs:
                name = r.get('region') or 'ريجين'
                code = (' / ' + r['region_code']) if r.get('region_code') else ''
                f = []
                if r.get('update'): f.append('تحديث')
                if r.get('dlc'): f.append('DLC')
                if r.get('arabic'): f.append('تعريب')
                tag = (' [' + ', '.join(f) + ']') if f else ''
                print('         - %s%s%s' % (name, code, tag))
        print()
"
  pause
}

# ==========================================================
#  3) تعديل لعبة
# ==========================================================
edit_game() {
  show_banner
  printf '%s\n' "${BOLD}  >> تعديل لعبة${NC}"
  echo

  local count=$(count_games)
  if [ "$count" = "0" ]; then msg_warn "لا توجد ألعاب لتعديلها"; pause; return; fi

  python3 -c "
import json
for i,g in enumerate(json.load(open('$GAMES_FILE'))['games'],1):
    print('  %d. %s' % (i, g['name']))
"
  echo
  printf '%s' "${GOLD}  اختر رقم اللعبة${NC} (0 للإلغاء): "
  read -r num
  [ "$num" = "0" ] && return
  local idx=$((num-1))
  if [ "$idx" -lt 0 ] || [ "$idx" -ge "$count" ]; then msg_err "رقم غير صحيح"; pause; return; fi

  local cur_name cur_cover cur_plats
  cur_name=$(python3 -c "import json;print(json.load(open('$GAMES_FILE'))['games'][$idx]['name'])")
  cur_cover=$(python3 -c "import json;print(json.load(open('$GAMES_FILE'))['games'][$idx].get('cover') or '')")
  cur_plats=$(python3 -c "import json;print(' '.join(json.load(open('$GAMES_FILE'))['games'][$idx].get('platforms',[])))")

  echo
  msg_info "Enter = إبقاء، - = مسح الحقل"
  echo

  printf '  الاسم [%s]: ' "$cur_name"; read -r new_name
  [ -z "$new_name" ] && new_name="$cur_name"
  [ "$new_name" = "-" ] && new_name=""

  printf '  الغلاف [%.30s...]: ' "$cur_cover"; read -r new_cover
  [ -z "$new_cover" ] && new_cover="$cur_cover"
  [ "$new_cover" = "-" ] && new_cover=""

  echo
  show_platforms_menu
  [ -n "$cur_plats" ] && printf '%s\n' "  ${DIM}الحالي: $cur_plats${NC}"
  printf '%s' "${GOLD}  أرقام جديدة${NC} (Enter = إبقاء، 0 = مسح): "
  read -r plats_raw
  local new_plats="$cur_plats"
  if [ "$plats_raw" = "0" ]; then
    new_plats=""
  elif [ -n "$plats_raw" ]; then
    new_plats=$(numbers_to_codes "$plats_raw")
  fi

  # الريجينات
  echo
  printf '%s\n' "${BOLD}  الريجينات الحالية:${NC}"
  python3 -c "
import json
g = json.load(open('$GAMES_FILE'))['games'][$idx]
regs = g.get('regions') or ([{'region':'','region_code':'','url':g.get('url')}] if g.get('url') else [])
if not regs:
    print('    (لا توجد ريجينات)')
else:
    for i,r in enumerate(regs,1):
        print('    %d. %s%s' % (i, r.get('region') or 'ريجين', (' / '+r['region_code']) if r.get('region_code') else ''))
"

  echo
  echo "  [1] إعادة بناء جميع الريجينات (الأسهل)"
  echo "  [2] حذف ريجين معين"
  echo "  [Enter] الإبقاء على الريجينات كما هي"
  printf '%s' "${GOLD}  اختر: ${NC}"
  read -r reg_choice

  local new_regions_json
  new_regions_json=$(python3 -c "import json;g=json.load(open('$GAMES_FILE'))['games'][$idx];regs=g.get('regions') or ([{'region':'','region_code':'','url':g.get('url'),'update':g.get('update'),'dlc':g.get('dlc'),'arabic':g.get('arabic')}] if g.get('url') else []);print(json.dumps(regs,ensure_ascii=False))")

  if [ "$reg_choice" = "1" ]; then
    new_regions_json="[]"
    local reg_count=0
    local more="y"
    while [[ "$more" =~ ^[yY] ]]; do
      reg_count=$((reg_count+1))
      collect_region "$reg_count"
      new_regions_json=$(python3 -c "
import json,sys
arr = json.loads(sys.argv[1])
arr.append(json.loads(sys.argv[2]))
print(json.dumps(arr, ensure_ascii=False))
" "$new_regions_json" "$REGION_JSON")
      echo
      if ! confirm "هل تريد إضافة ريجين آخر؟"; then
        more="n"
      fi
    done
    msg_ok "سيتم استبدال جميع الريجينات بـ ${reg_count} ريجين جديد"
  elif [ "$reg_choice" = "2" ]; then
    printf '  رقم الريجين المراد حذفه: '
    read -r del_idx
    new_regions_json=$(python3 -c "
import json,sys
arr = json.loads(sys.argv[1])
try:
    i = int(sys.argv[2]) - 1
    if 0 <= i < len(arr):
        arr.pop(i)
        print(json.dumps(arr, ensure_ascii=False))
    else:
        print(json.dumps(arr, ensure_ascii=False))
except:
    print(json.dumps(arr, ensure_ascii=False))
" "$new_regions_json" "$del_idx")
    msg_ok "تم حذف الريجين المحدد"
  fi

  export G_IDX="$idx" G_NAME="$new_name" G_COVER="$new_cover"
  export G_PLATFORMS="$new_plats" G_REGIONS="$new_regions_json"

  python3 <<'PYEOF'
import json, os
path = os.environ["GAMES_FILE_PATH"]
data = json.load(open(path))
g = data["games"][int(os.environ["G_IDX"])]
g["name"]      = os.environ["G_NAME"]
g["cover"]     = os.environ["G_COVER"]
g["platforms"] = os.environ["G_PLATFORMS"].split() if os.environ["G_PLATFORMS"] else []
g["regions"]   = json.loads(os.environ["G_REGIONS"])
json.dump(data, open(path,"w"), indent=2, ensure_ascii=False)
PYEOF

  msg_ok "تم تحديث «${new_name}»"
  auto_push "Edit game: ${new_name}"
  pause
}

# ==========================================================
#  4) حذف لعبة
# ==========================================================
delete_game() {
  show_banner
  printf '%s\n' "${BOLD}  >> حذف لعبة${NC}"
  echo

  local count=$(count_games)
  if [ "$count" = "0" ]; then msg_warn "لا توجد ألعاب"; pause; return; fi

  python3 -c "
import json
for i,g in enumerate(json.load(open('$GAMES_FILE'))['games'],1):
    print('  %d. %s' % (i, g['name']))
"
  echo
  printf '%s' "${GOLD}  اختر رقم اللعبة${NC} (0 للإلغاء): "
  read -r num
  [ "$num" = "0" ] && return
  local idx=$((num-1))
  if [ "$idx" -lt 0 ] || [ "$idx" -ge "$count" ]; then msg_err "رقم غير صحيح"; pause; return; fi

  local name
  name=$(python3 -c "import json;print(json.load(open('$GAMES_FILE'))['games'][$idx]['name'])")

  echo
  msg_warn "أنت على وشك حذف: «${name}»"
  if ! confirm "هل أنت متأكد؟"; then
    msg_info "تم إلغاء الحذف"
    pause
    return
  fi

  export G_IDX="$idx"
  python3 <<'PYEOF'
import json, os
path = os.environ["GAMES_FILE_PATH"]
data = json.load(open(path))
del data["games"][int(os.environ["G_IDX"])]
json.dump(data, open(path,"w"), indent=2, ensure_ascii=False)
PYEOF

  msg_ok "تم حذف «${name}»"
  auto_push "Delete game: ${name}"
  pause
}

# ==========================================================
#  5) تشغيل السيرفر
# ==========================================================
start_server() {
  show_banner
  local ip
  ip=$(hostname -I 2>/dev/null | awk '{print $1}')
  [ -z "$ip" ] && ip="127.0.0.1"

  printf '%s\n\n' "${GREEN}[+] السيرفر يعمل الآن${NC}"
  printf '%s\n'   "  ${CYAN}->${NC}  على الجهاز: ${BOLD}http://localhost:$PORT${NC}"
  printf '%s\n\n' "  ${CYAN}->${NC}  على الشبكة: ${BOLD}http://$ip:$PORT${NC}"
  printf '%s\n\n' "${DIM}  لإيقاف السيرفر: Ctrl+C${NC}"

  cd "$DATA_DIR"
  python3 -m http.server "$PORT"
}

# ==========================================================
#  6) نسخة احتياطية
# ==========================================================
backup() {
  show_banner
  printf '%s\n' "${BOLD}  >> نسخة احتياطية${NC}"
  echo
  local ts=$(date +%Y%m%d_%H%M%S)
  cp "$GAMES_FILE" "$DATA_DIR/backup_$ts.json"
  msg_ok "تم الحفظ: backup_$ts.json"
  pause
}

# ==========================================================
#  الحلقة الرئيسية
# ==========================================================
while true; do
  show_banner
  local_count=$(count_games)

  local_git_status="${GOLD}غير معد${NC}"
  if [ -d "$DATA_DIR/.git" ] && git -C "$DATA_DIR" remote get-url origin >/dev/null 2>&1; then
    if [ -f "$CREDS_FILE" ]; then
      local_git_status="${GREEN}مفعّل${NC}"
    else
      local_git_status="${GOLD}بحاجة لبيانات${NC}"
    fi
  fi

  printf '%s\n' "  ${DIM}عدد الألعاب: ${local_count}   |   الرفع التلقائي: ${local_git_status}${DIM}${NC}"
  echo

  printf '%s\n' "${GOLD}------------------------------------------${NC}"
  printf '%s\n' "  ${CYAN}[1]${NC}  إضافة لعبة جديدة"
  printf '%s\n' "  ${CYAN}[2]${NC}  عرض جميع الألعاب"
  printf '%s\n' "  ${CYAN}[3]${NC}  تعديل لعبة"
  printf '%s\n' "  ${CYAN}[4]${NC}  حذف لعبة"
  printf '%s\n' "  ${CYAN}[5]${NC}  تشغيل السيرفر"
  printf '%s\n' "  ${CYAN}[6]${NC}  نسخة احتياطية"
  printf '%s\n' "  ${CYAN}[7]${NC}  إعداد Git (الربط بالمستودع)"
  printf '%s\n' "  ${CYAN}[8]${NC}  إعدادات GitHub (المستخدم/التوكن)"
  printf '%s\n' "  ${CYAN}[0]${NC}  خروج"
  printf '%s\n' "${GOLD}------------------------------------------${NC}"
  printf '%s' "${GOLD}  اختر رقم: ${NC}"
  read -r choice

  case "$choice" in
    1) add_game ;;
    2) list_games ;;
    3) edit_game ;;
    4) delete_game ;;
    5) start_server ;;
    6) backup ;;
    7) setup_git ;;
    8) setup_creds_menu ;;
    0) clear; printf '%s\n\n' "${GOLD}  إلى اللقاء${NC}"; exit 0 ;;
    *) msg_err "اختيار غير صحيح"; sleep 1 ;;
  esac
done